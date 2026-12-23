#!/usr/bin/env node
/* Последний штрих после tools/make.py: страница скачивания и QR-карточка в плакатном стиле игры.
   node games/geografiya/src/finish.js      → dist/skachat.html, dist/qr.png (1800×2250)
   Карточка рисуется прямо в готовой игре: те же шрифты, фотография и буквы-волны. */
const fs = require('fs'), path = require('path'); const {chromium} = require('playwright');
const G = path.resolve(__dirname, '..'), D = path.join(G, 'dist'); const C = JSON.parse(fs.readFileSync(path.join(G, 'config.json'), 'utf8'));
fs.copyFileSync(path.join(__dirname, 'skachat.html'), path.join(D, 'skachat.html'));
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({viewport: {width: 1200, height: 1500}, deviceScaleFactor: 1.5});
  await p.goto('file://' + path.join(D, 'index.html')); await p.waitForFunction(() => GEO.on); await p.evaluate(() => document.fonts.ready);
  await p.evaluate(url => {
    const q = qrcode(0, 'H'); q.addData(url); q.make(); const n = q.getModuleCount(); let d = ''; for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (q.isDark(y, x)) d += `M${x} ${y}h1v1h-1z`;
    const cut = x => 604 - 44 * Math.sin(x / 1200 * TAU * .86 + .45) + 16 * Math.sin(x / 1200 * TAU * 1.9 + 1.4);
    const w = geoWave('ГЕОГРАФИЯ', {x0: 74, x1: 1126, gap: -14, top: (u, x) => cut(x) + 16, bot: u => 812 + 16 * Math.sin(u * TAU * .8 + 2.4)});
    const el = document.createElement('div'); el.id = 'card';
    el.innerHTML = `<style>#card{position:fixed;inset:0;z-index:99;width:1200px;height:1500px;background:var(--ink);color:var(--ink);overflow:hidden}
     #card .p{position:absolute;inset:10px;background:radial-gradient(ellipse 70% 60% at 50% 45%,rgba(236,237,222,.15),transparent 72%),linear-gradient(180deg,transparent 60%,rgba(11,12,9,.24)),var(--paper)}
     #card .h{position:absolute;left:0;top:0;width:1200px;height:760px;overflow:hidden}#card .h svg{position:absolute;left:-196px;top:-56px;width:1500px;height:806px}
     #card .h::after{content:"";position:absolute;inset:0;background:var(--grain);opacity:.5}
     #card>svg{position:absolute;left:0;top:0;width:1200px;height:1500px}
     #card .b{position:absolute;inset:-3px;border:29px solid var(--ink)}
     #card .pill{position:absolute;top:868px;height:58px;padding:0 28px;border:4px solid var(--ink);border-radius:29px;display:flex;align-items:center;font:26px/1 var(--wide);text-transform:uppercase}
     #card .q{position:absolute;left:74px;top:964px;width:462px;height:462px;border-radius:52px;background:var(--cream);padding:36px}#card .q svg{display:block;width:100%;height:100%}
     #card .t{position:absolute;left:590px;right:74px;top:972px;font:58px/1.06 var(--nar);text-transform:uppercase;text-wrap:balance}
     #card .u{position:absolute;left:590px;right:74px;bottom:76px;font-weight:700;font-size:25px;line-height:1.25;letter-spacing:-.01em}
     #card .g{position:absolute;right:74px;bottom:170px;width:150px;height:150px;fill:none;stroke:var(--ink);stroke-width:3.4}</style>
     <div class="p"></div><div class="h" style="clip-path:path('${geoCut(cut, 1200, 20)}')">${geoWide('hero', 1600, 860)}</div>
     <svg viewBox="0 0 1200 1500">${w.map(x => `<path d="${x}"/>`).join('')}</svg>
     <div class="pill" style="left:74px">${document.querySelector('#intro .eyebrow').textContent}</div><div class="pill" style="right:74px;background:var(--ink);color:var(--cream)">Своя игра</div>
     <div class="q"><svg viewBox="0 0 ${n} ${n}" shape-rendering="crispEdges"><path d="${d}" fill="#0b0c09"/></svg></div>
     <div class="t">Наведите камеру телефона&nbsp;— откроется игра</div><svg class="g" viewBox="-50 -50 100 100" style="left:590px;top:auto;width:150px;height:150px"><path d="${geoGlobe(47, 12)}"/></svg>
     <div class="u">${url.replace(/^https:\/\//, '').replace(/\/$/, '').replace(/\//g, '/<wbr>')}</div><div class="b"></div>`;
    document.body.appendChild(el);
  }, C.site + C.id + '/');
  await p.waitForTimeout(700); await p.screenshot({path: path.join(D, 'qr.png')}); await b.close();
  require('child_process').execFileSync('python3', ['-c', 'import sys;from PIL import Image;p=sys.argv[1];Image.open(p).convert("RGB").quantize(160,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).save(p,optimize=True)', path.join(D, 'qr.png')]);  // зерно бумаги тяжёлое: палитра вместо полного цвета
  console.log('страница скачивания и QR-карточка готовы:', D);
})().catch(e => { console.error('СБОЙ:', e.message); process.exit(1); });
