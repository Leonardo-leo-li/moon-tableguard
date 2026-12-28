// Independent nested loops. Compare the entire report without indexing or
// building composite strings. Data is synthetic, including quoted controls.
'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const engine = require(path.resolve(process.argv[2] || '_build/js/release/build/preview/preview.js'));
const project = x => /^[0-9]+$/.test(x) ? x.replace(/^0+(?=\d)/,'') : x;
const csv = (rows, tsv) => rows.map(row => row.map(x => '"'+x.replaceAll('"','""')+'"')
  .join(tsv?'\t':',')).join('\r\n');
const report = (child,parent) => {
  const structural=[], exact=[], keys=[], drift=[];
  const issue=(set,step,code,i,col,j=0,a='-',b='-')=>
    set.push([step,code,i+2,col,j,a,b].join('\t'));
  // Parent input is [identifier, scope], child [scope, identifier].
  parent.forEach(([v,s],i)=>{
    if(!s || !v)return issue(structural,'PARENT','BLANK_KEY',i,s?1:2);
    const earlier=parent.slice(0,i);
    const dup=earlier.findIndex(([x,k])=>k===s && x===v);
    if(dup>=0)return issue(structural,'PARENT','DUPLICATE_KEY',i,1,dup+2);
    const collapse=earlier.findIndex(([x,k])=>k===s && project(x)===project(v));
    if(collapse>=0)issue(keys,'KEY','DECIMAL_KEY_COLLISION',i,1,collapse+2);
  });
  child.forEach(([s,v],i)=>{
    if(!s || !v)return issue(exact,'EXACT','BLANK_REFERENCE',i,s?2:1);
    const same=[], newly=[];
    parent.forEach(([x,k],j)=>{
      if(k!==s || !x)return;
      if(v===x)same.push(j+2);
      else if(project(v)===project(x))newly.push(j+2);
    });
    const a=same.length, b=a+newly.length;
    if(!a)issue(exact,'EXACT','UNKNOWN_REFERENCE',i,2);
    if(a>1)issue(exact,'EXACT','AMBIGUOUS_REFERENCE',i,2,same[0]);
    if(!newly.length)return;
    const code=a>1?'EXPANDED_AMBIGUITY':a===1?'NEW_AMBIGUITY':
      b===1?'FALSE_MATCH':'FALSE_AMBIGUITY';
    issue(drift,'DRIFT',code,i,2,newly[0],a,b);
  });
  return [['OK',child.length,parent.length].join('\t'),...structural,...exact,...keys,...drift,''].join('\n');
};
let seed=1447;
const take=values=>{
  seed=(Math.imul(seed,1664525)+1013904223)>>>0;
  return values[(seed>>>8)%values.length];
};
const stores=['PRIVATE_scope','A|B','A','1','01','x:y','x','\t','地\n区','', '🖇️','__proto__',' '];
const ids=['PRIVATE_id','001','1','01','001','1','0','00','７','07','7','A','B|C','C',
  'y:7',',\n"',' ', '', '1'.repeat(120), '0'+'1'.repeat(120)];
const run=(child,parent,ct,pt)=>engine.preflight_scoped(
  csv([['scopeA','keyA'],...child],ct),ct,'keyA',
  csv([['keyB','scopeB'],...parent],pt),pt,'keyB','scopeA','scopeB');
const seen=new Set();
for(let n=0;n<512;n++){
  const child=Array.from({length:16},()=>[take(stores),take(ids)]);
  const parent=Array.from({length:23},()=>[take(ids),take(stores)]);
  child.push(['A|B','C'],['A','B|C'],['PRIVATE_scope','PRIVATE_id']);
  parent.push(['C','A|B'],['PRIVATE_id','PRIVATE_scope']);
  const actual=run(child,parent,Boolean(n&1),Boolean(n&2));
  assert.equal(actual,report(child,parent),'scoped comparison '+n);
  assert.doesNotMatch(actual,/PRIVATE|scopeA|scopeB|keyA|keyB/);
  for(const line of actual.split('\n'))if(line.startsWith('DRIFT\t'))seen.add(line.split('\t')[1]);
}
assert.equal(seen.size,4);
assert.equal(engine.preflight_scoped('s,k\nQ',false,'k','s,k\nQ',false,'k','s','s'),
  'OK\t1\t1\nCHILD\tRAGGED_RECORD\t2\t0\t0\t-\t-\nPARENT\tRAGGED_RECORD\t2\t0\t0\t-\t-\n'+
  'PARENT\tMISSING_KEY_CELL\t2\t2\t0\t-\t-\nEXACT\tMISSING_REFERENCE_CELL\t2\t2\t0\t-\t-\n');
console.log('PASS: 512 composite comparisons, four delimiter pairs and all four drift codes.');
