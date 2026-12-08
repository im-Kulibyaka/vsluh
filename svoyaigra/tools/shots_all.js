// Скриншоты ВСЕХ экранов игры и пульта + автоматический поиск огрехов.
// node tools/shots_all.js games/<id>/build/game.html games/<id>/build/pult.html games/<id>/build/shots
// Результат: shots/*.png, листы sheet_game.png, sheet_pult.png, sheet_art.png, отчёт report.txt.
// После запуска ОБЯЗАТЕЛЬНО просмотрите листы и отдельные снимки глазами (чек-лист — в SKILL.md).
const {chromium}=require('playwright');const path=require('path');const fs=require('fs');
const game=path.resolve(process.argv[2]),pultF=path.resolve(process.argv[3]),OUT=path.resolve(process.argv[4]||'shots');
fs.rmSync(OUT,{recursive:true,force:true});fs.mkdirSync(OUT,{recursive:true});
const W=ms=>new Promise(r=>setTimeout(r,ms));const report=[];const note=(s)=>{report.push(s);console.log('  ! '+s)};
const aedes=require(path.join(__dirname,'node_modules','aedes'))();const ws=require(path.join(__dirname,'node_modules','websocket-stream'));const http=require('http');
const crypto=require('crypto');const nacl=require(path.join(__dirname,'node_modules','tweetnacl'));
const shots={game:[],pult:[],art:[]};
// автоматическая проверка вёрстки: текст обрезан/вылезает, элемент за краем экрана
const AUDIT=`(()=>{const out=[];const vis=e=>{const r=e.getBoundingClientRect(),s=getComputedStyle(e);return r.width>0&&r.height>0&&s.visibility!=="hidden"&&s.display!=="none"&&+s.opacity!==0};
 const sel=".q-text>div,.ans-card .txt,.ans-card .note,.theme .nm,.cell span,.team input.nm,.turnbox b,.q-theme,.eyebrow,.q-team span,#rulesBox li,.res-row .nm,.btn,.msgcard .mc-t,#adminBoard .ab-t,.notice,.srow span,.namepick button,.final-cell,.f-title,.f-sub,.cat-title,.cat-sub,#intro h1,#intro .game,#intro .sub,.prog em,.rmind";
 document.querySelectorAll(sel).forEach(e=>{if(!vis(e))return;const r=e.getBoundingClientRect();const name=(e.id?"#"+e.id:e.className&&typeof e.className==="string"?"."+e.className.split(" ")[0]:e.tagName)+" «"+(e.textContent||e.value||"").trim().slice(0,40)+"»";
  const cs=getComputedStyle(e),pl=parseFloat(cs.paddingLeft)||0,pr=parseFloat(cs.paddingRight)||0,pt=parseFloat(cs.paddingTop)||0,pb=parseFloat(cs.paddingBottom)||0;
  let tw=0,th=0,minL=1e9,maxR=-1e9,minT=1e9,maxB=-1e9;const rg=document.createRange();
  const walk=n=>{for(const c of n.childNodes){if(c.nodeType===3&&c.textContent.trim()){rg.selectNodeContents(c);for(const q of rg.getClientRects()){minL=Math.min(minL,q.left);maxR=Math.max(maxR,q.right);minT=Math.min(minT,q.top);maxB=Math.max(maxB,q.bottom)}}
   else if(c.nodeType===1){const s=getComputedStyle(c);if(s.position!=="absolute"&&s.position!=="fixed"&&s.display!=="none")walk(c)}}};walk(e);
  if(maxR>minL&&e.tagName!=="INPUT"){const L=r.left+pl-2,R=r.right-pr+2,T=r.top+pt-2,B=r.bottom-pb+2;const ov=cs.overflow!=="visible"||cs.textOverflow==="ellipsis";
   if((minL<L||maxR>R)&&ov)out.push("текст не помещается по ширине: "+name);else if((minT<T||maxB>B)&&ov)out.push("текст не помещается по высоте: "+name);
   else{let p=e.parentElement;for(let d=0;p&&d<4;d++,p=p.parentElement){const ps=getComputedStyle(p);if(ps.overflow!=="visible"){const pr2=p.getBoundingClientRect();
    if(minL<pr2.left-2||maxR>pr2.right+2||minT<pr2.top-2||maxB>pr2.bottom+2)out.push("текст обрезан рамкой блока: "+name);break}}}}
  if(e.tagName==="INPUT"&&e.scrollWidth>e.clientWidth+3)out.push("текст в поле обрезан: "+name);
  const st=document.getElementById("stage");if(st){const R=st.getBoundingClientRect();if(r.right>R.right+2||r.left<R.left-2||r.bottom>R.bottom+2||r.top<R.top-2)out.push("за краем экрана: "+name)}});
 return out})()`;
