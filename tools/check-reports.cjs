// Exercise the public preflight export with synthetic data only.
// Build first: moon build --target js --release preview
'use strict';
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const path = require('node:path');
const { preflight } = require(path.join(__dirname, '..', '_build/js/release/build/preview/preview.js'));

const key = 'column_private_320';
const marker = 'never_export_583';
const text = values => '\ufeff' + key + ',note\r\n' +
  values.map(v => '"' + v.replaceAll('"', '""') + '","' + marker + '\r\nnote"').join('\r\n');
const report = (child, parent) => preflight(child, false, key, parent, false, key);
function checkPrivacy() {
  const valid = text([marker, '7']);
  const bad = key + '\n"' + marker;
  const dup = key + ',' + key + '\n' + marker + ',7';
  const cases = [
    [valid, text(['007']), 'OK\t2\t1\nEXACT\tUNKNOWN_REFERENCE'],
    [bad, valid, 'ERROR\tCHILD\tunterminated quoted field'],
    [valid, bad, 'ERROR\tPARENT\tunterminated quoted field'],
    [dup, valid, 'SCHEMA\nSCHEMA\tAMBIGUOUS_CHILD_HEADER\t1\t2\t'],
    [valid, dup, 'SCHEMA\nSCHEMA\tAMBIGUOUS_PARENT_HEADER\t1\t2\t'],
    [valid, text([marker, marker]), 'OK\t2\t2\nPARENT\tDUPLICATE_KEY'],
  ];
  for (const [child, parent, prefix] of cases) {
    const out = report(child, parent);
    assert.ok(out.startsWith(prefix), 'unexpected result: ' + prefix);
    assert.ok(!out.includes(key) && !out.includes(marker), 'synthetic marker leaked');
  }
  console.log('PASS: header and cell markers absent in ' + cases.length + ' reports.');
}

function measure(mode) {
  const n = 20000;
  const table = prefix => key + '\n' +
    Array.from({length: n}, (_, i) => prefix + (i + 1)).join('\n');
  const child = table(mode === 'miss' ? 'X' : mode === 'zero' ? '00' : '');
  const parent = table('');
  const bytes = Buffer.byteLength(child) + Buffer.byteLength(parent);
  const run = () => report(child, parent);
  const warm = run();
  const count = code => warm.split('\t' + code + '\t').length - 1;
  assert.equal(warm.split('\n')[0], 'OK\t20000\t20000');
  assert.equal(count('UNKNOWN_REFERENCE'), mode === 'match' ? 0 : n);
  assert.equal(count('FALSE_MATCH'), mode === 'zero' ? n : 0);
  assert.equal(warm.split('\n').length, 2 + n * ({match:0, miss:1, zero:2})[mode]);
  const times = [];
  for (let i = 0; i < 5; i++) {
    const start = performance.now();
    const output = run();
    times.push(performance.now() - start);
    assert.equal(output, warm);
  }
  times.sort((a,b) => a - b);
  console.log(JSON.stringify({mode, rowsPerTable:n, inputBytes:bytes, reportBytes:Buffer.byteLength(warm),
    samplesMs:times.map(v => +v.toFixed(2)), medianMs:+times[2].toFixed(2),
    peakProcessMiB:+(process.resourceUsage().maxRSS / 1024).toFixed(1)}));
}

if (process.argv[2] === '--child') {
  measure(process.argv[3]);
} else {
  checkPrivacy();
  if (process.argv.includes('--measure')) {
    console.log(process.version + ' ' + process.platform + ' ' + process.arch);
    for (const mode of ['match', 'miss', 'zero']) {
      const p = spawnSync(process.execPath, [__filename, '--child', mode], {encoding: 'utf8'});
      if (p.error) throw p.error;
      assert.equal(p.status, 0, p.stderr);
      process.stdout.write(p.stdout);
    }
  }
}
