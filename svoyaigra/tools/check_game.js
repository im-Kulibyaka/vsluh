#!/usr/bin/env node
/* Проверка игры по шаблону svoyaigra — запускается make.py сразу после сборки, до озвучки.
   node tools/check_game.js games/<id> [--allow-reference]

   1. СИСТЕМЫ (всегда все, как в шаблоне): 5 тем × 10 вопросов, коты, вопрос на 1000, 12+ заданий на «+» 100–250,
      названия команд для голоса, фразы и правила для голоса, два голоса, правила со штрафами и пультом, ключ ведущего,
      адрес сайта для QR, свой ключ сохранения, все иллюстрации на месте.
   2. СВОЙ ВИД: стиль и иллюстрации не скопированы с эталона «Капитанская дочка» (кроме самой эталонной игры).
      Если пользователь сам просит «как в Капитанской дочке» — "reuseReferenceLook": true в config.json или --allow-reference.
   3. Нет заглушек «ЗАМЕНИТЬ». */
const fs = require('fs'), path = require('path'), vm = require('vm');
const ROOT = path.resolve(__dirname, '..'), G = path.resolve(process.argv[2] || ROOT + '/games/kapitanskaya');
const allowRef = process.argv.includes('--allow-reference');
const REF = ROOT + '/games/kapitanskaya';
const err = [], warn = [], ok = [];
const rd = f => fs.readFileSync(f, 'utf8');
const C = JSON.parse(rd(G + '/config.json'));
const isRef = path.resolve(G) === path.resolve(REF);

function load(file, names) {
  const kit = rd(ROOT + '/engine/art_kit.js');
  let src = rd(file);
  if (/const ART=\{/.test(src) && !/\n\};?\s*$/.test(src)) src = src.replace(/,?\s*$/, '') + '\n};';  // art.js без закрывающей скобки: кот и значок 1000 добавляет сборка
  const code = kit + '\n' + src + '\n;({' + names.map(n => `${n}:typeof ${n}!=="undefined"?${n}:undefined`).join(',') + '})';
  return vm.runInNewContext(code, { console, Math, JSON, Array, Object, String, Number });
}
const strip = s => String(s || '').replace(/<[^>]+>/g, '').trim();

// ---------- 1. системы ----------
let D;
try { D = load(G + '/content.js', ['THEMES', 'CATS', 'FINAL', 'FINAL_PLUS', 'FINAL_PLUS_RAW', 'TEAM_NAMES', 'VPH']); }
catch (e) { err.push('content.js не выполняется: ' + e.message); D = {}; }
const T = D.THEMES || [];
if (T.length !== 5) err.push(`тем ${T.length}, нужно 5`);
let cats = 0;
T.forEach((t, i) => {
  if (!t.name) err.push(`тема ${i + 1}: нет названия`);
  if (!t.q || t.q.length !== 10) err.push(`тема «${t.name}»: вопросов ${t.q ? t.q.length : 0}, нужно 10`);
  (t.q || []).forEach((q, j) => {
    if (q.cat) { cats++; return }
    if (!strip(q.q) || !strip(q.a)) err.push(`тема «${t.name}», ${(j + 1) * 10}: пустой вопрос или ответ`);
  });
});
if (cats < 1) err.push('нет ни одного кота в мешке ({cat:true})');
if (!D.CATS || Object.keys(D.CATS).length < cats) err.push(`котов на табло ${cats}, а вопросов кота (CATS) ${D.CATS ? Object.keys(D.CATS).length : 0}`);
if (!D.FINAL || !strip(D.FINAL.q) || !strip(D.FINAL.a)) err.push('нет вопроса на 1000 (FINAL.q/a)');
else if (!D.FINAL.say) err.push('FINAL.say — текст вопроса на 1000 словами для голоса');
const P = D.FINAL_PLUS_RAW || [];
if (P.length < 12) err.push(`заданий на «+» ${P.length}, нужно не меньше 12`);
P.forEach((p, i) => {
  if (!(p.value >= 100 && p.value <= 250)) err.push(`«+» ${i + 1}: стоимость ${p.value}, нужно 100–250`);
  if (!strip(p.q) || !strip(p.a)) err.push(`«+» ${i + 1}: пустое задание или ответ`);
  if (!p.say) err.push(`«+» ${i + 1}: нет say (текст для голоса)`);
});
if (P.length && P[P.length - 1].value < P[0].value) warn.push('стоимость заданий на «+» должна расти к концу');
if (!D.TEAM_NAMES || D.TEAM_NAMES.length < 12) err.push(`названий команд ${D.TEAM_NAMES ? D.TEAM_NAMES.length : 0}, нужно 12`);
if (!D.VPH || !D.VPH.rules) err.push('VPH.rules — правила словами для голоса');
else if (!/штраф/i.test(D.VPH.rules)) err.push('VPH.rules: нет пункта о штрафах');

