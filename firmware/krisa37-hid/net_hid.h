/*
 * net_hid.h — Wi-Fi транспорт для krisa37 HID (в дополнение к BLE).
 *
 * Включается флагом сборки -DKRISA_NET. BLE-путь при этом не меняется: Wi-Fi — ещё один
 * источник, который кладёт тот же Packet в ту же очередь (netEnqueue) и проходит ту же
 * привязку по токену (0x10). Поэтому Android, iOS и krisa touch работают как прежде.
 *
 * Два режима, переключаются из приложения командой 0x40 (см. handle в .ino):
 *   0x40 0x00                         — Wi-Fi выключить
 *   0x40 0x01 [ssilen ssid palen pass]— своя точка (AP); без имени — «krisa37-hid»/«krisa3737»
 *   0x40 0x02 ssilen ssid palen pass  — присоединиться к домашней сети (STA)
 * Режим и сеть сохраняются в памяти платы и восстанавливаются при включении.
 *
 * Донгл сам отдаёт страницу тачпада по http://<ip>/ (порт 80) и принимает команды
 * по WebSocket ws://<ip>:81/ (бинарные кадры = те же пакеты, что по BLE). Благодаря
 * этому тачпад работает в Safari на iPhone без сторонних браузеров.
 *
 * Удобство и надёжность:
 *   • mDNS — страница доступна по http://krisa37.local, не нужно знать IP (в AP и STA);
 *   • модем Wi-Fi не засыпает (setSleep(false)) — ниже задержка курсора;
 *   • STA: имя узла «krisa37», авто-переподключение;
 *   • если домашняя сеть не поднялась за ~20 с (неверный пароль и т.п.) — донгл сам
 *     поднимает запасную точку «krisa37-hid», чтобы не остаться без доступа; STA при
 *     этом продолжает попытки и, подключившись, добавляет домашний адрес.
 *
 * Безопасность: страница получает текущий токен привязки платы и авторизуется им,
 * поэтому в режиме AP доступ закрыт паролем сети. В режиме STA (домашний Wi-Fi) любой
 * в этой сети, открыв страницу, получит управление — для недоверенных сетей берите AP.
 */
#pragma once
#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>
#include <ESPmDNS.h>

// Реализованы в .ino — объявления, чтобы заголовок можно было включить до их определения.
void netEnqueue(const uint8_t *data, size_t len);   // положить пакет в общую очередь
String netTokenHex();                                // текущий токен привязки hex (или "" если не привязан)
void publishInfo();                                  // обновить строку статуса (INFO) по BLE

static WebServer   netHttp(80);
static WebSocketsServer netWs(81);
static uint8_t     netMode = 0;          // 0 выкл, 1 AP, 2 STA
static bool        netUp = false;        // серверы запущены
static bool        netStaOk = false;     // STA подключилась
static bool        netRescue = false;    // поднята запасная точка (AP) при неудачной STA
static uint32_t    netStaStart = 0;      // millis начала попытки STA
static bool        netMdnsUp = false;
static String      netIp = "";
static String      netSsid = "krisa37-hid", netPass = "krisa3737";

