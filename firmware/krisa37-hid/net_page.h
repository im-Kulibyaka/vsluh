/* АВТОГЕНЕРАЦИЯ — не редактируйте. Источник: irbis/touch/index.html
 * Сгенерировано tools/gen_net_page.js. Правьте krisa touch и перегенерируйте. */
#pragma once
static const char NET_PAGE[] PROGMEM = R"HTML(<!doctype html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">
<meta name="theme-color" content="#000000">
<title>krisa touch</title>

<style>
  
  
  
  :root{
    --fg:#EDEDED; --dim:#8A8A8A; --line:#5C5C5C; --ink:#000; --panel:#0c0c0c; --bg:#000;
    --on:#EDEDED; --tfont:'VT323',ui-monospace,monospace; --bfont:ui-monospace,Menlo,Consolas,monospace; --radius:0px;
    --ok:#22c55e; --err:#ff6b6b;
  }
  *{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
  html,body{margin:0;height:100%;background:var(--bg);color:var(--fg);font-family:var(--bfont);
    overscroll-behavior:none;touch-action:manipulation}
  body{display:flex;flex-direction:column;max-width:760px;margin:0 auto;
    padding:max(8px,env(safe-area-inset-top)) 14px calc(8px + env(safe-area-inset-bottom))}
  .head{display:flex;align-items:baseline;gap:10px;margin:6px 0 2px}
  h1{font-family:var(--tfont);font-weight:400;letter-spacing:1px;margin:0;font-size:30px;line-height:1}
  .connpill{margin-left:auto;display:flex;align-items:center;gap:7px;font-size:12px;color:var(--dim);
    border:1px solid var(--line);border-radius:999px;padding:4px 10px;background:var(--panel)}
  .dot{width:9px;height:9px;border-radius:50%;background:var(--dim);flex:none;transition:background .2s}
  .connpill.on .dot{background:var(--ok);box-shadow:0 0 7px var(--ok)}
  .connpill.busy .dot{background:var(--fg);animation:pulse 1s infinite}
  .connpill.err .dot{background:var(--err)}
  @keyframes pulse{0%,100%{opacity:1}50%{opacity:.25}}
  .sub{color:var(--dim);font-size:13px;margin:0 0 10px}
  .warn{background:var(--panel);border:1px solid var(--line);border-radius:var(--radius);
    padding:9px 11px;font-size:12.5px;color:var(--dim);margin:0 0 10px;line-height:1.45}
  .warn b{color:var(--fg)}
  .tabs{display:flex;gap:8px;margin:0 0 12px}
  .tab{flex:1;font-family:var(--tfont);font-size:22px;letter-spacing:.5px;padding:10px;cursor:pointer;
    background:var(--panel);border:1px solid var(--line);border-radius:var(--radius);color:var(--fg);text-align:center}
  .tab.on{background:var(--on);color:var(--ink);border-color:var(--fg)}
  .page{display:none;flex:1;min-height:0;flex-direction:column}
  .page.on{display:flex}
  .row{display:flex;gap:8px;margin:8px 0}
  .row.wrap{flex-wrap:wrap}
  button,.btn{font-family:var(--tfont);font-size:18px;letter-spacing:.5px;padding:12px 10px;cursor:pointer;
    background:var(--panel);border:1px solid var(--line);border-radius:var(--radius);color:var(--fg);flex:1;min-width:0;
    transition:transform .04s}
  button.big{background:var(--on);color:var(--ink);border-color:var(--fg)}
  button:active,.btn:active{background:var(--on);color:var(--ink);transform:scale(.98)}
  button[disabled]{opacity:.4;pointer-events:none}
  .st{font-size:13px;color:var(--dim);margin:2px 0 0;min-height:17px;display:flex;align-items:center;gap:7px}
  .st.ok{color:var(--fg)} .st.ok .dot{background:var(--ok)}
  .st.err{color:var(--err)} .st.err .dot{background:var(--err)}
  .st.busy .dot{background:var(--fg);animation:pulse 1s infinite}
  /* --- чувствительность --- */
  .sens{display:flex;align-items:center;gap:10px;margin:10px 0 0;color:var(--dim);font-size:12px;
    text-transform:uppercase;letter-spacing:1px}
  .sens input[type=range]{flex:1;accent-color:var(--on);height:22px;background:transparent}
  /* --- тачпад --- */
  .pad{position:relative;flex:1;min-height:230px;margin:8px 0;
    background:var(--panel);border:1px solid var(--line);border-radius:var(--radius);
    touch-action:none;overflow:hidden;transition:border-color .12s}
  .pad.touch{border-color:var(--fg)}
  .pad.drag{border-color:var(--on)}
  .pad.drag::after{content:'';position:absolute;inset:0;background:var(--on);opacity:.07;pointer-events:none}
  .pad canvas{position:absolute;inset:0;width:100%;height:100%;display:block}
  .pad .hint{position:absolute;left:0;right:0;top:50%;transform:translateY(-50%);
    text-align:center;color:var(--dim);font-size:13.5px;pointer-events:none;padding:0 20px;line-height:1.6;
    transition:opacity .25s}
  .pad .badge{position:absolute;left:10px;top:9px;font-size:11px;letter-spacing:1px;text-transform:uppercase;
    color:var(--on);opacity:0;transition:opacity .15s;pointer-events:none}
  .pad.drag .badge{opacity:1}
  .mb{display:flex;gap:8px}
  .mb button{padding:16px 10px;font-size:16px;display:flex;flex-direction:column;gap:2px;line-height:1.1}
  .mb button small{font-size:10px;letter-spacing:.5px;opacity:.6;font-family:var(--bfont);text-transform:none}
  input,textarea{width:100%;font-family:var(--bfont);font-size:16px;padding:11px;color:var(--fg);
    background:var(--panel);border:1px solid var(--line);border-radius:var(--radius)}
  input::placeholder,textarea::placeholder{color:var(--dim)}
  .keys{display:grid;grid-template-columns:repeat(4,1fr);gap:7px}
  .keys button{font-size:15px;padding:11px 4px}
  details{border:1px solid var(--line);border-radius:var(--radius);background:var(--panel);padding:0 11px;margin:8px 0}
  summary{font-family:var(--tfont);font-size:18px;padding:11px 0;cursor:pointer;list-style:none;display:flex;align-items:center}
  summary::-webkit-details-marker{display:none}
  summary::before{content:'▸';color:var(--dim);margin-right:8px;font-size:14px}
  details[open] summary::before{content:'▾'}
  details>*:last-child{margin-bottom:11px}
  /* --- темы --- */
  .themes{display:grid;grid-template-columns:1fr 1fr;gap:10px}
  .tcard{border:1px solid var(--line);border-radius:var(--radius);padding:12px;cursor:pointer;position:relative;overflow:hidden}
  .tcard.on{outline:2px solid var(--fg);outline-offset:-2px}
  .tcard .nm{font-family:var(--tfont);font-size:20px;margin-bottom:8px}
  .tcard .sw{display:flex;gap:5px}
  .tcard .sw i{width:20px;height:20px;border-radius:3px;display:block;border:1px solid rgba(255,255,255,.2)}
  .accent{color:var(--dim);font-size:13px;margin:16px 0 6px}
  .swatches{display:flex;gap:9px;flex-wrap:wrap}
  .swatches i{width:34px;height:34px;border-radius:50%;cursor:pointer;border:2px solid transparent;display:block}
  .swatches i.on{border-color:var(--fg)}
  /* --- кнопка помощи и туториал --- */
  .help{position:absolute;top:max(8px,env(safe-area-inset-top));right:14px;width:34px;height:34px;
    font-family:var(--tfont);font-size:20px;line-height:1;padding:0;flex:none;
    background:var(--panel);border:1px solid var(--line);border-radius:999px;color:var(--fg);cursor:pointer}
  .help:active{background:var(--on);color:var(--ink)}
  .tut{position:fixed;inset:0;z-index:50;display:none;background:rgba(0,0,0,.72);
    align-items:center;justify-content:center;padding:18px}
  .tut.on{display:flex}
  .tut-card{width:100%;max-width:420px;background:var(--panel);border:1px solid var(--line);
    border-radius:var(--radius);padding:22px 20px 18px;max-height:90vh;overflow:auto}
  .tut-h{font-family:var(--tfont);font-size:26px;margin:0 0 8px;letter-spacing:.5px}
  .tut-b{color:var(--dim);font-size:15px;line-height:1.5;margin:0 0 16px}
  .tut-b b{color:var(--fg)}
  .tut-dots{display:flex;gap:7px;justify-content:center;margin:0 0 16px}
  .tut-dots i{width:8px;height:8px;border-radius:50%;background:var(--line);display:block;transition:all .2s}
  .tut-dots i.on{background:var(--fg);width:20px;border-radius:5px}
  .tut-nav{display:flex;gap:8px}
  .tut-nav button{font-family:var(--tfont);font-size:18px;padding:12px 10px;cursor:pointer;
    background:var(--panel);border:1px solid var(--line);border-radius:var(--radius);color:var(--fg);flex:1}
  .tut-nav button.pri{background:var(--on);color:var(--ink);border-color:var(--fg);flex:2}
  .tut-skip{display:block;width:100%;text-align:center;margin-top:12px;color:var(--dim);
    font-size:13px;background:none;border:0;cursor:pointer;padding:4px}
</style>
</head>
<body>
  <button class="help" onclick="tutOpen(0)" title="как пользоваться" aria-label="помощь">?</button>
  <div class="head">
    <h1>krisa touch</h1>
  </div>
  <p class="sub">беспроводной тачпад для донгла krisa37</p>

  <div class="warn" id="warn"></div>

  <div class="tabs">
    <div class="tab on" data-p="pad" onclick="tab('pad')">Тачпад</div>
    <div class="tab" data-p="theme" onclick="tab('theme')">Темы</div>
  </div>

  <!-- ============ ТАЧПАД ============ -->
  <section class="page on" id="p-pad">
    <div class="row">
      <button class="big" id="conn" onclick="toggleConn()">Подключить донгл</button>
    </div>
    <p class="st" id="status"><span class="dot"></span><span id="statusTxt">не подключено</span></p>

    <div class="pad" id="pad">
      <canvas id="cv"></canvas>
      <span class="badge">выделение</span>
      <div class="hint" id="hint">ведите пальцем — курсор · коснитесь — клик<br>удержите и ведите — выделение · двумя пальцами — прокрутка<br>касание двумя — правый клик</div>
    </div>

    <div class="sens">
      <span>медленно</span>
      <input type="range" id="sens" min="0" max="1" step="0.01" aria-label="чувствительность">
      <span>быстро</span>
    </div>

    <div class="mb">
      <button id="bL" onmousedown="hold(1,1)" ontouchstart="hold(1,1,event)">ЛЕВАЯ<small>клик / удерж.</small></button>
      <button id="bM" onclick="clk(4)">СРЕДНЯЯ<small>колесо</small></button>
      <button id="bR" onclick="clk(2)">ПРАВАЯ<small>контекст</small></button>
    </div>

    <details>
      <summary>Ввод текста</summary>
      <div class="row"><input id="txt" placeholder="текст — отправится на компьютер" autocapitalize="off" autocomplete="off" spellcheck="false"></div>
      <div class="row">
        <button class="big" onclick="sendText()">Напечатать</button>
        <button onclick="key(0,0x28)">⏎ Enter</button>
      </div>
    </details>

    <details>
      <summary>Клавиши</summary>
      <div class="keys">
        <button onclick="key(0,0x29)">Esc</button>
        <button onclick="key(0,0x2A)">⌫ Backspace</button>
        <button onclick="key(0,0x2B)">⇥ Tab</button>
        <button onclick="key(0,0x2C)">␣ Space</button>
        <button onclick="key(0,0x52)">▲</button>
        <button onclick="key(0,0x51)">▼</button>
        <button onclick="key(0,0x50)">◀</button>
        <button onclick="key(0,0x4F)">▶</button>
        <button onclick="key(8,0)">⊞ Пуск</button>
        <button onclick="key(8,0x08)">Проводник</button>
        <button onclick="key(8,0x15)">Выполнить</button>
        <button onclick="key(1,0x06)">Копир.</button>
        <button onclick="key(1,0x19)">Встав.</button>
        <button onclick="key(1,0x1B)">Вырез.</button>
        <button onclick="key(1,0x1D)">Отмена</button>
        <button onclick="key(4,0x2B)">Alt+Tab</button>
      </div>
    </details>

    <details>
      <summary>Медиа и громкость</summary>
      <div class="row wrap">
        <button onclick="media(0xB6)">⏮ пред</button>
        <button onclick="media(0xCD)">⏯ пауза</button>
        <button onclick="media(0xB5)">⏭ след</button>
      </div>
      <div class="row wrap">
        <button onclick="media(0xEA)">🔉 тише</button>
        <button onclick="media(0xE2)">🔇 без звука</button>
        <button onclick="media(0xE9)">🔊 громче</button>
      </div>
    </details>

    <details id="wifiDetails">
      <summary>Wi-Fi донгла</summary>
      <p class="st" id="wifiSt" style="margin:2px 0 8px"><span class="dot"></span><span id="wifiTxt">донгл не подключён</span></p>
      <div class="row wrap">
        <button onclick="wifiSet(0)">выкл</button>
        <button onclick="wifiSet(1)">своя точка</button>
        <button onclick="toggleStaForm()">домашняя сеть…</button>
      </div>
      <div id="staForm" hidden>
        <div class="row"><input id="staSsid" placeholder="имя сети (SSID)" autocapitalize="off" autocomplete="off" spellcheck="false"></div>
        <div class="row"><input id="staPass" type="password" placeholder="пароль сети" autocapitalize="off" autocomplete="off" spellcheck="false"></div>
        <div class="row"><button class="big" onclick="wifiStaGo()">подключить донгл к сети</button></div>
      </div>
      <p class="st" style="margin:4px 0 2px;color:var(--dim)">«Своя точка» — донгл раздаёт свой Wi-Fi (пароль krisa3737), откройте на нём страницу тачпада. Нужна прошивка v2 («сеть»).</p>
    </details>
  </section>

  <!-- ============ ТЕМЫ ============ -->
  <section class="page" id="p-theme">
    <p class="sub">оформление приложения — сохраняется на этом устройстве</p>
    <div class="themes" id="themes"></div>
    <p class="accent">Цвет акцента</p>
    <div class="swatches" id="swatches"></div>
  </section>

  <!-- ============ ТУТОРИАЛ ============ -->
  <div class="tut" id="tut">
    <div class="tut-card">
      <h2 class="tut-h" id="tutH"></h2>
      <p class="tut-b" id="tutB"></p>
      <div class="tut-dots" id="tutDots"></div>
      <div class="tut-nav">
        <button id="tutBack" onclick="tutGo(-1)">Назад</button>
        <button class="pri" id="tutNext" onclick="tutGo(1)">Далее</button>
      </div>
      <button class="tut-skip" onclick="tutClose()">пропустить</button>
    </div>
  </div>

<script>
'use strict';
/* ====== ТУТОРИАЛ (показывается при первом запуске) ====== */
var TUT = [
  { h:'krisa touch', b:'Это беспроводной <b>тачпад для компьютера</b>: телефон управляет мышью и клавиатурой через донгл krisa37. Коротко покажем, как пользоваться.' },
  { h:'Подключение', b:'На <b>Android и ПК</b> (Chrome/Edge): нажмите <b>«Подключить донгл»</b> и выберите krisa37 — связь по Bluetooth.<br><br>На <b>iPhone</b> (Safari): управление идёт <b>по Wi-Fi</b> — включите Wi-Fi на донгле (прошивка v2), подключите телефон к его сети и откройте <b>http://krisa37.local</b>. Эта же страница откроется там и будет работать по Wi-Fi.' },
  { h:'Жесты', b:'<b>Ведите пальцем</b> — двигается курсор, и чем быстрее ведёте, тем дальше (как настоящий тачпад). <b>Коснитесь</b> — левый клик. <b>Удержите и ведите</b> — выделение (левая зажата). <b>Двумя пальцами</b> — прокрутка, а <b>касание двумя</b> — правый клик.' },
  { h:'Скорость и кнопки', b:'Ползунок <b>медленно/быстро</b> под полем настраивает чувствительность. Кнопки снизу — <b>левая, средняя, правая</b> мыши. Левую можно <b>удерживать</b> для перетаскивания.' },
  { h:'Текст, клавиши, темы', b:'Разделы внизу: <b>«Ввод текста»</b>, <b>«Клавиши»</b> (стрелки, Enter, копировать/вставить, Пуск), <b>«Медиа»</b> (громкость). Вкладка <b>«Темы»</b> — оформление и цвет.<br><br>Открыть подсказку снова — кнопка <b>«?»</b> вверху.' }
];
var tutI = 0;
function tutRender(){
  var s = TUT[tutI];
  document.getElementById('tutH').textContent = s.h;
  document.getElementById('tutB').innerHTML = s.b;
  var d = document.getElementById('tutDots'); d.innerHTML = '';
  TUT.forEach(function(_,i){ var el=document.createElement('i'); if(i===tutI) el.className='on'; d.appendChild(el); });
  document.getElementById('tutBack').style.visibility = tutI===0 ? 'hidden' : 'visible';
  document.getElementById('tutNext').textContent = tutI===TUT.length-1 ? 'Понятно' : 'Далее';
}
function tutOpen(i){ tutI = i||0; tutRender(); document.getElementById('tut').classList.add('on'); }
function tutGo(d){ tutI += d; if(tutI >= TUT.length){ tutClose(); return; } if(tutI<0) tutI=0; tutRender(); }
function tutClose(){ document.getElementById('tut').classList.remove('on'); try{ localStorage.setItem('kt_seen','1'); }catch(e){} }

/* ====== ПЕРЕКЛЮЧЕНИЕ ВКЛАДОК ====== */
function tab(p){
  document.querySelectorAll('.tab').forEach(t=>t.classList.toggle('on',t.dataset.p===p));
  document.querySelectorAll('.page').forEach(s=>s.classList.toggle('on',s.id==='p-'+p));
  if(p==='pad') fitCanvas();
}

/* ====== ТЕМЫ (как в приложении krisa37) ====== */
var THEMES = {
  terminal:  {nm:'Терминал',  fg:'#EDEDED', dim:'#8A8A8A', line:'#5C5C5C', panel:'#0c0c0c', bg:'#000000', ink:'#000000', tfont:"'VT323'", bfont:'ui-monospace,Menlo,Consolas,monospace', radius:'0px', sw:['#000','#0c0c0c','#EDEDED']},
  thermal:   {nm:'Тепловизор',fg:'#ffd166', dim:'#b07a2a', line:'#7a4a12', panel:'#160d03', bg:'#0a0600', ink:'#120a00', tfont:"'VT323'", bfont:'ui-monospace,Menlo,Consolas,monospace', radius:'0px', sw:['#0a0600','#ff7b00','#ffd166']},
  blueprint: {nm:'Чертёж',    fg:'#dbeafe', dim:'#6f8fb5', line:'#3a5a82', panel:'#0a1626', bg:'#061020', ink:'#061020', tfont:"'Manrope'", bfont:'Manrope,system-ui,sans-serif', radius:'0px', sw:['#061020','#1e3a5f','#dbeafe']},
  prism:     {nm:'Призма',    fg:'#f0eaff', dim:'#9a86d6', line:'#5a4a9a', panel:'#140f2a', bg:'#0b0820', ink:'#0b0820', tfont:"'Unbounded'", bfont:'Manrope,system-ui,sans-serif', radius:'16px', sw:['#8b6cff','#c86bff','#6bc8ff']}
};
var ACCENTS = ['#EDEDED','#39ff14','#ff6bd6','#ffd166','#6bc8ff','#ff5252','#c86bff','#00e5c0'];
var curTheme = localStorage.getItem('kt_theme') || 'terminal';
var curAccent = localStorage.getItem('kt_accent') || '';

function applyTheme(){
  var t = THEMES[curTheme] || THEMES.terminal, s = document.documentElement.style;
  s.setProperty('--fg',t.fg); s.setProperty('--dim',t.dim); s.setProperty('--line',t.line);
  s.setProperty('--panel',t.panel); s.setProperty('--bg',t.bg); s.setProperty('--ink',t.ink);
  s.setProperty('--tfont',t.tfont+",ui-monospace,monospace"); s.setProperty('--bfont',t.bfont);
  s.setProperty('--radius',t.radius);
  s.setProperty('--on', curAccent || t.fg);
  var tc = document.querySelector('meta[name=theme-color]'); if(tc) tc.content = t.bg;
  document.querySelectorAll('.tcard').forEach(c=>c.classList.toggle('on',c.dataset.t===curTheme));
  document.querySelectorAll('.swatches i').forEach(i=>i.classList.toggle('on', i.dataset.c===(curAccent||'')));
  drawPad();
}
function buildThemes(){
  var wrap = document.getElementById('themes'); wrap.innerHTML='';
  Object.keys(THEMES).forEach(k=>{
    var t=THEMES[k], el=document.createElement('div'); el.className='tcard'; el.dataset.t=k;
    el.style.background=t.bg; el.style.color=t.fg; el.style.borderColor=t.line;
    el.innerHTML='<div class="nm" style="font-family:'+t.tfont+'">'+t.nm+'</div><div class="sw">'+
      t.sw.map(c=>'<i style="background:'+c+'"></i>').join('')+'</div>';
    el.onclick=function(){ curTheme=k; localStorage.setItem('kt_theme',k); applyTheme(); };
    wrap.appendChild(el);
  });
  var sw=document.getElementById('swatches'); sw.innerHTML='';
  ACCENTS.forEach(function(c){
    var i=document.createElement('i'); i.style.background=c; i.dataset.c=(c==='#EDEDED'?'':c);
    i.onclick=function(){ curAccent=(c==='#EDEDED'?'':c); localStorage.setItem('kt_accent',curAccent); applyTheme(); };
    sw.appendChild(i);
  });
}

/* ====== Транспорт: Wi-Fi (WebSocket) по http, Bluetooth (Web BLE) по https ======
   Эту же страницу отдаёт сам донгл по http://krisa37.local — тогда управление идёт по Wi-Fi
   (WebSocket), что работает в Safari на iPhone. На сайте (https) — по Bluetooth. */
var SVC='6b7e0001-3a1f-4c7e-9d2a-6b72697361a0',
    RX ='6b7e0002-3a1f-4c7e-9d2a-6b72697361a0',
    INFO='6b7e0003-3a1f-4c7e-9d2a-6b72697361a0';
var WIFI = location.protocol==='http:';
var INJECTED_TOKEN="%TOKEN%";                 // донгл подставит сюда свой токен; на сайте остаётся как есть
var dev=null, rxCh=null, infoCh=null, ready=false, ws=null, wantWs=false;

function token(){
  var h = /^[0-9a-f]{16}$/.test(INJECTED_TOKEN) ? INJECTED_TOKEN : (localStorage.getItem('kt_token')||'');
  if(h.length!==16){ var a=new Uint8Array(8); crypto.getRandomValues(a);
    h=Array.from(a).map(b=>b.toString(16).padStart(2,'0')).join(''); try{localStorage.setItem('kt_token',h);}catch(e){} }
  var out=new Uint8Array(8); for(var i=0;i<8;i++) out[i]=parseInt(h.substr(i*2,2),16); return out;
}
function setStatus(msg,cls){
  document.getElementById('statusTxt').textContent=msg;
  document.getElementById('status').className='st'+(cls?' '+cls:'');
}
function hasBLE(){ return !!(navigator.bluetooth && navigator.bluetooth.requestDevice); }
function vib(ms){ try{ navigator.vibrate && navigator.vibrate(ms); }catch(e){} }

var writeQ=Promise.resolve();
function send(bytes){
  var buf=bytes instanceof Uint8Array?bytes:new Uint8Array(bytes);
  if(WIFI){ try{ if(ws&&ws.readyState===1) ws.send(buf); }catch(e){} return writeQ; }
  if(!rxCh) return;
  writeQ=writeQ.then(function(){
    if(!rxCh) return;
    var fn=rxCh.writeValueWithoutResponse?rxCh.writeValueWithoutResponse.bind(rxCh):rxCh.writeValue.bind(rxCh);
    return fn(buf).catch(function(){});
  });
  return writeQ;
}
function connected(){ return WIFI ? !!(ws&&ws.readyState===1) : !!rxCh; }

/* ---- Wi-Fi (WebSocket) ---- */
function wsConnect(){
  try{ ws=new WebSocket('ws://'+location.hostname+':81/'); }catch(e){ setStatus('не удалось открыть Wi-Fi','err'); return; }
  ws.binaryType='arraybuffer';
  ws.onopen=function(){ var t=token(); var b=new Uint8Array(9); b[0]=0x10; b.set(t,1); try{ws.send(b);}catch(e){}
    setStatus('подключено по Wi-Fi','ok'); vib(20); document.getElementById('conn').textContent='Отключить'; };
  ws.onclose=function(){ setStatus(wantWs?'нет связи — переподключение…':'отключено', wantWs?'err':'');
    document.getElementById('conn').textContent='Подключить по Wi-Fi'; if(wantWs) setTimeout(wsConnect,1500); };
  ws.onerror=function(){ try{ws.close()}catch(e){} };
}

async function toggleConn(){
  if(WIFI){
    if(ws && ws.readyState<=1){ wantWs=false; try{ws.close()}catch(e){} ws=null;
      setStatus('отключено'); document.getElementById('conn').textContent='Подключить по Wi-Fi'; return; }
    wantWs=true; setStatus('подключение по Wi-Fi…','busy'); wsConnect(); return;
  }
  if(dev){ try{ if(dev.gatt.connected) dev.gatt.disconnect(); }catch(e){} return; }
  if(!hasBLE()){ setStatus('этот браузер не умеет Web Bluetooth — см. подсказку сверху','err'); return; }
  try{
    setStatus('поиск донгла…','busy');
    dev=await navigator.bluetooth.requestDevice({filters:[{services:[SVC]}],optionalServices:[SVC]});
    dev.addEventListener('gattserverdisconnected',onDisc);
    setStatus('подключение…','busy');
    var g=await dev.gatt.connect();
    var s=await g.getPrimaryService(SVC);
    rxCh=await s.getCharacteristic(RX);
    try{ infoCh=await s.getCharacteristic(INFO);
      await infoCh.startNotifications();
      infoCh.addEventListener('characteristicvaluechanged',e=>onInfo(e.target.value));
    }catch(e){ infoCh=null; }
    await send(concat([0x10],token()));           // привязка
    ready=true;
    document.getElementById('conn').textContent='Отключить';
    setStatus('подключено','ok'); vib(20);
    if(infoCh){ try{ onInfo(await infoCh.readValue()); }catch(e){} }
  }catch(e){
    dev=null; rxCh=null;
    setStatus(/cancel|User cancelled|chooser/i.test(e&&e.message||'')?'выбор отменён':'не удалось подключиться','err');
  }
}
function onDisc(){ rxCh=null; infoCh=null; ready=false; dev=null;
  document.getElementById('conn').textContent='Подключить донгл'; setStatus('связь потеряна','err'); setWifiSt('донгл не подключён'); }
function onInfo(dv){
  try{ var s=new TextDecoder().decode(dv);
    if(/auth=ok/.test(s) && /usb=1/.test(s)) setStatus('готово — донгл подключён к ПК','ok');
    else if(/usb=0/.test(s)) setStatus('донгл не воткнут в ПК по USB','err');
    else if(/auth=denied/.test(s)) setStatus('донгл привязан к другому пульту','err');
    // статус Wi-Fi (krisa37.local удобнее IP, если прошивка его сообщает)
    var wm=(s.match(/wifi=(\S+)/)||[])[1], ip=(s.match(/\bip=(\S+)/)||[])[1], host=(s.match(/host=(\S+)/)||[])[1];
    var addr=(host&&host!=='…')?host:(ip&&ip!=='…'?ip:null);
    if(wm===undefined) setWifiSt('нужна прошивка v2 (кнопка «Bluetooth + Wi-Fi» на сайте прошивки)');
    else if(wm==='off') setWifiSt('Wi-Fi выключен');
    else if(wm==='ap') setWifiSt('своя точка · откройте http://'+(addr||'192.168.4.1'),'ok');
    else if(wm==='sta') setWifiSt(addr?('домашняя сеть · откройте http://'+addr):'домашняя сеть · подключение…', addr?'ok':'busy');
  }catch(e){}
}
function concat(a,b){ var o=new Uint8Array(a.length+b.length); o.set(a,0); o.set(b,a.length); return o; }
function i8(v){ v=Math.max(-127,Math.min(127,Math.round(v))); return v<0?v+256:v; }

/* команды */
function clk(mask){ send([0x03,mask,1]); vib(8); }
function key(mods,code){ send([0x04,mods&0xFF,code&0xFF]); vib(6); }
function media(usage){ send([0x09,usage&0xFF,(usage>>8)&0xFF]); vib(6); }
/* Wi-Fi на донгле (команда 0x40): 0 выкл, 1 своя точка (AP), 2 домашняя сеть (STA) */
function wifiSet(mode, ssid, pass){
  if(!rxCh){ setWifiSt('сначала подключите донгл','err'); return; }
  var s = new TextEncoder().encode(ssid||''), p = new TextEncoder().encode(pass||'');
  var b = new Uint8Array(3 + s.length + 1 + p.length);
  b[0]=0x40; b[1]=mode&0xFF; b[2]=s.length&0xFF; b.set(s,3);
  b[3+s.length]=p.length&0xFF; b.set(p,4+s.length);
  send(b);
  if(mode===1) setWifiSt('включаю свою точку «krisa37-hid»…','busy');
  else if(mode===0) setWifiSt('выключаю Wi-Fi…','busy');
}
function toggleStaForm(){ var f=document.getElementById('staForm'); f.hidden=!f.hidden; }
function wifiStaGo(){
  if(!rxCh){ setWifiSt('сначала подключите донгл','err'); return; }
  var ssid=(document.getElementById('staSsid').value||'').trim();
  var pass=document.getElementById('staPass').value||'';
  if(!ssid){ setWifiSt('введите имя сети','err'); return; }
  wifiSet(2, ssid, pass);
  setWifiSt('подключаюсь к «'+ssid+'»…','busy');
}
function setWifiSt(m,c){
  var t=document.getElementById('wifiTxt'); if(t) t.textContent=m;
  var e=document.getElementById('wifiSt'); if(e) e.className='st'+(c?' '+c:'');
}

/* текст — UTF-8 чанки ≤18 байт, не разрывая кодовые точки */
function sendText(){
  var el=document.getElementById('txt'), t=el.value; if(!t) return;
  var bytes=new TextEncoder().encode(t), i=0;
  while(i<bytes.length){
    var end=Math.min(i+18,bytes.length);
    while(end>i+1 && (bytes[end]&0xC0)===0x80) end--;     // не резать посреди символа
    send(concat([0x07],bytes.slice(i,end))); i=end;
  }
  el.value=''; vib(10);
}

/* ====== ТАЧПАД: движение и жесты (чувствительность + ускорение по скорости, как в приложении) ====== */
var cv=document.getElementById('cv'), pad=document.getElementById('pad'), ctx=cv.getContext('2d'), dpr=1;
var mx=0,my=0,mw=0, flushT=0, lastFlush=0;
var SENS=parseFloat(localStorage.getItem('kt_sens')); if(!(SENS>=0.3&&SENS<=3)) SENS=1.0;

function flushSoon(){ var wait=15-(performance.now()-lastFlush);
  if(wait<=0) flushMove(); else if(!flushT) flushT=setTimeout(flushMove,wait); }
function flushMove(){ clearTimeout(flushT); flushT=0; lastFlush=performance.now();
  var x=Math.trunc(mx),y=Math.trunc(my),w=Math.trunc(mw); mx-=x; my-=y; mw-=w;
  while(x||y||w){ var sx=Math.max(-127,Math.min(127,x)),sy=Math.max(-127,Math.min(127,y)),sw=Math.max(-127,Math.min(127,w));
    send([0x01,i8(sx),i8(sy),i8(sw),0]); x-=sx; y-=sy; w-=sw; } }
function moveBy(dx,dy){ mx+=dx; my+=dy; flushSoon(); }
function scrollBy(st){ mw+=st; flushSoon(); }
/* ускорение: медленно — точно, быстро — далеко. speed в px/мс */
function accelK(dx,dy,dt){ var speed=Math.hypot(dx,dy)/Math.max(1,dt); return SENS*(0.8+Math.min(speed*1.6,2.4))*1.6; }

function fitCanvas(){ dpr=Math.min(2,window.devicePixelRatio||1);
  if(!pad.clientWidth) return;
  cv.width=pad.clientWidth*dpr; cv.height=pad.clientHeight*dpr; drawPad(); }
function drawPad(){
  if(!cv.width) return;
  var cs=getComputedStyle(document.documentElement);
  var line=cs.getPropertyValue('--line').trim()||'#5C5C5C';
  ctx.clearRect(0,0,cv.width,cv.height);
  var step=24*dpr, r=1.6*dpr;
  ctx.fillStyle=line; ctx.globalAlpha=.5;
  for(var y=step;y<cv.height;y+=step) for(var x=step;x<cv.width;x+=step){ ctx.beginPath(); ctx.arc(x,y,r,0,7); ctx.fill(); }
  ctx.globalAlpha=1;
}
window.addEventListener('resize',fitCanvas);

var hintEl=document.getElementById('hint');
function hideHint(){ hintEl.style.opacity=0; }
function padState(){ var touching=Object.keys(pts).length>0; pad.classList.toggle('touch', touching && !dragging); pad.classList.toggle('drag', dragging); }

/* ---- касания ---- */
var pts={}, downX=0,downY=0,downT=0, lastX=0,lastY=0,lastT=0, maxP=1, moved=false, dragging=false, scrollAcc=0, lpT=0;
var SLOP=8;
function clearLP(){ if(lpT){ clearTimeout(lpT); lpT=0; } }
function startLP(){ clearLP(); lpT=setTimeout(function(){
  if(!moved && maxP===1 && Object.keys(pts).length===1 && connected()){ dragging=true; send([0x02,1]); vib(18); padState(); }
},500); }

pad.addEventListener('touchstart',function(e){ e.preventDefault();
  for(var i=0;i<e.changedTouches.length;i++){ var t=e.changedTouches[i]; pts[t.identifier]={}; }
  var ids=Object.keys(pts);
  if(ids.length===1){ var t0=e.touches[0]; downX=lastX=t0.clientX; downY=lastY=t0.clientY; downT=lastT=performance.now();
    maxP=1; moved=false; dragging=false; scrollAcc=0; hideHint(); startLP(); }
  else { maxP=Math.max(maxP,ids.length); clearLP(); lastY=avgY(e.touches); scrollAcc=0; }
  padState();
},{passive:false});

pad.addEventListener('touchmove',function(e){ e.preventDefault();
  if(e.touches.length>=2){                                   // прокрутка двумя пальцами
    var y=avgY(e.touches); scrollAcc+=y-lastY; lastY=y;
    if(Math.abs(scrollAcc)>2*SLOP) moved=true;
    var step=14;
    if(Math.abs(scrollAcc)>=step){ var n=Math.trunc(scrollAcc/step); scrollBy(-n); scrollAcc-=n*step; }
    return;
  }
  var t=e.touches[0]; if(!t) return; var now=performance.now();
  var dx=t.clientX-lastX, dy=t.clientY-lastY, dt=now-lastT;
  if(!moved && Math.hypot(t.clientX-downX,t.clientY-downY)>SLOP){ moved=true; if(!dragging) clearLP(); }
  if(moved || dragging){ var k=accelK(dx,dy,dt); moveBy(dx*k,dy*k); }
  lastX=t.clientX; lastY=t.clientY; lastT=now;
},{passive:false});

pad.addEventListener('touchend',function(e){ e.preventDefault();
  for(var i=0;i<e.changedTouches.length;i++) delete pts[e.changedTouches[i].identifier];
  var left=Object.keys(pts).length;
  if(left===0){
    clearLP();
    flushMove();                                               // слить накопленное движение до клика/отпускания
    if(dragging){ send([0x02,0]); dragging=false; }
    else if(!moved && performance.now()-downT<300){ clk(maxP>=2?2:1); }   // тап = клик, двумя = правый
  } else if(left===1 && e.touches[0]){                        // убрали один из двух — без скачка
    lastX=e.touches[0].clientX; lastY=e.touches[0].clientY; lastT=performance.now();
  }
  padState();
},{passive:false});
function avgY(tl){ var s=0; for(var i=0;i<tl.length;i++) s+=tl[i].clientY; return s/tl.length; }

/* ---- мышь (десктоп Chrome/Edge) ---- */
var md=false;
pad.addEventListener('mousedown',function(e){ md=true; downX=lastX=e.clientX; downY=lastY=e.clientY;
  downT=lastT=performance.now(); moved=false; hideHint(); pad.classList.add('touch'); });
window.addEventListener('mousemove',function(e){ if(!md)return; var now=performance.now();
  var dx=e.clientX-lastX, dy=e.clientY-lastY, dt=now-lastT;
  if(!moved && Math.hypot(e.clientX-downX,e.clientY-downY)>2) moved=true;
  if(moved){ var k=accelK(dx,dy,dt); moveBy(dx*k,dy*k); }
  lastX=e.clientX; lastY=e.clientY; lastT=now; });
window.addEventListener('mouseup',function(e){ if(md&&!moved&&performance.now()-downT<300)clk(1); md=false; pad.classList.remove('touch'); });
pad.addEventListener('wheel',function(e){ e.preventDefault(); scrollBy(-e.deltaY*0.05); },{passive:false});

/* ---- кнопки мыши ---- */
var heldBtn=0;
function hold(mask,down,ev){ if(ev) ev.preventDefault();
  if(down && connected()){ heldBtn=mask; send([0x02,mask]); vib(8); } }
function releaseBtns(){ if(heldBtn){ heldBtn=0; send([0x02,0]); } }
window.addEventListener('mouseup',releaseBtns); window.addEventListener('touchend',releaseBtns);

/* ====== старт ====== */
function openIp(){ var v=((document.getElementById('ipin')||{}).value||'').trim(); if(v) location.href='http://'+v+'/'; }
function initWarn(){
  var w=document.getElementById('warn');
  var iOS=/iP(hone|ad|od)/.test(navigator.platform)||(/Mac/.test(navigator.platform)&&navigator.maxTouchPoints>1);
  if(WIFI){
    w.innerHTML='<b>Управление по Wi-Fi.</b> Эту страницу отдаёт сам донгл — работает в Safari на iPhone без приложений. Подключение произойдёт само.';
    document.getElementById('conn').textContent='Подключить по Wi-Fi';
    var wd=document.getElementById('wifiDetails'); if(wd) wd.style.display='none';   // не трогаем Wi-Fi, через который подключены
    return;
  }
  if(hasBLE()){
    w.innerHTML='<b>Нажмите «Подключить донгл»</b> и выберите krisa37 в списке. Работает по Bluetooth — компьютер видит донгл как обычную USB-мышь и клавиатуру.';
  } else if(iOS){
    w.innerHTML='<b>На iPhone управление идёт по Wi-Fi.</b> Прошейте донгл версией <b>v2</b>, включите на нём Wi-Fi, подключите телефон к сети донгла и откройте его страницу — тачпад заработает прямо в Safari.'
      +'<div style="margin-top:10px"><a class="btn" style="display:block;text-align:center;text-decoration:none;padding:12px" href="http://krisa37.local/">Открыть тачпад по Wi-Fi →</a></div>'
      +'<div class="row" style="margin-top:8px"><input id="ipin" placeholder="или IP донгла, напр. 192.168.4.1" inputmode="decimal" autocapitalize=off autocomplete=off spellcheck=false style="flex:2"><button style="flex:1" onclick="openIp()">Открыть</button></div>'
      +'<p class="st" style="margin-top:8px;color:var(--dim)">Нет Wi-Fi на донгле? Можно открыть сайт в браузере <b>Bluefy</b> (App Store) — там работает Bluetooth.</p>';
    document.getElementById('conn').textContent='недоступно в Safari'; document.getElementById('conn').disabled=true;
  } else {
    w.innerHTML='<b>Этот браузер не поддерживает Web Bluetooth.</b> Откройте в Chrome или Edge (Android/ПК), либо на iPhone — по Wi-Fi (http://krisa37.local) или в Bluefy/WebBLE.';
    document.getElementById('conn').textContent='Bluetooth недоступен';
  }
}
(function initSens(){ var se=document.getElementById('sens'); se.value=((SENS-0.3)/2.7).toFixed(2);
  se.addEventListener('input',function(){ SENS=0.3+2.7*parseFloat(se.value); try{localStorage.setItem('kt_sens',String(SENS));}catch(e){} });
})();
buildThemes(); applyTheme(); initWarn(); fitCanvas();
if(WIFI){ wantWs=true; setStatus('подключение по Wi-Fi…','busy'); wsConnect(); }
try{ if(!localStorage.getItem('kt_seen')) tutOpen(0); }catch(e){}

</script>
</body>
</html>
)HTML";