const need = ['id', 'title', 'file', 'grade', 'titleLines', 'subtitle', 'foot', 'brand', 'catTheme', 'finalArt', 'storageKey', 'site', 'repo', 'adminPub', 'adminSalt', 'voices', 'rules'];
need.forEach(k => { if (C[k] === undefined || C[k] === '') err.push(`config.json: нет «${k}»`) });
if (C.id && path.basename(G) !== C.id) err.push(`config.id «${C.id}» не совпадает с папкой «${path.basename(G)}»`);
const v = C.voices || [];
if (!(v.includes('irina') && v.includes('dmitri'))) err.push('config.voices: нужны оба голоса ["irina","dmitri"]');
const rules = (C.rules || []).join(' ');
if (!/штраф/i.test(rules)) err.push('config.rules: нет пункта о жёстких штрафах (списывание, тишина)');
if (!/пульт|телефон|QR/i.test(rules)) err.push('config.rules: нет пункта о пульте с телефона');
if (!/^https:\/\/.+\/$/.test(C.site || '')) err.push('config.site: адрес сайта со слешем в конце (для QR пульта)');
if (!isRef) {
  const R = JSON.parse(rd(REF + '/config.json'));
  if (C.storageKey === R.storageKey) err.push('config.storageKey такой же, как у эталона — сохранения игр перепутаются');
  if (C.file === R.file) err.push('config.file такой же, как у эталона');
  const RD = load(REF + '/content.js', ['THEMES', 'FINAL_PLUS_RAW']);
  const qs = x => new Set((x || []).flatMap(t => (t.q || []).filter(q => !q.cat).map(q => strip(q.q))));
  const mine = qs(T), refq = qs(RD.THEMES); const dup = [...mine].filter(q => refq.has(q)).length;
  const pdup = P.filter(p => (RD.FINAL_PLUS_RAW || []).some(r => strip(r.q) === strip(p.q))).length;
  if (dup + pdup > 0 && C.title !== R.title) err.push(`в игре остались вопросы эталона «${R.title}»: ${dup} на табло, ${pdup} на «+» — замени на вопросы по теме игры`);
}

let A = {};
try { A = load(G + '/art.js', ['ART']).ART || {}; } catch (e) { err.push('art.js не выполняется: ' + e.message); }
const artKeys = new Set(['portrait', 'school', 'words', 'stage', C.finalArt]);
T.forEach(t => t.art && artKeys.add(t.art)); P.forEach(p => p.art && artKeys.add(p.art));
artKeys.delete('gold'); artKeys.delete('cat'); artKeys.delete(undefined);
for (const k of artKeys) {
  if (typeof A[k] !== 'function') { err.push(`art.js: нет иллюстрации «${k}»`); continue }
  try { const s = A[k](); if (!/<svg/.test(s)) err.push(`art.js: «${k}» не возвращает SVG`) } catch (e) { err.push(`art.js: «${k}» падает: ${e.message}`) }
}

// ---------- 2. свой вид (не эталон) ----------
const reuse = allowRef || C.reuseReferenceLook === true;
if (!isRef) {
  const st = C.style;
  const plainInk = st === undefined || st === 'ink-sky' || (typeof st === 'object' && (st.preset || 'ink-sky') === 'ink-sky' && !st.palette);
  if (plainInk && !reuse) err.push('стиль — эталонный «ink-sky» без изменений: подбери стиль по теме/референсам (tools/style.py), см. SKILL.md 4a');
  const RA = load(REF + '/art.js', ['ART']).ART;
  const norm = f => String(f).replace(/\s+/g, '');
  const same = Object.keys(A).filter(k => RA[k] && norm(A[k]) === norm(RA[k]));
  if (same.length && !reuse) err.push('иллюстрации скопированы с эталона: ' + same.join(', ') + ' — нарисуй свои по теме игры');
  if (norm(rd(G + '/art.js')).includes(norm('Object.assign(AK,{ink:"#17222c",stone:"#aab4bb"')) && !reuse) warn.push('палитра иллюстраций (AK) эталонная — подбери под стиль игры');
  if (reuse) warn.push('вид эталона разрешён (reuseReferenceLook) — только если пользователь сам просил');
}

// ---------- 3. заглушки ----------
for (const f of ['config.json', 'content.js', 'art.js', 'pron.json']) {
  if (fs.existsSync(G + '/' + f) && /ЗАМЕНИТЬ/.test(rd(G + '/' + f))) err.push(`${f}: осталась заглушка «ЗАМЕНИТЬ»`);
}

const stats = `тем ${T.length}, вопросов ${T.reduce((s, t) => s + (t.q || []).filter(q => !q.cat).length, 0)}, котов ${cats}, «+» ${P.length}, команд-названий ${(D.TEAM_NAMES || []).length}, иллюстраций ${artKeys.size}`;
console.log('ПРОВЕРКА ПО ШАБЛОНУ:', path.basename(G), '—', stats);
warn.forEach(w => console.log('  ! ' + w));
err.forEach(e => console.log('  ✗ ' + e));
if (err.length) { console.log(`ОШИБОК: ${err.length} — исправь и запусти снова`); process.exit(1) }
console.log('  ✓ все системы шаблона на месте' + (isRef ? '' : ', вид свой'));
