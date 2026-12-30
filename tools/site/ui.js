const field = name => document.getElementById(name);

function showReport(sample, key, scoped) {
  const api = engine.exports;
  const args = [sample.detail, false, '货号', sample.master, false, '编号'];
  const raw = scoped ? api.preflight_scoped(...args, '门店', '分店') : api.preflight(...args);
  const [head, ...issues] = raw.trimEnd().split('\n');
  if (head !== 'OK\t1\t2') throw Error('Unexpected schema');
  const codes = issues.map(line => line.split('\t')[1]);
  // The report omits values. Resolve the visible matches from the sample alone.
  const matches = sample.rows.filter(([store, sku]) => sku === '007' && (!scoped || store === '沪'));
  const expected = matches.length === 0 ? 'UNKNOWN_REFERENCE'
    : matches.length === 2 ? 'AMBIGUOUS_REFERENCE' : null;
  if ((expected && !codes.includes(expected)) ||
      (!expected && issues.some(line => line.startsWith('EXACT\t')))) throw Error('Sample mismatch');

  const side = scoped ? 'right' : 'left';
  const good = matches.length === 1 && matches[0][0] === '沪' && !issues.length;
  const label = !matches.length ? '沪 007 → 没有匹配'
    : '沪 007 → ' + matches.map(row => row.join(' ')).join('、');
  let note = good ? '范围和编号都相同，唯一匹配到主表第 3 条记录。'
    : '只检查货号时，北京店的记录恰好通过了规则，门店却不对。';
  if (codes.includes('UNKNOWN_REFERENCE')) note = '沪店缺少 007，京店同号的商品不会被拿来补齐。';
  if (codes.includes('FALSE_MATCH')) note = '原文匹配 0 条。若把 007 和 7 都转为数字，就会误配到沪店第 3 条记录。';
  if (codes.includes('NEW_AMBIGUITY')) note = '原文错配到京店。去掉前导零后，京店和沪店都会匹配，匹配数从 1 变为 2。';
  if (codes.includes('AMBIGUOUS_REFERENCE')) note = '两家店都有 007。主表重复和明细多匹配各计一项。';
  field(side).className = good ? 'result good' : 'result';
  field(side + 'Count').textContent = issues.length + ' 项发现';
  field(side + 'Match').textContent = label;
  field(side + 'Note').textContent = note;
  field(side + 'Raw').textContent = raw;
  field(side + 'Open').href = 'viewer.html#' + key + (scoped ? '-store' : '-sku');
  return codes;
}

function choose(key) {
  const sample = storeSample(key);
  field('master').textContent = sample.rows[1][1];
  for (const name of Object.keys(storeOptions)) {
    field(name).setAttribute('aria-pressed', String(name === key));
  }
  const left = showReport(sample, key, false);
  const right = showReport(sample, key, true);
  if (!left.length) {
    field('conclusion').textContent = '0 项发现，只说明当前规则没有报错。';
    field('reason').textContent = '货号在门店内才有意义。补上门店后，程序会报告找不到对应商品。';
  } else if (right.includes('FALSE_MATCH')) {
    field('conclusion').textContent = '把货号当数字，会把原本缺失的关联变成误匹配。';
    field('reason').textContent = '两张表都保留编号原文。右侧两项分别指原始数据缺失和去零后的误配风险。';
  } else {
    field('conclusion').textContent = '两家店可以用相同货号，门店和货号一起才能确定商品。';
    field('reason').textContent = '右侧的 0 项发现与这个示例的预期一致。实际导入仍需确认业务规则。';
  }
}
for (const name of Object.keys(storeOptions)) field(name).onclick = () => choose(name);
const preset = location.hash.slice(1);
choose(Object.hasOwn(storeOptions, preset) ? preset : 'missing');
