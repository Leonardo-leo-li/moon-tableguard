// Bundle the compiled CommonJS artifact with the local viewer.
// No npm install, web server, CDN, or access to private tables is needed.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const root = path.resolve(__dirname, '..');
const engine = path.resolve(process.argv[2] || '_build/js/release/build/preview/preview.js');
const dest = path.resolve(process.argv[3] || '_build/MoonTableGuard.html');
const script = fs.readFileSync(engine, 'utf8');
if (typeof require(engine).preflight !== 'function') throw Error('Missing preflight export');
if (typeof require(engine).preflight_scoped !== 'function') throw Error('Missing scoped export');
if (/<\/script/i.test(script)) throw Error('Unexpected script terminator');
const template = fs.readFileSync(path.join(root, 'tools', 'demo.html'), 'utf8');
const marker = '/* INLINE_COMPILED_CORE */';
if (template.split(marker).length !== 2) throw Error('Expected one bundle marker');
const home = process.env.MOON_HOME || path.join(os.homedir(), '.moon');
const core = path.join(home, 'lib', 'core');
const notices = [path.join(root, 'LICENSE'), path.join(core, 'LICENSE'), path.join(core, 'NOTICE')]
  .map(p => fs.readFileSync(p, 'utf8')).join('\n\n')
  .replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;');
fs.mkdirSync(path.dirname(dest), { recursive:true });
fs.writeFileSync(dest, template.replace('<!-- NOTICES -->', () => notices)
  .replace(marker, () => script), 'utf8');
console.log('Offline viewer:', dest);
