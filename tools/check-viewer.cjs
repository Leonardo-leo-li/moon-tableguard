// Offline smoke test. Run the exact inlined engine and viewer against a
// minimal document without a network, file system or storage in its scope.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const html = fs.readFileSync(process.argv[2] === '-' ? 0 :
  process.argv[2] || '_build/MoonTableGuard.html', 'utf8');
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
// The textarea value getter exposes LF even when a loaded file has CR/CRLF.
for(const name of ['rawA','rawB']){
  let display='';
  Object.defineProperty(el(name),'value',{
    get(){return display},
    set(value){display=String(value).replace(/\r\n?/g,'\n')},
  });
}
el('scenario').value='0';
const document={getElementById:el,createElement:node,querySelectorAll:()=>filters};
let download;
const context = vm.createContext({document,Blob,TextDecoder,
  URL:{createObjectURL:b=>{download=b;return 'blob:local'},revokeObjectURL(){}},
  setTimeout:fn=>fn(),
});
vm.runInContext(bodies[0][1],context,{timeout:5000});
function edit(name,value){el(name).value=value;el(name).oninput()}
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
  el('scenario').value='3';el('example').click();
  assert.match(el('status').textContent,/范围＋编号 · 明细 5 条 · 主表 4 条 · 共 3 项/);
  el('save').click();
  const scoped=await download.text();
  assert.doesNotMatch(scoped,/门店|分店|沪|京|深|008|AMBIGUOUS|DUPLICATE/);
  assert.match(scoped,/DRIFT\tFALSE_MATCH\t5\t2\t4\t0\t1/);
  el('scopeA').value='';el('scopeA').oninput();assert.equal(el('save').disabled,true);
  el('run').click();assert.match(el('status').textContent,/同时填写/);
  el('scopeA').value='货号';el('run').click();el('save').click();
  assert.match(await download.text(),/REPEATED_CHILD_HEADER/);
  el('clear').click();assert.equal(el('scopeB').value,'');assert.equal(el('scopeA').value,'');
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
  await fileFidelity();
  await shopScope();
  console.log('PASS: offline samples, filters, export, errors, paging, file inputs and reset.');
}
async function shopScope(){
  const sales=['01,007','1,9','01,010'], stock=['01,007','1,9','1,010'];
  const expanded=[...stock,'01,7'];
  for(const side of ['A','B']){
    edit('fmt'+side,'csv');edit('key'+side,'sku');
  }
  async function check(lines,catalog,scoped){
    edit('rawA',['shop,sku',...lines].join('\n'));
    edit('rawB',['branch,sku',...catalog].join('\n'));
    edit('scopeA',scoped?'shop':'');edit('scopeB',scoped?'branch':'');
    el('run').click();
    // Derive record locations from the known edits, independently of the join.
    const expected=[];
    if(scoped)expected.push(['EXACT','UNKNOWN_REFERENCE',lines.indexOf('01,010')+2,2,0,'-','-']);
    if(catalog.includes('01,7')){
      const a=catalog.indexOf('01,007')+2,b=catalog.indexOf('01,7')+2;
      expected.push(['KEY','DECIMAL_KEY_COLLISION',Math.max(a,b),2,Math.min(a,b),'-','-']);
      expected.push(['DRIFT','NEW_AMBIGUITY',lines.indexOf('01,007')+2,2,b,1,2]);
    }
    assert.equal(el('status').textContent,(scoped?'范围＋编号 · ':'')+
      '明细 3 条 · 主表 '+catalog.length+' 条 · 共 '+expected.length+' 项发现');
    assert.equal(el('rows').children.length,expected.length);
    assert.equal(el('save').disabled,expected.length===0);
    if(!expected.length)return;
    download=undefined;el('save').click();
    const rows=(await download.text()).trimEnd().split('\n').slice(1);
    assert.deepEqual(rows,expected.map(row=>row.join('\t')));
  }
  // One missing item, then a silent cross-shop match, then three findings.
  await check(sales,stock,true);
  await check(sales,stock,false);
  await check(sales,expanded,true);
  function* orders(rows){
    if(!rows.length){yield [];return}
    for(const [i,item] of rows.entries())
      for(const rest of orders(rows.filter((_,j)=>j!==i)))yield [item,...rest];
  }
  let count=0;
  for(const lines of orders(sales))for(const list of [stock,expanded])
    for(const catalog of orders(list))for(const scoped of [true,false]){
      await check(lines,catalog,scoped);count++;
    }
  assert.equal(count,360);
  el('clear').click();
  console.log('PASS: cross-shop control (1, 0, 3 findings) and 360 row order and scope combinations.');
}
async function fileFidelity(){
  async function upload(side,text){
    const bytes=typeof text==='string'?new TextEncoder().encode(text):text;
    const file=el('file'+side);
    file.files=[{name:'example.csv',size:bytes.length,arrayBuffer:async()=>bytes.buffer}];
    await file.onchange();
  }
  function configure(){
    edit('keyA','id');edit('keyB','id');edit('scopeA','scope');edit('scopeB','branch');
  }
  const child=sep=>'scope,id\r\n"private'+sep+'zone",7';
  const parent=sep=>'id,branch\r\n7,"private'+sep+'zone"';
  async function mismatch(){
    el('run').click();
    assert.match(el('status').textContent,/共 1 项/);
    assert.equal(el('save').disabled,false);
    el('save').click();
    const body=await download.text();
    assert.match(body,/EXACT\tUNKNOWN_REFERENCE\t2\t2\t0\t-\t-/);
    assert.doesNotMatch(body,/private|zone|branch|scope/);
  }
  function clean(){
    el('run').click();assert.match(el('status').textContent,/共 0 项/);
    assert.equal(el('save').disabled,true);
  }
  for(const sep of ['\r','\r\n']){
    await upload('A',child(sep));await upload('B',parent('\n'));
    assert.equal(el('rawA').value,child('\n').replace(/\r\n/g,'\n'));
    configure();await mismatch();
    // Even a same-looking manual paste must release that side's file text.
    edit('rawA',child('\n'));clean();
    await upload('B',parent(sep));await mismatch();
    edit('rawB',parent('\n'));clean();
  }
  await upload('A',child('\r'));await upload('B',parent('\r'));clean();
  edit('rawA',child('\n'));await mismatch(); // B still retains its CR.
  await upload('A','\ufeff'+child('\r'));clean();
  await upload('A','\ufeff\ufeff'+child('\r'));
  el('run').click();assert.match(el('status').textContent,/表头不明确/);
  el('save').click();assert.match(await download.text(),/MISSING_CHILD_HEADER/);
  await upload('A',Uint8Array.from([0xff]));
  el('run').click();assert.match(el('status').textContent,/请填入/);
  await upload('A',child('\r'));clean();
  el('clear').click();configure();el('run').click();
  assert.match(el('status').textContent,/请填入/);
  await upload('A',child('\r'));await upload('B',parent('\n'));
  el('scenario').value='3';el('example').click();
  assert.match(el('status').textContent,/明细 5 条 · 主表 4 条 · 共 3 项/);
  // A delayed read must not resurrect cleared content, override manual input,
  // or erase a more recent successful load when the older operation fails.
  function delayed(){
    let resolve,reject;
    const task=new Promise((ok,fail)=>{resolve=ok;reject=fail});
    el('fileA').files=[{name:'slow.tsv',size:32,arrayBuffer:()=>task}];
    const done=el('fileA').onchange();
    return {
      done,finish:()=>resolve(new TextEncoder().encode('stale').buffer),
      fail:()=>reject(new Error('stale')),
    };
  }
  const clearing=delayed();
  el('clear').click();clearing.finish();await clearing.done;
  assert.equal(el('rawA').value,'');assert.equal(el('run').disabled,false);
  const editing=delayed();
  edit('rawA','manual');editing.finish();await editing.done;
  assert.equal(el('rawA').value,'manual');
  const replacing=delayed();
  await upload('A',child('\r'));replacing.fail();await replacing.done;
  await upload('B',parent('\n'));configure();await mismatch();
  el('clear').click();
  console.log('PASS: file CR/CRLF, one BOM only, independent edits, read failure, clear and sample reset.');
}
exercise().catch(e=>{console.error(e);process.exitCode=1});
