/* Тест наложения экрана (сообщение, таймер, будильник) на /show/, /sp/, /pad/.
 * Серверы подменяются (MQTT через BroadcastChannel, ntfy отключён), сеть не нужна.
 * Запуск из корня репозитория:  python3 -m http.server 8765 &  node scripts/test-showextra.js */
const {chromium}=require('playwright');
const FAKE=`window.mqtt={connect:function(){var h={},bc=new BroadcastChannel('fm'),sub=null,c={connected:false,
 on:function(e,f){(h[e]=h[e]||[]).push(f);if(e==='connect')setTimeout(function(){c.connected=true;f();},30);},
 subscribe:function(t){sub=t;},publish:function(t,m){bc.postMessage({t:t,m:m});}};
 bc.onmessage=function(e){if(sub===e.data.t)(h.message||[]).forEach(function(f){f(e.data.t,{toString:function(){return e.data.m}})});};return c;}};`;
let fail=0;const ok=(c,m)=>{console.log((c?'PASS ':'FAIL ')+m);if(!c)fail++;};
(async()=>{const b=await chromium.launch();const ctx=await b.newContext();await ctx.addInitScript(FAKE);
 await ctx.route(/cdnjs.*mqtt/,r=>r.fulfill({status:200,contentType:'text/javascript',body:'/*stub*/'}));
 await ctx.route(/ntfy\.sh/,r=>r.abort());
 for(const site of ['show','sp']){
   const scr=await ctx.newPage(),rem=await ctx.newPage();const errs=[];[scr,rem].forEach(p=>p.on('pageerror',x=>errs.push(site+':'+x.message)));
   await scr.goto('http://localhost:8765/irbis/'+site+'/');await scr.evaluate(()=>goScreen());await scr.waitForTimeout(200);
   const code=(await scr.textContent(site==='sp'?'#code':'#code')).trim();
   await rem.goto('http://localhost:8765/irbis/'+site+'/#'+(site==='sp'?'r=':'remote=')+code);await rem.waitForTimeout(900);
   // сообщение
   await rem.evaluate(()=>send({t:'msg',x:'Привет экран'}));await scr.waitForTimeout(300);
   ok(await scr.evaluate(()=>{const m=document.querySelector('.se-msg');return m&&m.style.display!=='none'&&m.textContent==='Привет экран'}),site+': сообщение показано');
   // таймер 2 сек → огонь
   await rem.evaluate(()=>send({t:'timer',sec:2,label:'Тест'}));await scr.waitForTimeout(300);
   ok(await scr.evaluate(()=>{const n=document.querySelector('.se-num');return n&&/0:0[12]/.test(n.textContent)}),site+': таймер идёт');
   await scr.waitForTimeout(2300);
   ok(await scr.evaluate(()=>{const r=document.querySelector('.se-ring');return r&&/Время|Тест|⏰/.test(r.textContent)}),site+': таймер сработал (сигнал)');
   // стоп
   await rem.evaluate(()=>send({t:'timerstop'}));await scr.waitForTimeout(300);
   ok(await scr.evaluate(()=>{const o=document.querySelector('.se-ov');return o&&!o.classList.contains('on')}),site+': наложение убрано');
   // будильник на текущую минуту → должен сработать почти сразу
   const hhmm=await scr.evaluate(()=>{const n=new Date();return ('0'+n.getHours()).slice(-2)+':'+('0'+n.getMinutes()).slice(-2)});
   await rem.evaluate(t=>send({t:'alarm',hhmm:t,label:'Звонок'}),hhmm);await scr.waitForTimeout(1500);
   ok(await scr.evaluate(()=>{const r=document.querySelector('.se-ring');return r&&document.querySelector('.se-ov').classList.contains('on')}),site+': будильник сработал');
   // новое: заливка цветом
   await rem.evaluate(()=>send({t:'color',c:'#2ecc71'}));await scr.waitForTimeout(250);
   ok(await scr.evaluate(()=>{const o=document.querySelector('.se-ov');return o.classList.contains('on')&&/46,\s*204,\s*113|2ecc71/i.test(o.style.background)}),site+': заливка цветом');
   await rem.evaluate(()=>send({t:'colorstop'}));await scr.waitForTimeout(150);
   ok(await scr.evaluate(()=>!document.querySelector('.se-ov').classList.contains('on')),site+': заливка убрана');
   // часы
   await rem.evaluate(()=>send({t:'clock'}));await scr.waitForTimeout(300);
   ok(await scr.evaluate(()=>{const n=document.querySelector('.se-num');return n&&/^\d{2}:\d{2}$/.test(n.textContent)&&document.querySelector('.se-ov').classList.contains('on')}),site+': часы на экране');
   await rem.evaluate(()=>send({t:'clockstop'}));await scr.waitForTimeout(150);
   // эмодзи-реакция
   await rem.evaluate(()=>send({t:'emoji',x:'👏'}));await scr.waitForTimeout(250);
   ok(await scr.evaluate(()=>{const b=document.querySelector('.se-big');return b&&b.style.display!=='none'&&/👏/.test(b.textContent)}),site+': реакция-эмодзи');
   // вспышка (короткая, сама гаснет)
   await rem.evaluate(()=>send({t:'flash',c:'#ffffff'}));await scr.waitForTimeout(400);
   ok(await scr.evaluate(()=>!document.querySelector('.se-ov').classList.contains('on')),site+': вспышка погасла');
   ok(!errs.length,site+': без ошибок JS'+(errs.length?' '+errs[0]:''));
   await scr.close();await rem.close();
 }
 // pad локально
 const p=await ctx.newPage();const pe=[];p.on('pageerror',x=>pe.push(x.message));
 await p.goto('http://localhost:8765/irbis/pad/');await p.waitForTimeout(400);
 await p.evaluate(()=>{document.getElementById('pMsgIn').value='Локально';pMsg();});await p.waitForTimeout(200);
 ok(await p.evaluate(()=>document.querySelector('.se-msg').textContent==='Локально'),'pad: сообщение локально');
 await p.evaluate(()=>pTimer(2));await p.waitForTimeout(2400);
 ok(await p.evaluate(()=>!!document.querySelector('.se-ring')),'pad: таймер сработал');
 await p.evaluate(()=>pStop());await p.waitForTimeout(100);
 ok(await p.evaluate(()=>!document.querySelector('.se-ov').classList.contains('on')),'pad: убрано');
 ok(!pe.length,'pad: без ошибок JS'+(pe.length?' '+pe[0]:''));
 console.log(fail?('ИТОГ: ошибок '+fail):'ИТОГ: всё прошло');await b.close();process.exit(fail?1:0);
})();
