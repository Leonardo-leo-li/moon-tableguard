// Differential test for the compiled MoonBit API. Node's reference joins
// deliberately scan every parent for every child. They share no index code
// with the faster production implementation.
'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const { preflight } = require(path.resolve(process.argv[2] ||
  '_build/js/release/build/preview/preview.js'));
const id = s => /^[0-9]+$/.test(s) ? s.replace(/^0+(?=\d)/, '') : s;
const quote = s => '"' + s.replaceAll('"', '""') + '"';
const corpus = [
  '', '0', '00', '1', '01', '001', '7', '07', '0007', '1.0', '+1', ' 01',
  '1 ', '1e0', '０１', '١', '𝟘', 'A', '0A', '值', '0\n', 'secret,"α"\r\nβ',
  '000123456789012345678901234567890', '123456789012345678901234567890',
  '123456789012345678901234567891', '__proto__', 'constructor', '\t', '000',
];
let state = 123456;
function random(n) {
  state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
  return (state >>> 8) % n;
}
const keys = () => Array.from({ length: random(34) }, () => corpus[random(corpus.length)]);
function encode(values, delim) {
  return ['note' + delim + 'key', ...values.map((v, i) =>
    quote('private record\n' + i) + delim + quote(v))].join('\r\n');
}
function expected(child, parent) {
  const result = [];
  const add = (section, code, row, witness = 0, before = '-', after = '-') =>
    result.push([section, code, row, 2, witness, before, after].join('\t'));
  parent.forEach((v, i) => {
    if (!v) return add('PARENT', 'BLANK_KEY', i+2);
    if (parent.indexOf(v) !== i) add('PARENT', 'DUPLICATE_KEY', i+2, parent.indexOf(v)+2);
  });
  child.forEach((v, i) => {
    if (!v) return add('EXACT', 'BLANK_REFERENCE', i+2);
    const m = parent.filter(x => x === v).length;
    if (!m) add('EXACT', 'UNKNOWN_REFERENCE', i+2);
    if (m > 1) add('EXACT', 'AMBIGUOUS_REFERENCE', i+2, parent.indexOf(v)+2);
  });
  parent.forEach((v, i) => {
    if (!v || parent.indexOf(v) !== i) return;
    const j = parent.findIndex(x => id(x) === id(v));
    if (j < i) add('KEY', 'DECIMAL_KEY_COLLISION', i+2, j+2);
  });
  child.forEach((v, i) => {
    if (!v) return;
    const before = parent.filter(x => x === v).length;
    const after = parent.filter(x => id(x) === id(v)).length;
    if (before === after) return;
    const j = parent.findIndex(x => x !== v && id(x) === id(v));
    const code = before > 1 ? 'EXPANDED_AMBIGUITY' : before === 1 ?
      'NEW_AMBIGUITY' : after > 1 ? 'FALSE_AMBIGUITY' : 'FALSE_MATCH';
    add('DRIFT', code, i+2, j+2, before, after);
  });
  return ['OK\t' + child.length + '\t' + parent.length, ...result].join('\n') + '\n';
}
for (let trial = 0; trial < 512; trial++) {
  const child = keys(), parent = keys();
  const ct = Boolean(trial & 1), pt = Boolean(trial & 2);
  const report = preflight(encode(child, ct ? '\t' : ','), ct, 'key',
    encode(parent, pt ? '\t' : ','), pt, 'key');
  assert.equal(report, expected(child, parent), 'reference mismatch in trial ' + trial);
  assert.doesNotMatch(report, /private|secret|constructor|__proto__/);
}
const size = 20000;
const master = Array.from({length:size}, (_,i) => String(i+1)).join('\n');
const lookup = Array.from({length:size}, (_,i) => '00' + (i+1)).join('\n');
const report = preflight('id\n'+lookup,false,'id','id\n'+master,false,'id');
assert.equal(report.match(/\tFALSE_MATCH\t/g)?.length, size);
assert.ok(report.endsWith('DRIFT\tFALSE_MATCH\t20001\t1\t20001\t0\t1\n'));
console.log('PASS: 512 reference joins, 4 delimiter pairs, 20,000 x 20,000 indexed lookup.');
// The standard preview check also covers the two-column export.
require('./check-scoped.cjs');
