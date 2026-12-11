#!/usr/bin/env node
/* Генерирует firmware/krisa37-hid/net_page.h из irbis/touch/index.html.
 * Донгл отдаёт ту же страницу krisa touch по http://krisa37.local — она сама выбирает
 * транспорт: http → WebSocket (Wi-Fi, работает в Safari на iPhone). %TOKEN% подставляет прошивка.
 * Убираем то, чего на донгле нет (манифест/иконки/шрифты/service worker) — чтобы не было 404 офлайн. */
const fs = require('fs');
const path = require('path');
const ROOT = path.resolve(__dirname, '..');
const SRC = path.join(ROOT, 'irbis/touch/index.html');
const OUT = path.join(ROOT, 'firmware/krisa37-hid/net_page.h');

let html = fs.readFileSync(SRC, 'utf8');
html = html.replace(/<link\s+rel="?manifest"?[^>]*>/gi, '');
html = html.replace(/<link\s+rel="?icon"?[^>]*>/gi, '');
html = html.replace(/<link\s+rel="?apple-touch-icon"?[^>]*>/gi, '');
html = html.replace(/@font-face\{[^}]*\}/gi, '');                 // шрифты лежат на сайте, не на донгле
// регистрация service worker не нужна и невозможна на http — вырезаем строку целиком
html = html.replace(/if\s*\('serviceWorker'[^\n]*\n/g, '\n');
html = html.replace(/\n{3,}/g, '\n\n');

const tok = (html.match(/%TOKEN%/g) || []).length;
if (tok !== 1) { console.error('Ожидался ровно один %TOKEN%, найдено: ' + tok); process.exit(1); }
if (html.includes(')HTML"')) { console.error('В HTML есть последовательность )HTML" — raw-строка сломается'); process.exit(1); }

const header = '/* АВТОГЕНЕРАЦИЯ — не редактируйте. Источник: irbis/touch/index.html\n' +
  ' * Сгенерировано tools/gen_net_page.js. Правьте krisa touch и перегенерируйте. */\n' +
  '#pragma once\n' +
  'static const char NET_PAGE[] PROGMEM = R"HTML(' + html + ')HTML";\n';
fs.writeFileSync(OUT, header);
console.log('OK -> ' + path.relative(ROOT, OUT) + ' (' + html.length + ' байт HTML)');
