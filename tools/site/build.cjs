'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { check } = require('./check.cjs');
const root = path.resolve(__dirname, '../..');
const read = name => fs.readFileSync(path.join(__dirname, name), 'utf8');
const repo = 'https://github.com/Leonardo-leo-li/moon-tableguard';
const ref = /^[0-9a-f]{40}$/.test(process.env.GITHUB_SHA || '') ? process.env.GITHUB_SHA : 'main';
const site = path.join(root, '_build/pages');
const engine = read('../../_build/js/release/build/preview/preview.js');
const sample = read('sample.js');
const offline = read('../../_build/MoonTableGuard.html');
if (!offline.includes(engine)) throw Error('Run node tools/build-demo.cjs after building preview');
const notices = offline.match(/<pre [^>]*>([\s\S]*?)<\/pre>/);
if (!notices || !notices[1].includes('International Digital Economy Academy')) throw Error('License missing');
const values = { REPO: repo, REF: ref, LABEL: ref.slice(0, 7), NOTICES: notices[1],
  ENGINE: engine, SAMPLE: sample, UI: read('ui.js') };
const index = read('index.html').replace(/@@([A-Z]+)@@/g, (marker, k) => values[k] || marker);
const viewer = offline.replace('<div class="local">',
    '<a id="compareStore" style="color:white" href="./index.html">← 门店对照</a><div class="local">')
  .replace('无网络请求', '表格不上传')
  .replace('</script>', () => sample + '\n' + read('viewer.js') + '\n</script>');

check(index, viewer);
const files = { 'index.html': index, 'viewer.html': viewer };
fs.mkdirSync(site, { recursive: true });
for (const f of fs.readdirSync(site, { withFileTypes: true })) {
  if (!f.isFile() || !Object.hasOwn(files, f.name)) throw Error('Unexpected file in _build/pages');
}
for (const [name, data] of Object.entries(files)) fs.writeFileSync(path.join(site, name), data);
console.log('Built _build/pages/index.html and viewer.html');
