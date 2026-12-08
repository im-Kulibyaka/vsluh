// Сквозная проверка пульта: локальный брокер, презентация, игрок и ведущий в одном браузере.
// node tools/test_pult.js games/<id>/build/game.html games/<id>/build/pult.html
// BROKER=wss://public.cloud.shiftr.io node tools/test_pult.js …  — тот же тест через настоящий публичный брокер
const {chromium}=require('playwright');const path=require('path');const crypto=require('crypto');
const nacl=require(path.join(__dirname,'node_modules','tweetnacl'));
const game=path.resolve(process.argv[2]),pultF=path.resolve(process.argv[3]);const W=ms=>new Promise(r=>setTimeout(r,ms));
let fails=0;const ok=(c,msg)=>{console.log((c?'  ✓ ':'  ✗ ')+msg);if(!c)fails++};
const aedes=require(path.join(__dirname,'node_modules','aedes'))();const ws=require(path.join(__dirname,'node_modules','websocket-stream'));const http=require('http');
(async()=>{const srv=http.createServer();ws.createServer({server:srv},aedes.handle);await new Promise(r=>srv.listen(0,r));const BR=process.env.BROKER||('ws://localhost:'+srv.address().port);
 const b=await chromium.launch();const errs=[];const mk=async vw=>{const c=await b.newContext({viewport:vw});const p=await c.newPage();p.on('pageerror',e=>errs.push(e.message));return p};
 const scr=p=>p.evaluate(()=>[...document.querySelectorAll('.scr')].find(s=>!s.hidden).id);
 const pres=await mk({width:1600,height:900});await pres.goto('file://'+game+'?broker='+encodeURIComponent(BR));
 await pres.waitForFunction(()=>RM.on,null,{timeout:20000});
 // тестовый ключ ведущего вместо настоящего пароля
 const salt=await pres.evaluate(()=>KD.salt);const seed=crypto.pbkdf2Sync('svoyaigra-test',salt,120000,32,'sha256');const pub=Buffer.from(nacl.sign.keyPair.fromSeed(new Uint8Array(seed)).publicKey).toString('base64');
 await pres.evaluate(k=>KD.adminPub=k,pub);const room=await pres.evaluate(()=>RM.room);
 const purl='file://'+pultF+'?r='+room+'&b=0&broker='+encodeURIComponent(BR);
 const pl=await mk({width:390,height:844});await pl.goto(purl);await W(2500);ok(await scr(pl)==='sWait','игрок ждёт ведущего');
 const ad=await mk({width:390,height:844});await ad.goto(purl);await ad.evaluate(k=>KD.adminPub=k,pub);await W(1000);
 await ad.click('#admBtn');await ad.fill('#pwIn','wrong');await ad.click('#pwGo');await W(1500);ok(/Неверный/.test(await ad.textContent('#pwErr')),'неверный пароль отклонён');
 await ad.fill('#pwIn','svoyaigra-test');await ad.click('#pwGo');await ad.waitForFunction(()=>P.ast,null,{timeout:20000});ok(true,'ведущий вошёл');
 await W(1500);ok(await scr(pl)==='sJoin','игроку открылся вход');
 await pl.fill('#jName','Тест');await pl.selectOption('#jTeam','__own');await pl.fill('#jOwn','Новая');await pl.click('#jGo');await W(1500);ok(await scr(pl)==='sPend','заявка ждёт одобрения');
 await ad.click('#tabs button[data-t="pl"]');await W(300);await ad.click('#aBody button[data-c="approve"]');await W(1500);ok(await scr(pl)==='sPlay','игрок одобрен');
 ok(await pres.evaluate(()=>S.teams.some(t=>t.name==='Новая')),'новая команда игрока появилась на табло');
 await pl.click('#rxGrid button:nth-child(1)');await pres.waitForFunction(()=>document.querySelectorAll('#rxLayer .rx').length>0,null,{timeout:5000}).catch(()=>{});ok(await pres.evaluate(()=>document.querySelectorAll('#rxLayer .rx').length)>0,'реакция на экране');
 await pl.fill('#mText','Привет!');await pl.click('#mSend');await W(1200);ok(await pres.evaluate(()=>document.querySelectorAll('#msgStack .msgcard').length)===0,'сообщение ждёт модерации');
 await ad.click('#tabs button[data-t="msg"]');await W(300);await ad.click('#aBody button[data-c="msgOk"]');await W(1200);ok(await pres.evaluate(()=>document.querySelectorAll('#msgStack .msgcard').length)===1,'сообщение показано после одобрения');
 await ad.click('#tabs button[data-t="pl"]');await W(300);await ad.click('#aBody button[data-c="mute"]');await W(1200);ok(await pl.isVisible('#pMuted'),'мут у игрока');
 await pres.evaluate(()=>{window._rx=0;const f=rmReact;rmReact=(...a)=>{window._rx++;return f(...a)}});await pl.evaluate(()=>send({t:"react",e:"🔥"}));await W(2000);ok(await pres.evaluate(()=>window._rx)===0,'в муте реакции не проходят');
 await pl.evaluate(()=>send({t:"adminHello",epk:kdB64(nacl.randomBytes(32)),ts:Date.now(),sig:kdB64(nacl.randomBytes(64))}));await W(700);ok(await pres.evaluate(()=>Object.keys(RM.adm).length)===1,'поддельный вход ведущего отклонён');
 await ad.click('#tabs button[data-t="ctl"]');await W(300);await ad.click('#aBody button[data-c="start"]');await W(6000);ok(await pres.evaluate(()=>current)==='board','запуск игры с пульта');
 await ad.click('#aBody .grid button:not([disabled])');await W(2500);ok(await pres.evaluate(()=>$("qlayer").classList.contains("open")),'вопрос открыт с пульта');
 ok(await ad.evaluate(()=>!!document.querySelector('.qcard .ans')),'ведущий видит ответ');
 await ad.click('#aBody .tm button.plus');await W(1000);ok(await pres.evaluate(()=>S.teams[0].score)>0,'баллы с пульта');
 await ad.click('#aBody button[data-c="reveal"]');await W(1000);ok(await pres.evaluate(()=>$("ansCard").classList.contains("show")),'ответ показан с пульта');
 await ad.click('#aBody button[data-c="close"]');await W(1500);
 // ник ведущего и чат
 await ad.click('#tabs button[data-t="msg"]');await W(300);ad.once('dialog',d=>d.accept('Ольга Петровна'));await ad.click('#aBody button[data-c="_nick"]');await W(1200);
 ok(await pres.evaluate(()=>Object.values(RM.admNames).includes('Ольга Петровна')),'ведущий сменил ник');ok(/Ольга Петровна/.test(await ad.textContent('.nick b')),'новый ник виден в пульте');
 await ad.fill('#cText','Всем удачи!');await ad.click('#aBody button[data-c="_chat"]');await W(1200);
 const am=await pres.evaluate(()=>{const c=document.querySelector('#msgStack .msgcard.adm');return c?c.textContent:''});ok(/Ольга Петровна/.test(am)&&/Всем удачи/.test(am),'сообщение ведущего на экране с ником');
 ok(await pl.evaluate(()=>!!document.querySelector('#chatFeed li.adm')&&/Всем удачи/.test(document.querySelector('#chatFeed').textContent)),'игрок видит чат с сообщением ведущего');
 // загрузка фото и звука с телефона
 await ad.click('#tabs button[data-t="med"]');await W(300);
 const png=Buffer.from(await pres.evaluate(()=>{const c=document.createElement('canvas');c.width=1400;c.height=900;const x=c.getContext('2d');for(let i=0;i<4000;i++){x.fillStyle=`hsl(${i%360},70%,${30+i%50}%)`;x.fillRect(Math.random()*1400,Math.random()*900,30,30)}return c.toDataURL('image/png').split(',')[1]}),'base64');
 await ad.setInputFiles('#upFile',{name:'Портрет.png',mimeType:'image/png',buffer:png});
 await pres.waitForFunction(()=>RM.lib.some(x=>x.kind==='img'),null,{timeout:30000}).catch(()=>{});
 const im=await pres.evaluate(()=>{const L=RM.lib.find(x=>x.kind==='img');return L?{size:L.size,name:L.name,shown:!$("photoLayer").hidden&&$("photoLayer").querySelector('img').src.startsWith('blob:')}:null});
 ok(im&&im.size>24000,'фото загружено с телефона частями'+(im?` (${Math.round(im.size/1024)} КБ)`:''));ok(im&&im.shown,'загруженное фото сразу на экране');
 const nat=await pres.evaluate(()=>new Promise(r=>{const i=$("photoLayer").querySelector('img');i.complete?r(i.naturalWidth):i.onload=()=>r(i.naturalWidth)}));ok(nat>0&&nat<=1920,'фото уменьшено и открывается ('+nat+' px)');
 const wav=Buffer.alloc(44+160000);wav.write('RIFF',0);wav.writeUInt32LE(36+160000,4);wav.write('WAVEfmt ',8);wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22);wav.writeUInt32LE(16000,24);wav.writeUInt32LE(32000,28);wav.writeUInt16LE(2,32);wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(160000,40);
 for(let i=0;i<80000;i++)wav.writeInt16LE(Math.round(Math.sin(i/8)*3000),44+i*2);
 await ad.uncheck('#upShow');await ad.setInputFiles('#upFile',{name:'Фанфары.wav',mimeType:'audio/wav',buffer:wav});
 await pres.waitForFunction(()=>RM.lib.some(x=>x.kind==='snd'),null,{timeout:30000}).catch(()=>{});
 ok(await pres.evaluate(()=>{const L=RM.lib.find(x=>x.kind==='snd');return !!L&&L.size===160044}),'звук загружен целиком');
 await W(1500);ok(await ad.evaluate(()=>document.querySelectorAll('#aBody button[data-c="sound"]').length>0&&document.querySelectorAll('#aBody .im img').length>0),'медиатека в пульте: звук и миниатюра фото');
 await ad.click('#aBody button[data-c="photoHide"]');await W(800);await ad.click('#aBody .im button[data-c="photo"]');await W(900);ok(await pres.evaluate(()=>!$("photoLayer").hidden&&RM.photo&&!!RM.photo.lib),'фото из медиатеки показано повторно');
 await ad.click('#aBody button[data-c="photoHide"]');await W(600);
 ad.once('dialog',d=>d.accept());await ad.click('.mf button[data-c="libDel"]');await W(1200);ok(await pres.evaluate(()=>!RM.lib.some(x=>x.kind==='snd')),'звук удалён из медиатеки');
 await ad.click('#tabs button[data-t="brd"]');await W(300);await ad.fill('#bText','Проверка доски');await ad.click('#aBody button[data-c="board"]');await W(1000);ok(await pres.evaluate(()=>!$("adminBoard").hidden),'доска ведущего');ok(await pres.evaluate(()=>$("adminBoard").querySelector('.ab-l').textContent)==='Ольга Петровна','на доске подпись ником ведущего');
 await ad.click('#tabs button[data-t="pl"]');await W(300);ad.once('dialog',d=>d.accept());await ad.click('#aBody button[data-c="kick"]');await W(1500);ok(await scr(pl)==='sOut','игрок удалён');
 await pres.reload();await pres.waitForFunction(()=>RM.lib&&RM.lib.length>0,null,{timeout:8000}).catch(()=>{});ok(await pres.evaluate(()=>RM.lib.some(x=>x.kind==='img')),'медиатека сохранилась после перезагрузки презентации');
 ok(errs.length===0,'ошибок JavaScript нет'+(errs.length?': '+errs.join(' | '):''));
 await b.close();srv.close();aedes.close();console.log(fails?`ПРОВАЛОВ: ${fails}`:'ВСЁ ХОРОШО');process.exit(fails?1:0)})().catch(e=>{console.error('СБОЙ ТЕСТА:',e.message);process.exit(1)});
