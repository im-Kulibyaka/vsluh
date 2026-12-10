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
 * Безопасность: страница получает текущий токен привязки платы и авторизуется им,
 * поэтому в режиме AP доступ закрыт паролем сети. В режиме STA (домашний Wi-Fi) любой
 * в этой сети, открыв страницу, получит управление — для недоверенных сетей берите AP.
 */
#pragma once
#include <WiFi.h>
#include <WebServer.h>
#include <WebSocketsServer.h>

// Реализованы в .ino — объявления, чтобы заголовок можно было включить до их определения.
void netEnqueue(const uint8_t *data, size_t len);   // положить пакет в общую очередь
String netTokenHex();                                // текущий токен привязки hex (или "" если не привязан)
void publishInfo();                                  // обновить строку статуса (INFO) по BLE

static WebServer   netHttp(80);
static WebSocketsServer netWs(81);
static uint8_t     netMode = 0;          // 0 выкл, 1 AP, 2 STA
static bool        netUp = false;        // серверы запущены
static bool        netStaOk = false;     // STA подключилась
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
.st{font-size:13px;color:#8A8A8A;margin:2px 0 8px;min-height:17px}.st.ok{color:#EDEDED}.st.err{color:#ff6b6b}
.pad{position:relative;flex:1;min-height:200px;margin:4px 0 8px;background:#0c0c0c;border:1px solid #5C5C5C;touch-action:none;overflow:hidden}
.pad canvas{position:absolute;inset:0;width:100%;height:100%;display:block}
.pad .hint{position:absolute;left:0;right:0;top:50%;transform:translateY(-50%);text-align:center;color:#8A8A8A;font-size:14px;pointer-events:none;padding:0 20px;line-height:1.5}
.row{display:flex;gap:8px;margin:8px 0}.row.wrap{flex-wrap:wrap}
button{font-size:17px;padding:14px 10px;cursor:pointer;background:#0c0c0c;border:1px solid #5C5C5C;color:#EDEDED;flex:1;min-width:0}
button:active{background:#EDEDED;color:#000}
input{width:100%;font-size:16px;padding:11px;color:#EDEDED;background:#0c0c0c;border:1px solid #5C5C5C}
input::placeholder{color:#8A8A8A}
.keys{display:grid;grid-template-columns:repeat(4,1fr);gap:7px}.keys button{font-size:15px;padding:11px 4px}
details{border:1px solid #5C5C5C;background:#0c0c0c;padding:0 11px;margin:8px 0}
summary{font-size:17px;padding:11px 0;cursor:pointer;list-style:none}summary::-webkit-details-marker{display:none}
summary::before{content:'\25B8 ';color:#8A8A8A}details[open] summary::before{content:'\25BE '}
</style></head><body>
<h1>&#128000; krisa touch</h1><p class=st id=status>подключение…</p>
<div class=pad id=pad><canvas id=cv></canvas><div class=hint>ведите пальцем — курсор<br>коснитесь — клик · двумя пальцами — прокрутка</div></div>
<div class=row>
<button id=bL onmousedown="hold(1)" ontouchstart="hold(1,event)">ЛЕВАЯ</button>
<button onclick="clk(4)">СРЕДНЯЯ</button><button onclick="clk(2)">ПРАВАЯ</button></div>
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
<div class="row wrap"><button onclick="media(0xCD)">&#9199;</button><button onclick="media(0xB6)">&#9198;</button><button onclick="media(0xB5)">&#9197;</button></div>
<div class="row wrap"><button onclick="media(0xEA)">Тише</button><button onclick="media(0xE2)">Без звука</button><button onclick="media(0xE9)">Громче</button></div></details>
<script>
var TOKEN="%TOKEN%";
function tokenBytes(){var h=TOKEN;if(!/^[0-9a-f]{16}$/.test(h)){h=localStorage.getItem('kt_token');
 if(!h||h.length!==16){var a=new Uint8Array(8);crypto.getRandomValues(a);h=Array.from(a).map(b=>b.toString(16).padStart(2,'0')).join('');localStorage.setItem('kt_token',h);}}
 var o=new Uint8Array(8);for(var i=0;i<8;i++)o[i]=parseInt(h.substr(i*2,2),16);return o;}
var ws=null;
function setSt(m,c){var e=document.getElementById('status');e.textContent=m;e.className='st'+(c?' '+c:'');}
function connect(){
 ws=new WebSocket('ws://'+location.hostname+':81/');ws.binaryType='arraybuffer';
 ws.onopen=function(){var t=tokenBytes();var b=new Uint8Array(9);b[0]=0x10;b.set(t,1);ws.send(b);setSt('подключено','ok');};
 ws.onclose=function(){setSt('нет связи с донглом — переподключение…','err');setTimeout(connect,1500);};
 ws.onerror=function(){try{ws.close()}catch(e){}};
}
function send(a){try{if(ws&&ws.readyState===1)ws.send(new Uint8Array(a));}catch(e){}}
function i8(v){v=Math.max(-127,Math.min(127,Math.round(v)));return v<0?v+256:v;}
function clk(m){send([0x03,m,1]);}function key(mo,c){send([0x04,mo&255,c&255]);}function media(u){send([0x09,u&255,(u>>8)&255]);}
var heldBtn=0;function hold(m,ev){if(ev)ev.preventDefault();heldBtn=m;send([0x02,m]);}
function rel(){if(heldBtn){heldBtn=0;send([0x02,0]);}}
window.addEventListener('mouseup',rel);window.addEventListener('touchend',rel);
function sendText(){var el=document.getElementById('txt'),t=el.value;if(!t)return;var b=new TextEncoder().encode(t),i=0;
 while(i<b.length){var e=Math.min(i+18,b.length);while(e>i+1&&(b[e]&0xC0)===0x80)e--;var f=new Uint8Array(1+(e-i));f[0]=0x07;f.set(b.slice(i,e),1);send(f);i=e;}el.value='';}
/* тачпад */
var cv=document.getElementById('cv'),pad=document.getElementById('pad'),ctx=cv.getContext('2d'),dpr=1;
var mx=0,my=0,mw=0,ft=0,lf=0;
function fs(){var w=15-(performance.now()-lf);if(w<=0)fm();else if(!ft)ft=setTimeout(fm,w);}
function fm(){clearTimeout(ft);ft=0;lf=performance.now();var x=Math.trunc(mx),y=Math.trunc(my),w=Math.trunc(mw);mx-=x;my-=y;mw-=w;
 while(x||y||w){var sx=Math.max(-127,Math.min(127,x)),sy=Math.max(-127,Math.min(127,y)),sw=Math.max(-127,Math.min(127,w));send([0x01,i8(sx),i8(sy),i8(sw),0]);x-=sx;y-=sy;w-=sw;}}
function mv(dx,dy){mx+=dx;my+=dy;fs();}function scr(s){mw+=s;fs();}
function fit(){dpr=Math.min(2,window.devicePixelRatio||1);cv.width=pad.clientWidth*dpr;cv.height=pad.clientHeight*dpr;draw();}
function draw(){if(!cv.width)return;ctx.clearRect(0,0,cv.width,cv.height);var st=24*dpr,r=1.6*dpr;ctx.fillStyle='#5C5C5C';ctx.globalAlpha=.5;
 for(var y=st;y<cv.height;y+=st)for(var x=st;x<cv.width;x+=st){ctx.beginPath();ctx.arc(x,y,r,0,7);ctx.fill();}ctx.globalAlpha=1;}
window.addEventListener('resize',fit);
var pts={},moved=false,sT=0,two=null;
pad.addEventListener('touchstart',function(e){e.preventDefault();for(var i=0;i<e.changedTouches.length;i++){var t=e.changedTouches[i];pts[t.identifier]={x:t.clientX,y:t.clientY};}
 var ids=Object.keys(pts);if(ids.length===1){moved=false;sT=performance.now();}if(ids.length===2)two=ay(e.touches);},{passive:false});
pad.addEventListener('touchmove',function(e){e.preventDefault();if(e.touches.length>=2){var y=ay(e.touches);if(two!=null)scr((two-y)*0.2);two=y;moved=true;return;}
 var t=e.changedTouches[0],p=pts[t.identifier];if(!p)return;var dx=t.clientX-p.x,dy=t.clientY-p.y;p.x=t.clientX;p.y=t.clientY;if(Math.abs(dx)+Math.abs(dy)>3)moved=true;mv(dx*1.6,dy*1.6);},{passive:false});
pad.addEventListener('touchend',function(e){e.preventDefault();for(var i=0;i<e.changedTouches.length;i++)delete pts[e.changedTouches[i].identifier];
 if(Object.keys(pts).length===0){if(!moved&&performance.now()-sT<250)clk(1);two=null;}},{passive:false});
function ay(tl){var s=0;for(var i=0;i<tl.length;i++)s+=tl[i].clientY;return s/tl.length;}
var md=false,mp=null;
pad.addEventListener('mousedown',function(e){md=true;mp={x:e.clientX,y:e.clientY};moved=false;sT=performance.now();});
window.addEventListener('mousemove',function(e){if(!md||!mp)return;var dx=e.clientX-mp.x,dy=e.clientY-mp.y;mp.x=e.clientX;mp.y=e.clientY;if(Math.abs(dx)+Math.abs(dy)>2)moved=true;mv(dx*1.6,dy*1.6);});
window.addEventListener('mouseup',function(e){if(md&&!moved&&performance.now()-sT<250)clk(1);md=false;mp=null;});
pad.addEventListener('wheel',function(e){e.preventDefault();scr(-e.deltaY*0.05);},{passive:false});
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

/* Применить режим Wi-Fi (0 выкл, 1 AP, 2 STA). Пустые ssid/pass в AP → значения по умолчанию. */
void netApply(uint8_t mode, const String &ssid, const String &pass) {
  netMode = mode; netStaOk = false; netIp = "";
  if (ssid.length()) netSsid = ssid;
  if (mode == 2) netPass = pass; else if (pass.length()) netPass = pass;   // для STA пароль как есть
  netStopServers();
  if (mode == 0) { WiFi.disconnect(true, true); WiFi.mode(WIFI_OFF); return; }
  if (mode == 1) {
    WiFi.mode(WIFI_AP);
    WiFi.softAP(netSsid.c_str(), netPass.length() >= 8 ? netPass.c_str() : "krisa3737");
    netIp = WiFi.softAPIP().toString();
    netStartServers();
  } else if (mode == 2) {
    WiFi.mode(WIFI_STA);
    WiFi.begin(netSsid.c_str(), netPass.c_str());   // IP появится после подключения (в netLoop)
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
  if (netMode == 2) {                 // ждём подключения к домашней сети
    bool ok = WiFi.status() == WL_CONNECTED;
    if (ok && !netStaOk) { netStaOk = true; netIp = WiFi.localIP().toString(); netStartServers(); publishInfo(); }
    if (!ok && netStaOk) { netStaOk = false; netIp = ""; netStopServers(); publishInfo(); }
  }
  if (netUp) { netWs.loop(); netHttp.handleClient(); }
}

/* Кусок для INFO: как сейчас доступен Wi-Fi. */
String netInfoStr() {
  if (netMode == 0) return " wifi=off";
  if (netMode == 1) return String(" wifi=ap ip=") + netIp + " ssid=" + netSsid;
  return netStaOk ? (String(" wifi=sta ip=") + netIp) : String(" wifi=sta ip=…");
}