const AUDIT_PULT=`(()=>{const out=[];if(document.documentElement.scrollWidth>innerWidth+2)out.push("страница шире экрана телефона ("+document.documentElement.scrollWidth+"px)");
 document.querySelectorAll("button,h2,b,.qq,.ans,input,select").forEach(e=>{const r=e.getBoundingClientRect();if(!r.width)return;if(r.right>innerWidth+2)out.push("за правым краем: "+e.tagName+" «"+(e.textContent||"").trim().slice(0,30)+"»");
  if(e.tagName==="BUTTON"){const rg=document.createRange();let mx=-1e9,mn=1e9;for(const c of e.childNodes)if(c.nodeType===3&&c.textContent.trim()){rg.selectNodeContents(c);for(const q of rg.getClientRects()){mn=Math.min(mn,q.left);mx=Math.max(mx,q.right)}}
   if(mx>mn&&(mn<r.left-1||mx>r.right+1))out.push("подпись кнопки не помещается: «"+e.textContent.trim().slice(0,30)+"»")}});return out})()`;
async function snap(p,kind,name,audit=true){const f=path.join(OUT,kind+'_'+String(shots[kind].length+1).padStart(2,'0')+'_'+name+'.png');await p.screenshot({path:f});shots[kind].push(f);
 if(audit){const a=await p.evaluate(kind==='pult'?AUDIT_PULT:AUDIT).catch(()=>[]);[...new Set(a)].forEach(x=>note(`${path.basename(f)}: ${x}`))}}
