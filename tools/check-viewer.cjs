// Offline smoke test. Run the exact inlined engine and viewer against a
// minimal document without a network, file system or storage in its scope.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const html = fs.readFileSync(process.argv[2] || '_build/MoonTableGuard.html', 'utf8');
assert.match(html, /connect-src 'none'/);
assert.match(html, /International Digital Economy Academy/);
assert.doesNotMatch(html, /<script[^>]*src=|INLINE_COMPILED_CORE|<!-- NOTICES -->/i);
const bodies = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
assert.equal(bodies.length, 1);
const node = () => ({
  value:'', dataset:{}, children:[], textContent:'',
  setAttribute(k,v){this[k]=v}, addEventListener(k,v){this['on'+k]=v},
  append(...items){this.children.push(...items)}, replaceChildren(...items){this.children=items},
  click(){this.onclick?.()},
});
const nodes = new Map([...html.matchAll(/\sid="([^"]+)"/g)].map(m=>[m[1],node()]));
const filters = [...html.matchAll(/data-f="(\w+)"[^>]*>([^<]+)/g)].map(m=>({
  ...node(),dataset:{f:m[1]},textContent:m[2],
}));
const el = k=>{assert.ok(nodes.has(k),'expected element '+k);return nodes.get(k)};
el('scenario').value='0';
const document={getElementById:el,createElement:node,querySelectorAll:()=>filters};
let download;
const context = vm.createContext({document,Blob,TextDecoder,
  URL:{createObjectURL:b=>{download=b;return 'blob:local'},revokeObjectURL(){}},
  setTimeout:fn=>fn(),
});
vm.runInContext(bodies[0][1],context,{timeout:5000});
async function exercise() {
  assert.match(el('status').textContent,/明细 5 条 · 主表 5 条 · 共 8 项/);
  assert.equal(el('rows').children.length,8);
  filters.find(b=>b.dataset.f==='drift').click();
  assert.equal(el('rows').children.length,3);
  el('save').click();
  const text = await download.text();
  assert.equal(text.trimEnd().split('\n').length,9);
  assert.doesNotMatch(text,/A0[1-5]|胶带|纸杯|007/);
  assert.match(text,/FALSE_MATCH/);
  el('scenario').value='1';el('example').click();
  assert.match(el('status').textContent,/明细 4 条 · 主表 3 条/);
  el('scenario').value='2';el('example').click();
  assert.equal(el('rows').children.length,0);
  assert.equal(el('save').disabled,true);
  el('rawA').value='流水,编号\n"unclosed';
  el('rawA').oninput();el('run').click();
  assert.match(el('status').textContent,/缺少结束引号/);
  el('rawA').value='流水,编号\n'+Array(37).fill('r,0003').join('\n');
  el('run').click();assert.equal(el('rows').children.length,30);
  el('next').click();assert.equal(el('rows').children.length,7);
  el('prev').click();assert.equal(el('rows').children.length,30);
  el('keyA').value='wrong';el('run').click();
  assert.match(el('status').textContent,/未进行逐行匹配/);
  el('fileA').files=[{name:'example.tsv',size:12,arrayBuffer:async()=>new TextEncoder().encode('ref\n42')}];
  await el('fileA').onchange();
  assert.equal(el('fmtA').value,'tsv');
  assert.equal(el('rawA').value,'ref\n42');
  el('fileB').files=[{name:'large.csv',size:2**22}];await el('fileB').onchange();
  assert.equal(el('rawB').value,'');assert.equal(el('save').disabled,true);
  el('clear').click();assert.equal(el('rawA').value,'');
  console.log('PASS: offline samples, filters, export, errors, paging, file inputs and reset.');
}
exercise().catch(e=>{console.error(e);process.exitCode=1});
