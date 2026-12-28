// Exercise the actual CSV fixture through the compiled MoonBit parser and
// single-table audit. A header-only child supplies no reference checks.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const { preflight } = require(path.join(root, '_build/js/release/build/preview/preview.js'));
const read = name => fs.readFileSync(path.join(root, 'fixtures', name), 'utf8');
const sample = read('sample.csv');
const expected = read('expected.txt').replaceAll('\r\n', '\n').replace(/\n$/, '');
assert.ok(expected.length > 0, 'empty fixture expectation');

function findings(csv) {
  const report = preflight('id', false, 'id', csv, false, 'id');
  const [summary, ...rows] = report.trimEnd().split('\n');
  assert.equal(summary, 'OK\t0\t4', 'expected four logical data records');
  return rows.map(line => {
    const fields = line.split('\t');
    assert.equal(fields.length, 7);
    const [phase, code, row, col, first, before, after] = fields;
    assert.deepEqual([phase, before, after], ['PARENT', '-', '-']);
    let text = 'Logical record ' + row + ': ' + code;
    if (col !== '0') text += ', column ' + col;
    if (first !== '0') text += ', first occurrence record ' + first;
    return text + '.';
  }).join('\n');
}

const lf = sample.replaceAll('\r\n', '\n');
for (const [label, csv] of [['LF', lf], ['CRLF', lf.replaceAll('\n', '\r\n')]]) {
  assert.equal(findings(csv), expected, label + ' fixture differs from fixtures/expected.txt');
}
console.log('PASS: fixtures/sample.csv matches fixtures/expected.txt with LF and CRLF.');