/* Компактная страница тачпада, которую отдаёт сама плата. %TOKEN% подставляется прошивкой. */
static const char NET_PAGE[] PROGMEM = R"HTML(<!doctype html><html lang=ru><head>
<meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">
<title>krisa touch</title><style>
*{box-sizing:border-box;-webkit-tap-highlight-color:transparent}
html,body{margin:0;height:100%;background:#000;color:#EDEDED;font-family:ui-monospace,Menlo,Consolas,monospace;overscroll-behavior:none;touch-action:manipulation}
body{display:flex;flex-direction:column;max-width:760px;margin:0 auto;padding:max(8px,env(safe-area-inset-top)) 14px calc(8px + env(safe-area-inset-bottom))}
h1{font-weight:400;letter-spacing:1px;margin:6px 0 2px;font-size:26px}
.st{font-size:13px;color:#8A8A8A;margin:2px 0 8px;min-height:17px;display:flex;align-items:center;gap:7px}
.st .dot{width:9px;height:9px;border-radius:50%;background:#8A8A8A;flex:none}
.st.ok{color:#EDEDED}.st.ok .dot{background:#22c55e;box-shadow:0 0 7px #22c55e}
.st.err{color:#ff6b6b}.st.err .dot{background:#ff6b6b}
.st.busy .dot{background:#EDEDED;animation:pulse 1s infinite}
@keyframes pulse{0%,100%{opacity:1}50%{opacity:.25}}
.pad{position:relative;flex:1;min-height:210px;margin:4px 0 8px;background:#0c0c0c;border:1px solid #5C5C5C;touch-action:none;overflow:hidden;transition:border-color .12s}
.pad.touch{border-color:#EDEDED}.pad.drag{border-color:#EDEDED}
.pad.drag::after{content:'';position:absolute;inset:0;background:#EDEDED;opacity:.07;pointer-events:none}
.pad canvas{position:absolute;inset:0;width:100%;height:100%;display:block}
.pad .hint{position:absolute;left:0;right:0;top:50%;transform:translateY(-50%);text-align:center;color:#8A8A8A;font-size:13.5px;pointer-events:none;padding:0 18px;line-height:1.6;transition:opacity .25s}
.pad .badge{position:absolute;left:10px;top:9px;font-size:11px;letter-spacing:1px;text-transform:uppercase;color:#EDEDED;opacity:0;transition:opacity .15s;pointer-events:none}
.pad.drag .badge{opacity:1}
.sens{display:flex;align-items:center;gap:10px;margin:0 0 8px;color:#8A8A8A;font-size:11px;text-transform:uppercase;letter-spacing:1px}
.sens input{flex:1;accent-color:#EDEDED;height:22px;background:transparent}
.row{display:flex;gap:8px;margin:8px 0}.row.wrap{flex-wrap:wrap}
button{font-size:16px;padding:14px 10px;cursor:pointer;background:#0c0c0c;border:1px solid #5C5C5C;color:#EDEDED;flex:1;min-width:0}
button:active{background:#EDEDED;color:#000}
.mb button{display:flex;flex-direction:column;gap:2px;line-height:1.1}.mb small{font-size:10px;opacity:.6;text-transform:none;letter-spacing:.5px}
input{width:100%;font-size:16px;padding:11px;color:#EDEDED;background:#0c0c0c;border:1px solid #5C5C5C}
input::placeholder{color:#8A8A8A}
.keys{display:grid;grid-template-columns:repeat(4,1fr);gap:7px}.keys button{font-size:15px;padding:11px 4px}
details{border:1px solid #5C5C5C;background:#0c0c0c;padding:0 11px;margin:8px 0}
summary{font-size:17px;padding:11px 0;cursor:pointer;list-style:none}summary::-webkit-details-marker{display:none}
summary::before{content:'\25B8 ';color:#8A8A8A}details[open] summary::before{content:'\25BE '}
</style></head><body>
<h1>krisa touch</h1><p class="st busy" id=status><span class=dot></span><span id=stx>подключение…</span></p>
<div class=pad id=pad><canvas id=cv></canvas><span class=badge>выделение</span>
<div class=hint id=hint>ведите пальцем — курсор · коснитесь — клик<br>удержите и ведите — выделение · двумя пальцами — прокрутка<br>касание двумя — правый клик</div></div>
<div class=sens><span>медленно</span><input type=range id=sens min=0 max=1 step=0.01 aria-label="чувствительность"><span>быстро</span></div>
<div class="row mb">
<button id=bL onmousedown="hold(1)" ontouchstart="hold(1,event)">ЛЕВАЯ<small>клик / удерж.</small></button>
<button onclick="clk(4)">СРЕДНЯЯ<small>колесо</small></button><button onclick="clk(2)">ПРАВАЯ<small>контекст</small></button></div>
<details><summary>Ввод текста</summary>
<div class=row><input id=txt placeholder="текст на компьютер" autocapitalize=off autocomplete=off spellcheck=false></div>
<div class=row><button onclick="sendText()">Напечатать</button><button onclick="key(0,0x28)">&#9166; Enter</button></div></details>
<details><summary>Клавиши</summary><div class=keys>
<button onclick="key(0,0x29)">Esc</button><button onclick="key(0,0x2A)">&#9003;</button>
<button onclick="key(0,0x2B)">Tab</button><button onclick="key(0,0x2C)">Space</button>
<button onclick="key(0,0x52)">&#9650;</button><button onclick="key(0,0x51)">&#9660;</button>
<button onclick="key(0,0x50)">&#9664;</button><button onclick="key(0,0x4F)">&#9654;</button>
<button onclick="key(8,0)">Пуск</button><button onclick="key(8,0x08)">Провод.</button>
<button onclick="key(8,0x15)">Выполн.</button><button onclick="key(4,0x2B)">Alt+Tab</button>
<button onclick="key(1,0x06)">Копир.</button><button onclick="key(1,0x19)">Встав.</button>
<button onclick="key(1,0x1B)">Выр.</button><button onclick="key(1,0x1D)">Отмена</button></div></details>
<details><summary>Медиа и громкость</summary>
<div class="row wrap"><button onclick="media(0xB6)">пред</button><button onclick="media(0xCD)">пауза</button><button onclick="media(0xB5)">след</button></div>
<div class="row wrap"><button onclick="media(0xEA)">Тише</button><button onclick="media(0xE2)">Без звука</button><button onclick="media(0xE9)">Громче</button></div></details>
<script>
var TOKEN="%TOKEN%";
function tokenBytes(){var h=TOKEN;if(!/^[0-9a-f]{16}$/.test(h)){h=localStorage.getItem('kt_token');
 if(!h||h.length!==16){var a=new Uint8Array(8);crypto.getRandomValues(a);h=Array.from(a).map(b=>b.toString(16).padStart(2,'0')).join('');localStorage.setItem('kt_token',h);}}
 var o=new Uint8Array(8);for(var i=0;i<8;i++)o[i]=parseInt(h.substr(i*2,2),16);return o;}
var ws=null;
function setSt(m,c){document.getElementById('stx').textContent=m;document.getElementById('status').className='st'+(c?' '+c:'');}
function vib(ms){try{navigator.vibrate&&navigator.vibrate(ms)}catch(e){}}
function wsOk(){return ws&&ws.readyState===1;}
function connect(){
 ws=new WebSocket('ws://'+location.hostname+':81/');ws.binaryType='arraybuffer';
 ws.onopen=function(){var t=tokenBytes();var b=new Uint8Array(9);b[0]=0x10;b.set(t,1);ws.send(b);setSt('подключено','ok');vib(20);};
 ws.onclose=function(){setSt('нет связи с донглом — переподключение…','err');setTimeout(connect,1500);};
 ws.onerror=function(){try{ws.close()}catch(e){}};
}
function send(a){try{if(wsOk())ws.send(a instanceof Uint8Array?a:new Uint8Array(a));}catch(e){}}
function i8(v){v=Math.max(-127,Math.min(127,Math.round(v)));return v<0?v+256:v;}
function clk(m){send([0x03,m,1]);vib(8);}function key(mo,c){send([0x04,mo&255,c&255]);vib(6);}function media(u){send([0x09,u&255,(u>>8)&255]);vib(6);}
var heldBtn=0;function hold(m,ev){if(ev)ev.preventDefault();if(wsOk()){heldBtn=m;send([0x02,m]);vib(8);}}
function rel(){if(heldBtn){heldBtn=0;send([0x02,0]);}}
window.addEventListener('mouseup',rel);window.addEventListener('touchend',rel);
function sendText(){var el=document.getElementById('txt'),t=el.value;if(!t)return;var b=new TextEncoder().encode(t),i=0;
 while(i<b.length){var e=Math.min(i+18,b.length);while(e>i+1&&(b[e]&0xC0)===0x80)e--;var f=new Uint8Array(1+(e-i));f[0]=0x07;f.set(b.slice(i,e),1);send(f);i=e;}el.value='';vib(10);}
/* ===== тачпад: ускорение по скорости + чувствительность, зажатие = перетаскивание, два пальца = прокрутка/правый клик ===== */
var cv=document.getElementById('cv'),pad=document.getElementById('pad'),ctx=cv.getContext('2d'),dpr=1;
var mx=0,my=0,mw=0,ft=0,lf=0;
var SENS=parseFloat(localStorage.getItem('kt_sens'));if(!(SENS>=0.3&&SENS<=3))SENS=1;
function fsch(){var w=15-(performance.now()-lf);if(w<=0)fm();else if(!ft)ft=setTimeout(fm,w);}
function fm(){clearTimeout(ft);ft=0;lf=performance.now();var x=Math.trunc(mx),y=Math.trunc(my),w=Math.trunc(mw);mx-=x;my-=y;mw-=w;
 while(x||y||w){var sx=Math.max(-127,Math.min(127,x)),sy=Math.max(-127,Math.min(127,y)),sw=Math.max(-127,Math.min(127,w));send([0x01,i8(sx),i8(sy),i8(sw),0]);x-=sx;y-=sy;w-=sw;}}
function mv(dx,dy){mx+=dx;my+=dy;fsch();}function scr(s){mw+=s;fsch();}
function accelK(dx,dy,dt){var sp=Math.hypot(dx,dy)/Math.max(1,dt);return SENS*(0.8+Math.min(sp*1.6,2.4))*1.6;}
function fit(){dpr=Math.min(2,window.devicePixelRatio||1);if(!pad.clientWidth)return;cv.width=pad.clientWidth*dpr;cv.height=pad.clientHeight*dpr;draw();}
function draw(){if(!cv.width)return;ctx.clearRect(0,0,cv.width,cv.height);var st=24*dpr,r=1.6*dpr;ctx.fillStyle='#5C5C5C';ctx.globalAlpha=.5;
 for(var y=st;y<cv.height;y+=st)for(var x=st;x<cv.width;x+=st){ctx.beginPath();ctx.arc(x,y,r,0,7);ctx.fill();}ctx.globalAlpha=1;}
window.addEventListener('resize',fit);
var hint=document.getElementById('hint');function hh(){hint.style.opacity=0;}
function pstate(){var tc=Object.keys(pts).length>0;pad.classList.toggle('touch',tc&&!drag);pad.classList.toggle('drag',drag);}
var pts={},dX=0,dY=0,dT=0,lX=0,lY=0,lT=0,maxP=1,moved=false,drag=false,sAcc=0,lp=0;
var SLOP=8;
function clp(){if(lp){clearTimeout(lp);lp=0;}}
function slp(){clp();lp=setTimeout(function(){if(!moved&&maxP===1&&Object.keys(pts).length===1&&wsOk()){drag=true;send([0x02,1]);vib(18);pstate();}},500);}
pad.addEventListener('touchstart',function(e){e.preventDefault();
 for(var i=0;i<e.changedTouches.length;i++){pts[e.changedTouches[i].identifier]={};}
 var ids=Object.keys(pts);
 if(ids.length===1){var t=e.touches[0];dX=lX=t.clientX;dY=lY=t.clientY;dT=lT=performance.now();maxP=1;moved=false;drag=false;sAcc=0;hh();slp();}
 else{maxP=Math.max(maxP,ids.length);clp();lY=ay(e.touches);sAcc=0;}
 pstate();},{passive:false});
pad.addEventListener('touchmove',function(e){e.preventDefault();
 if(e.touches.length>=2){var y=ay(e.touches);sAcc+=y-lY;lY=y;if(Math.abs(sAcc)>2*SLOP)moved=true;var st=14;
  if(Math.abs(sAcc)>=st){var n=Math.trunc(sAcc/st);scr(-n);sAcc-=n*st;}return;}
 var t=e.touches[0];if(!t)return;var now=performance.now();var dx=t.clientX-lX,dy=t.clientY-lY,dt=now-lT;
 if(!moved&&Math.hypot(t.clientX-dX,t.clientY-dY)>SLOP){moved=true;if(!drag)clp();}
 if(moved||drag){var k=accelK(dx,dy,dt);mv(dx*k,dy*k);}
 lX=t.clientX;lY=t.clientY;lT=now;},{passive:false});
pad.addEventListener('touchend',function(e){e.preventDefault();
 for(var i=0;i<e.changedTouches.length;i++)delete pts[e.changedTouches[i].identifier];
 var left=Object.keys(pts).length;
 if(left===0){clp();fm();if(drag){send([0x02,0]);drag=false;}else if(!moved&&performance.now()-dT<300){clk(maxP>=2?2:1);}}
 else if(left===1&&e.touches[0]){lX=e.touches[0].clientX;lY=e.touches[0].clientY;lT=performance.now();}
 pstate();},{passive:false});
function ay(tl){var s=0;for(var i=0;i<tl.length;i++)s+=tl[i].clientY;return s/tl.length;}
var md=false;
pad.addEventListener('mousedown',function(e){md=true;dX=lX=e.clientX;dY=lY=e.clientY;dT=lT=performance.now();moved=false;hh();pad.classList.add('touch');});
window.addEventListener('mousemove',function(e){if(!md)return;var now=performance.now();var dx=e.clientX-lX,dy=e.clientY-lY,dt=now-lT;
 if(!moved&&Math.hypot(e.clientX-dX,e.clientY-dY)>2)moved=true;if(moved){var k=accelK(dx,dy,dt);mv(dx*k,dy*k);}lX=e.clientX;lY=e.clientY;lT=now;});
window.addEventListener('mouseup',function(e){if(md&&!moved&&performance.now()-dT<300)clk(1);md=false;pad.classList.remove('touch');});
pad.addEventListener('wheel',function(e){e.preventDefault();scr(-e.deltaY*0.05);},{passive:false});
(function(){var se=document.getElementById('sens');se.value=((SENS-0.3)/2.7).toFixed(2);
 se.addEventListener('input',function(){SENS=0.3+2.7*parseFloat(se.value);try{localStorage.setItem('kt_sens',String(SENS))}catch(e){}});})();
fit();connect();
</script></body></html>)HTML";

static void netHandleRoot() {
  String html = FPSTR(NET_PAGE);
  html.replace("%TOKEN%", netTokenHex());
  netHttp.send(200, "text/html; charset=utf-8", html);
}

static void netWsEvent(uint8_t num, WStype_t type, uint8_t *payload, size_t length) {
  if (type == WStype_BIN && length > 0) netEnqueue(payload, length);
}

static void netStartServers() {
  if (netUp) return;
  netHttp.on("/", netHandleRoot);
  netHttp.onNotFound(netHandleRoot);         // любой адрес → страница тачпада
  netHttp.begin();
  netWs.begin();
  netWs.onEvent(netWsEvent);
  netUp = true;
}

static void netStopServers() {
  if (!netUp) return;
  netWs.disconnect();
  netHttp.close();
  netUp = false;
}

/* mDNS: страница доступна по http://krisa37.local — не нужно знать IP. */
static void netMdnsStart() {
  if (netMdnsUp) MDNS.end();
  netMdnsUp = MDNS.begin("krisa37");
  if (netMdnsUp) { MDNS.addService("http", "tcp", 80); MDNS.addService("ws", "tcp", 81); }
}

/* Применить режим Wi-Fi (0 выкл, 1 AP, 2 STA). Пустые ssid/pass в AP → значения по умолчанию. */
void netApply(uint8_t mode, const String &ssid, const String &pass) {
  netMode = mode; netStaOk = false; netIp = ""; netRescue = false; netStaStart = 0;
  if (ssid.length()) netSsid = ssid;
  if (mode == 2) netPass = pass; else if (pass.length()) netPass = pass;   // для STA пароль как есть
  netStopServers();
  if (netMdnsUp) { MDNS.end(); netMdnsUp = false; }
  WiFi.persistent(false);                    // креды храним сами — не изнашиваем flash
  if (mode == 0) { WiFi.disconnect(true, true); WiFi.mode(WIFI_OFF); return; }
  if (mode == 1) {
    WiFi.mode(WIFI_AP);
    WiFi.softAP(netSsid.c_str(), netPass.length() >= 8 ? netPass.c_str() : "krisa3737");
    WiFi.setSleep(false);                     // без сна модема — ниже задержка курсора
    netIp = WiFi.softAPIP().toString();
    netMdnsStart();
    netStartServers();
  } else if (mode == 2) {
    WiFi.mode(WIFI_STA);
    WiFi.setHostname("krisa37");
    WiFi.setAutoReconnect(true);
    WiFi.begin(netSsid.c_str(), netPass.c_str());   // IP появится после подключения (в netLoop)
    WiFi.setSleep(false);
    netStaStart = millis();
  }
}

/* Восстановить сохранённый режим при включении. prefs уже открыт в setup(). */
void netBoot(Preferences &prefs) {
  uint8_t m = prefs.getUChar("wifimode", 0);
  if (m == 0) return;
  String s = prefs.getString("wifissid", "");
  String p = prefs.getString("wifipass", "");
  netApply(m, s, p);
}

void netSave(Preferences &prefs, uint8_t mode, const String &ssid, const String &pass) {
  prefs.putUChar("wifimode", mode);
  prefs.putString("wifissid", ssid);
  prefs.putString("wifipass", pass);
}

void netLoop() {
  if (netMode == 0) return;
  if (netMode == 2) {                 // домашняя сеть: следим за подключением
    bool ok = WiFi.status() == WL_CONNECTED;
    if (ok && !netStaOk) {            // подключились
      netStaOk = true; netIp = WiFi.localIP().toString(); netMdnsStart(); netStartServers(); publishInfo();
    } else if (!ok && netStaOk) {     // отвалились — ждём авто-переподключения
      netStaOk = false; netIp = netRescue ? WiFi.softAPIP().toString() : ""; netStaStart = millis();
      if (!netRescue) netStopServers();
      publishInfo();
    } else if (!ok && !netStaOk && !netRescue && millis() - netStaStart > 20000) {
      // STA долго не поднимается (неверный пароль и т.п.) — поднимаем запасную точку,
      // чтобы не остаться без доступа; STA продолжает попытки в фоне (WIFI_AP_STA).
      WiFi.mode(WIFI_AP_STA);
      WiFi.softAP("krisa37-hid", "krisa3737");
      WiFi.setSleep(false);
      netIp = WiFi.softAPIP().toString();
      netMdnsStart(); netStartServers();
      netRescue = true; publishInfo();
    }
  }
  if (netUp) { netWs.loop(); netHttp.handleClient(); }
}

/* Кусок для INFO: как сейчас доступен Wi-Fi. */
String netInfoStr() {
  if (netMode == 0) return " wifi=off";
  if (netMode == 1) return String(" wifi=ap ip=") + netIp + " host=krisa37.local ssid=" + netSsid;
  // STA (возможно с запасной точкой)
  String s = netStaOk ? (String(" wifi=sta ip=") + netIp + " host=krisa37.local")
                      : String(" wifi=sta ip=…");
  if (netRescue) s += String(" ap=") + WiFi.softAPIP().toString();
  return s;
}