(async()=>{const srv=http.createServer();ws.createServer({server:srv},aedes.handle);await new Promise(r=>srv.listen(0,r));const BR='ws://localhost:'+srv.address().port;
 const b=await chromium.launch();const errs=[];
 const mk=async(vw)=>{const c=await b.newContext({viewport:vw});const p=await c.newPage();p.on('pageerror',e=>errs.push('JS: '+e.message));p.on('console',m=>{if(m.type()==='error'&&!/ERR_|net::|favicon|Failed to load resource/.test(m.text()))errs.push('console: '+m.text())});return p};
 const g=await mk({width:1600,height:900});await g.goto('file://'+game+'?broker='+encodeURIComponent(BR));await g.evaluate(()=>localStorage.clear());await g.reload();
 await g.waitForFunction(()=>typeof RM==="undefined"||RM.on,null,{timeout:20000}).catch(()=>note('пульт не подключился к локальному брокеру'));await W(4800);
 await snap(g,'game','zastavka');
 await g.click('#rulesBtn');await W(900);await snap(g,'game','pravila');await g.evaluate(()=>{hush();$("rulesBox").classList.remove("open")});
 await g.evaluate(()=>{$("curtain").classList.add("closed")});await W(1300);await snap(g,'game','perehod-zakryt',false);await g.evaluate(()=>$("curtain").classList.remove("closed"));await W(3600);
 await g.click('#startBtn');await W(5200);await snap(g,'game','tablo');
 await g.click('#setBtn');await W(500);await snap(g,'game','nastroyki');await g.click('#setKeys');await W(400);await snap(g,'game','klavishi');await g.keyboard.press('Escape');
 await g.click('#scores .team:nth-child(1) .np');await W(400);await snap(g,'game','vybor-imeni');await g.mouse.click(10,10);
 await g.keyboard.press('KeyQ');await W(500);await snap(g,'game','qr');await g.keyboard.press('KeyQ');
 const themes=await g.evaluate(()=>THEMES.map(t=>({n:t.name,cat:t.q.findIndex(q=>q.cat)})));
 // кот в мешке
 const ct=themes.findIndex(t=>t.cat>=0);if(ct>=0){await g.click(`.cell[data-id="${ct}-${themes[ct].cat}"]`);await W(2600);await snap(g,'game','kot-v-meshke',false);await g.click('#catGo');await W(1500);
  await g.click('#showAns');await W(1300);await snap(g,'game','kot-vopros');await g.click('#closeQ');await W(900)}
 // по одному самому длинному вопросу в каждой теме — с ответом
 for(let ti=0;ti<themes.length;ti++){const i=await g.evaluate(ti=>{let bi=-1,L=0;THEMES[ti].q.forEach((q,i)=>{if(q.cat)return;const l=(q.q+q.a+(q.n||"")).length;if(l>L){L=l;bi=i}});return bi},ti);
  if(i<0)continue;const el=await g.$(`.cell[data-id="${ti}-${i}"]`);if(!el||await el.evaluate(e=>e.classList.contains('played')))continue;await el.click();await W(1700);await g.click('#showAns');await W(1300);
  await snap(g,'game',`tema${ti+1}-vopros`);await g.click('#closeQ');await W(900)}
 // финал и задания на «+»
 await g.click('#finalCell');await W(1800);await snap(g,'game','final-zastavka',false);await g.click('#finalGo');await W(1500);await g.click('#showAns');await W(1300);await snap(g,'game','final-vopros');
 await g.evaluate(()=>award(1,1000,document.querySelector('#qScore .plus')));
 const np=await g.evaluate(()=>FINAL_PLUS.length);
 for(let k=0;k<np;k++){await g.click('#nextBtn');await W(1100);const kind=await g.evaluate(()=>/class='match'/.test(Q.q)?'sopost':/plist/.test(Q.q)?'spisok':'tekst');
  if(k===0||k===np-1||kind!=='tekst'){await g.click('#showAns');await W(1100);await snap(g,'game',`plus${k+1}-${kind}`)}}
 await g.click('#closeQ');await W(900);
 // элементы пульта на экране
 await g.evaluate(()=>{RM.board="Тишина в классе! Через минуту финальный вопрос.";rmBoard();rmShowMsg("Маша","Белогорцы","Отличный вопрос, спасибо!");["👏","🔥","😂","🎉"].forEach(e=>rmReact(e,{name:"Петя"}))});await W(1400);await snap(g,'game','doska-soobshchenie-reakcii');
 await g.evaluate(()=>{RM.board="";rmBoard();const L=$("photoLayer");L.className="pop";const cv=document.createElement("canvas");cv.width=960;cv.height=640;const x=cv.getContext("2d");const gr=x.createLinearGradient(0,0,0,640);gr.addColorStop(0,"#4a7fa8");gr.addColorStop(1,"#eef5f9");x.fillStyle=gr;x.fillRect(0,0,960,640);x.fillStyle="#17222c";x.font="64px serif";x.fillText("Тестовое фото",250,340);L.querySelector("img").src=cv.toDataURL("image/png");L.hidden=false});await W(800);await snap(g,'game','foto-okno',false);
 await g.evaluate(()=>{$("photoLayer").hidden=true;rmNotice("🔇 Мут: Петя")});await W(700);await snap(g,'game','opoveshchenie');
 // итоги с тестовыми данными
 await g.evaluate(()=>{S.teams.forEach((t,k)=>{t.ok=0;t.bad=0});S.log=[];for(let i=0;i<18;i++){const k=i%S.teams.length,okk=Math.random()>.35;S.log.push({k,ok:okk});okk?S.teams[k].ok++:S.teams[k].bad++}save()});
 await g.click('#resultsBtn');await W(4800);await snap(g,'game','itogi');
 // иллюстрации
 const keys=await g.evaluate(()=>Object.keys(ART).filter(k=>k!=="curtain"));
 const a=await mk({width:400,height:500});await a.goto('file://'+game);await W(1200);await a.addStyleTag({content:'#curtain{display:none!important}'});
 for(const k of keys){await a.evaluate(k=>{let c=document.getElementById('cardX');if(!c){c=document.createElement('div');c.id='cardX';c.style.cssText='position:fixed;left:0;top:0;width:400px;height:500px;z-index:99999;background:#eef3f5';document.body.appendChild(c)}c.innerHTML=ART[k]();const s=c.querySelector('svg');s.style.width='400px';s.style.height='500px';s.style.display='block'},k);
  await W(1800);await snap(a,'art',k,false)}
 // пульт
 const salt=await g.evaluate(()=>typeof KD!=="undefined"?KD.salt:null);
 if(salt){const seed=crypto.pbkdf2Sync('svoyaigra-test',salt,120000,32,'sha256');const pub=Buffer.from(nacl.sign.keyPair.fromSeed(new Uint8Array(seed)).publicKey).toString('base64');
  await g.evaluate(k=>KD.adminPub=k,pub);await g.click('#homeBtn2').catch(()=>{});await W(4500);const room=await g.evaluate(()=>RM.room);const purl='file://'+pultF+'?r='+room+'&b=0&broker='+encodeURIComponent(BR);
  const p0=await mk({width:390,height:844});await p0.goto('file://'+pultF);await W(800);await snap(p0,'pult','net-komnaty');
  const pl=await mk({width:390,height:844});await pl.goto(purl);await W(2500);await snap(pl,'pult','ozhidanie-vedushchego');
  const ad=await mk({width:390,height:844});await ad.goto(purl);await ad.evaluate(k=>KD.adminPub=k,pub);await W(800);await ad.click('#admBtn');await W(300);await snap(ad,'pult','vhod-vedushchego');
  await ad.fill('#pwIn','svoyaigra-test');await ad.click('#pwGo');await ad.waitForFunction(()=>P.ast,null,{timeout:20000});await W(1500);
  await snap(pl,'pult','vhod-igroka');await pl.fill('#jName','Маша');await pl.click('#jGo');await W(1300);await snap(pl,'pult','zayavka');
  await ad.click('#tabs button[data-t="pl"]');await W(400);await snap(ad,'pult','admin-igroki-zayavka');await ad.click('#aBody button[data-c="approve"]');await W(1400);
  await pl.fill('#mText','Привет всем!');await pl.click('#mSend');await W(1200);await snap(pl,'pult','igrok');
  await ad.click('#tabs button[data-t="msg"]');await W(400);await snap(ad,'pult','admin-soobshcheniya');await ad.click('#aBody button[data-c="msgOk"]');await W(800);
  ad.once('dialog',d=>d.accept('Ольга Петровна'));await ad.click('#aBody button[data-c="_nick"]');await W(1000);await ad.fill('#cText','Молодцы! Следующий вопрос — самый трудный.');await ad.click('#aBody button[data-c="_chat"]');await W(1200);
  await snap(ad,'pult','admin-chat-nik');await snap(pl,'pult','igrok-chat');await snap(g,'game','chat-vedushchego');
  await ad.click('#tabs button[data-t="ctl"]');await W(400);await ad.click('#aBody button[data-c="start"]');await W(6000);await snap(ad,'pult','admin-pult-tablo');
  await ad.click('#aBody .grid button:not([disabled])');await W(2600);await snap(ad,'pult','admin-pult-vopros');await ad.click('#aBody button[data-c="close"]').catch(()=>{});await W(1200);
  await ad.click('#tabs button[data-t="brd"]');await W(400);await snap(ad,'pult','admin-doska');await ad.click('#tabs button[data-t="med"]');await W(400);await snap(ad,'pult','admin-media');
  const png=Buffer.from(await g.evaluate(()=>{const c=document.createElement('canvas');c.width=1200;c.height=800;const x=c.getContext('2d');const gr=x.createLinearGradient(0,0,0,800);gr.addColorStop(0,'#4a7fa8');gr.addColorStop(1,'#eef5f9');x.fillStyle=gr;x.fillRect(0,0,1200,800);x.fillStyle='#17222c';x.font='90px serif';x.fillText('Фото с телефона',250,420);return c.toDataURL('image/png').split(',')[1]}),'base64');
  await ad.setInputFiles('#upFile',{name:'Фото с телефона.png',mimeType:'image/png',buffer:png});await g.waitForFunction(()=>RM.lib.some(x=>x.kind==='img'),null,{timeout:30000}).catch(()=>{});await W(1200);await snap(g,'game','foto-s-telefona',false);
  const wav=Buffer.alloc(44+64000);wav.write('RIFF',0);wav.writeUInt32LE(36+64000,4);wav.write('WAVEfmt ',8);wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22);wav.writeUInt32LE(16000,24);wav.writeUInt32LE(32000,28);wav.writeUInt16LE(2,32);wav.writeUInt16LE(16,34);wav.write('data',36);wav.writeUInt32LE(64000,40);
  await ad.uncheck('#upShow');await ad.setInputFiles('#upFile',{name:'Фанфары.wav',mimeType:'audio/wav',buffer:wav});await g.waitForFunction(()=>RM.lib.some(x=>x.kind==='snd'),null,{timeout:30000}).catch(()=>{});await W(1500);
  await ad.click('#aBody button[data-c="photoHide"]');await W(1500);await snap(ad,'pult','admin-media-zagruzheno');
  await ad.click('#tabs button[data-t="pl"]');await W(400);await ad.click('#aBody button[data-c="mute"]');await W(1200);await snap(pl,'pult','igrok-v-mute');
  ad.once('dialog',d=>d.accept());await ad.click('#aBody button[data-c="kick"]');await W(1400);await snap(pl,'pult','igrok-udalyon')}
 // листы-сводки
 for(const [kind,cols,w,h] of [['game',4,400,225],['pult',6,195,422],['art',6,200,250]]){const L=shots[kind];if(!L.length)continue;
  const cells=L.map(f=>`<figure><img src="data:image/png;base64,${fs.readFileSync(f).toString('base64')}"><figcaption>${path.basename(f,'.png')}</figcaption></figure>`).join('');
  const sp=await b.newPage({viewport:{width:cols*(w+8)+8,height:400}});await sp.setContent(`<style>body{margin:0;background:#222;font:11px sans-serif;color:#ddd;display:grid;grid-template-columns:repeat(${cols},${w}px);gap:8px;padding:8px}figure{margin:0}img{width:${w}px;height:${h}px;object-fit:cover;display:block}</style>${cells}`);
  await sp.screenshot({path:path.join(OUT,'sheet_'+kind+'.png'),fullPage:true});await sp.close()}
 errs.forEach(e=>note(e));
 fs.writeFileSync(path.join(OUT,'report.txt'),(report.length?report.join('\n'):'Автоматических замечаний нет.')+'\n\nОбязательно просмотрите все снимки глазами — автоматика ловит не всё (см. чек-лист в SKILL.md).\n');
 await b.close();srv.close();aedes.close();
 console.log(`Снимков: игра ${shots.game.length}, пульт ${shots.pult.length}, иллюстрации ${shots.art.length}. Замечаний автоматики: ${report.length}. Папка: ${OUT}`)})().catch(e=>{console.error('СБОЙ:',e);process.exit(1)});
