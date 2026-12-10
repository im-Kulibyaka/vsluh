#!/usr/bin/env node
/* QR-код на игру: карточка для печати или показа на экране.
   node tools/qr_card.js games/<id> [папка]   → qr.png (карточка 1200×1500), qr.svg (только код) в папке (по умолчанию games/<id>/dist)
   Ссылка — site + id + "/" из config.json; цвета — из стиля игры. */
const fs = require('fs'), path = require('path'), {execFileSync} = require('child_process');
const {chromium} = require('playwright');
const qrcode = require(path.join(__dirname, 'node_modules', 'qrcode-generator'));
const G = path.resolve(process.argv[2] || path.join(__dirname, '../games/kapitanskaya'));
const OUT = path.resolve(process.argv[3] || path.join(G, 'dist'));
const C = JSON.parse(fs.readFileSync(path.join(G, 'config.json'), 'utf8'));
const url = C.site + C.id + '/';
// цвета стиля игры (через style_lib), иначе тёмно-синий
let T = {bg: '#0e1418', text: '#e6eef3', primary: '#2f6f98', gold: '#9cc04a', paper: '#d6e3eb'};
try {
  T = JSON.parse(execFileSync('python3', ['-c', `import sys,json;sys.path.insert(0,${JSON.stringify(__dirname)});import style_lib as S;C=json.load(open(${JSON.stringify(path.join(G, 'config.json'))}));print(json.dumps(S.tokens(S.load_style(${JSON.stringify(G + '/')},C))))`]).toString());
} catch (e) { console.warn('цвета стиля не прочитаны, беру стандартные:', e.message.split('\n')[0]); }
const q = qrcode(0, 'H'); q.addData(url); q.make();
const svg = q.createSvgTag({cellSize: 10, margin: 2, scalable: true}).replace('<svg ', '<svg role="img" aria-label="QR-код: ' + url + '" ');
fs.mkdirSync(OUT, {recursive: true});
fs.writeFileSync(path.join(OUT, 'qr.svg'), svg);
const esc = s => String(s || '').replace(/[&<>"]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'}[c]));
const html = `<!doctype html><meta charset="utf-8"><style>
@import url('https://fonts.googleapis.com/css2?family=Prata&family=Montserrat:wght@500;700&display=swap&subset=cyrillic');
html,body{margin:0;width:1200px;height:1500px}
body{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:34px;background:radial-gradient(ellipse 90% 60% at 50% 0%,${T.primary}55,transparent 70%),${T.bg};color:${T.text};font-family:Montserrat,Arial,sans-serif;text-align:center}
.eb{font-size:30px;letter-spacing:.35em;text-transform:uppercase;color:${T.gold};font-weight:700}
h1{font-family:Prata,Georgia,serif;font-weight:400;font-size:${C.title.length > 18 ? 76 : 96}px;line-height:1.1;margin:0 60px}
.qr{background:#fff;padding:34px;border-radius:28px;box-shadow:0 30px 70px rgba(0,0,0,.5),0 0 0 8px ${T.gold}}
.qr svg{display:block;width:700px;height:700px}
.hint{font-size:34px;font-weight:500}
.url{font-size:26px;color:${T.muted || T.text};opacity:.85;letter-spacing:.02em}
</style><div class="eb">Своя игра${C.grade ? ' · ' + esc(C.grade) : ''}</div><h1>${esc(C.title)}</h1><div class="qr">${svg}</div>
<div class="hint">Наведите камеру телефона — откроется игра</div><div class="url">${esc(url.replace(/^https:\/\//, ''))}</div>`;
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({viewport: {width: 1200, height: 1500}, deviceScaleFactor: 2});
  await p.setContent(html); await p.waitForTimeout(1500);
  await p.screenshot({path: path.join(OUT, 'qr.png')}); await b.close();
  console.log('QR на игру:', url, '→', path.join(OUT, 'qr.png'));
})().catch(e => { console.error('СБОЙ:', e.message); process.exit(1); });
