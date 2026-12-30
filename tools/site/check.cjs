'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');

function load(page, hash) {
  assert.match(page, /connect-src 'none'/);
  assert.match(page, /International Digital Economy Academy/);
  assert.doesNotMatch(page, /@@[A-Z]+@@|<script[^>]+src=/i);
  const scripts = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)];
  assert.equal(scripts.length, 1);
  const node = () => ({
    value: '', children: [], dataset: {},
    addEventListener(k, v) { this['on' + k] = v; },
    setAttribute(k, v) { this[k] = v; },
    replaceChildren(...v) { this.children = v; },
    append(...v) { this.children.push(...v); }
  });
  const fields = Object.fromEntries([...page.matchAll(/\bid="([^"]+)"/g)].map(m => [m[1], node()]));
  if (fields.scenario) fields.scenario.value = '0';
  const document = { getElementById: k => fields[k], createElement: node, querySelectorAll: () => [] };
  vm.runInNewContext(scripts[0][1], { document, location: { hash }, Blob, TextDecoder }, { timeout: 5000 });
  return fields;
}

function check(index, viewer) {
  const cases = [
    ['missing', '008', [], ['UNKNOWN_REFERENCE']],
    ['zeros', '7', ['DECIMAL_KEY_COLLISION', 'NEW_AMBIGUITY'], ['UNKNOWN_REFERENCE', 'FALSE_MATCH']],
    ['fixed', '007', ['DUPLICATE_KEY', 'AMBIGUOUS_REFERENCE'], []]
  ];
  const fields = load(index, '');
  assert.equal(fields.leftCount.textContent, '0 项发现');
  assert.match(fields.leftMatch.textContent, /京 007/);
  for (const [key, sku, a, b] of cases) {
    fields[key].onclick();
    assert.equal(fields.master.textContent, sku);
    for (const [side, mode, codes] of [['left', 'sku', a], ['right', 'store', b]]) {
      const raw = fields[side + 'Raw'].textContent;
      assert.doesNotMatch(raw, /京|沪|007|008/);
      assert.deepEqual(raw.trimEnd().split('\n').slice(1).map(r => r.split('\t')[1]), codes);
      assert.equal(fields[side + 'Count'].textContent, codes.length + ' 项发现');
      const hash = '#' + key + '-' + mode;
      assert.equal(fields[side + 'Open'].href, 'viewer.html' + hash);
      const tool = load(viewer, hash);
      assert.equal(tool.rawA.value, '门店,货号\n沪,007');
      assert.equal(tool.rawB.value, '分店,编号\n京,007\n沪,' + sku);
      assert.equal(tool.scopeA.value, mode === 'store' ? '门店' : '');
      assert.equal(tool.scopeB.value, mode === 'store' ? '分店' : '');
      assert.equal(tool.rows.children.length, codes.length);
      assert.equal(tool.save.disabled, !codes.length);
      assert.equal(tool.compareStore.href, './index.html#' + key);
      assert.equal(load(index, '#' + key).master.textContent, sku);
      tool.rawB.oninput();
      assert.equal(tool.save.disabled, true);
      assert.equal(tool.rows.children.length, 0);
    }
  }
  assert.equal(load(index, '#constructor').master.textContent, '008');
  assert.equal(load(viewer, '#missing-store-extra').keyA.value, '商品编号');
  console.log('PASS: three catalogs, six live reports, full viewer handoffs and stale-result clearing.');
}
module.exports = { check };
