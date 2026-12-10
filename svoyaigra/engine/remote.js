
/* ===================== ПУЛЬТ С ТЕЛЕФОНА: СТОРОНА ПРЕЗЕНТАЦИИ ===================== */
const RM={on:false,room:null,topic:null,key:null,cli:null,bi:0,pl:{},msgs:[],adm:{},pk:null,lastSt:"",lastAst:{},board:"",boardBy:"",photo:null,notify:true,audio:null,vits:null,lib:[],up:{},admNames:{}};
function rmSavePl(){try{localStorage.setItem("kd_pl_"+RM.room,JSON.stringify({pl:RM.pl,msgs:RM.msgs.slice(-40),an:RM.admNames}))}catch(e){}}
function rmInit(fresh){if(typeof mqtt==="undefined"||typeof nacl==="undefined"||typeof KD==="undefined")return;
 try{RM.room=(!fresh&&localStorage.getItem("kd_room_"+GAME.id))||kdRid(10);localStorage.setItem("kd_room_"+GAME.id,RM.room)}catch(e){RM.room=kdRid(10)}
 const k=kdRoom(RM.room);RM.topic=k.topic;RM.key=k.key;RM.pk=nacl.box.keyPair();RM.adm={};RM.lastAst={};RM.lastSt="";RM.pl={};RM.msgs=[];
 try{const d=JSON.parse(localStorage.getItem("kd_pl_"+RM.room)||"null");if(d){RM.pl=d.pl||{};RM.msgs=d.msgs||[];RM.admNames=d.an||{}}}catch(e){}
 if(RM.cli){try{RM.cli.end(true)}catch(e){}RM.cli=null}RM.on=false;rmQR();rmInd();rmConnect(0)}
function rmConnect(i){const L=kdBrokerList();if(i>=L.length){RM.on=false;rmInd();return}const [u,o]=L[i];let ok=false;
 let c;try{c=mqtt.connect(u,Object.assign({},o,{clientId:"kdp_"+kdRid(10),reconnectPeriod:4000,connectTimeout:9000,clean:true}))}catch(e){return rmConnect(i+1)}
 const tm=setTimeout(()=>{if(!ok){try{c.end(true)}catch(e){}rmConnect(i+1)}},11000);
 c.on("connect",()=>{ok=true;clearTimeout(tm);RM.cli=c;RM.bi=i;RM.on=true;c.subscribe(RM.topic+"/c");RM.lastSt="";RM.lastAst={};rmQR();rmTick()});
 c.on("close",()=>{if(RM.cli===c){RM.on=false;rmInd()}});
 c.on("message",(t,m)=>rmOnMsg(String(m)))}
function rmPub(sub,o,retain){if(!RM.cli||!RM.on)return;try{RM.cli.publish(RM.topic+"/"+sub,kdSeal(o,RM.key),{qos:0,retain:!!retain})}catch(e){}}
function rmTo(cid,o){rmPub("p",Object.assign({to:cid},o))}
function rmAdminOn(){const now=Date.now();return Object.values(RM.adm).some(a=>now-a.seen<30000)}
function rmUrl(){const bp=new URLSearchParams(location.search).get("broker");return KD.pult+"?r="+RM.room+"&b="+RM.bi+(bp?"&broker="+encodeURIComponent(bp):"")}

/* ---- сообщения с телефонов ---- */
function rmOnMsg(s){const m=kdOpen(s,RM.key);if(!m||!m.cid)return;const cid=kdClean(m.cid,40),now=Date.now(),p=RM.pl[cid];
 switch(m.t){
  case "hello":rmTo(cid,{t:"hi"});RM.lastSt="";setTimeout(rmTick,60);break;
  case "join":{if(p&&p.st==="kicked"){rmTo(cid,{t:"kicked"});break}if(!rmAdminOn()){rmTo(cid,{t:"wait"});break}
   const name=kdClean(m.name,24),team=kdClean(m.team,24);if(!name)break;
   RM.pl[cid]=Object.assign(p||{m:false},{name,team,st:p&&p.st==="ok"?"ok":"pending",t:now});rmSavePl();rmTo(cid,{t:"joined",st:RM.pl[cid].st});rmPush();break}
  case "react":if(!p||p.st!=="ok"||p.m||now-(p.lr||0)<900||!KD.reacts.includes(m.e))break;p.lr=now;rmReact(m.e,p);break;
  case "msg":{if(!p||p.st!=="ok"||p.m)break;if(now-(p.lm||0)<4000){rmTo(cid,{t:"slow"});break}p.lm=now;
   const text=kdClean(m.text,160);if(!text)break;const id=kdRid(6);RM.msgs.push({id,cid,name:p.name,team:p.team,text,st:"q",t:now});rmSavePl();rmTo(cid,{t:"msgQ",id,text});rmPush();break}
  case "adminHello":rmAdminHello(cid,m);break;
  case "a":rmAdminMsg(cid,m);break}}
function rmAdminHello(cid,m){try{const ts=+m.ts;if(!(Math.abs(Date.now()-ts)<10*60000))return;const a0=RM.adm[cid];if(a0&&a0.ts>=ts)return;
 if(!nacl.sign.detached.verify(KDenc.encode(RM.room+"|"+cid+"|"+m.epk+"|"+ts),kdUb64(m.sig),kdUb64(KD.adminPub))){rmTo(cid,{t:"adminNo"});return}
 const first=!rmAdminOn();RM.adm[cid]={epk:kdUb64(m.epk),ts,seen:Date.now(),seq:0};RM.lastAst[cid]="";rmTo(cid,{t:"adminOk",ppk:kdB64(RM.pk.publicKey)});
 if(first)toast("Ведущий подключился к пульту");setTimeout(rmTick,150)}catch(e){}}
function rmAdminMsg(cid,m){const a=RM.adm[cid];if(!a)return;const o=kdUnbox(m,a.epk,RM.pk.secretKey);if(!o||!(o.seq>a.seq))return;a.seq=o.seq;a.seen=Date.now();
 try{rmCmd(o,cid)}catch(e){console.error(e)}}
function rmToAdmin(cid,o){const a=RM.adm[cid];if(!a)return;rmPub("p",Object.assign({to:cid,t:"a"},kdBox(o,a.epk,RM.pk.secretKey)))}

/* ---- состояние для телефонов и для ведущего ---- */
function rmPublic(){const pl={};for(const [c,p] of Object.entries(RM.pl))pl[c]=[p.st,p.m?1:0,p.name,p.team];
 return {t:"st",admin:rmAdminOn(),teams:S.teams.map(t=>t.name),turn:S.turn,scr:current,q:(Q&&$("qlayer").classList.contains("open"))?{th:Q.theme,v:Q.value}:null,pl,
  chat:RM.msgs.filter(x=>x.st==="ok"||x.st==="adm").slice(-8).map(x=>[x.name,x.team,x.text,x.st==="adm"?1:0])}}
function rmAdminState(cid){const qo=$("qlayer").classList.contains("open"),pl={};for(const [c,p] of Object.entries(RM.pl))pl[c]={name:p.name,team:p.team,st:p.st,m:!!p.m};
 return {k:"ast",scr:current,teams:S.teams.map(t=>({name:t.name,score:t.score,skip:t.skip|0})),turn:S.turn,auto:!!S.auto,fw:S.finalWinner,
  played:Object.keys(S.played),finalPlayed:!!S.finalPlayed,themes:THEMES.map(t=>t.name),values:VALUES,
  q:(Q&&qo)?{th:Q.theme,v:Q.value,eb:Q.eyebrow,q:plain(Q.q),a:Q.a,n:Q.n||"",step:!!Q.step,fin:Q.id==="final",next:!$("nextBtn").hidden,nextLbl:$("nextBtn").textContent,shown:$("ansCard").classList.contains("show"),undo:!$("undoBtn").hidden}:null,
  timer:{on:qo&&!$("timer").hidden,left:Math.max(0,Math.ceil(T.left||0)),run:!!T.run},
  cat:$("catlayer").classList.contains("open"),fin:$("finallayer").classList.contains("open"),rules:$("rulesBox").classList.contains("open")||!$("rulesLayer").hidden,
  voice:!!S.voice,vn:S.voiceName,board:RM.board,readMsgs:!!RM.readMsgs,tts:!!RM.ttsOk,photo:RM.photo,qr:!$("qrLayer").hidden,notify:RM.notify,
  pl,msgs:RM.msgs.filter(x=>x.st==="q").concat(RM.msgs.filter(x=>x.st!=="q").slice(-12)),url:rmUrl(),
  me:rmAdmName(cid),lib:RM.lib.map(x=>({id:x.id,name:x.name,kind:x.kind,size:x.size})),up:Object.values(RM.up).map(u=>({id:u.id,name:u.name,got:u.got,n:u.n}))}}
function rmTick(){rmInd();if(!RM.on)return;const st=JSON.stringify(rmPublic());if(st!==RM.lastSt){RM.lastSt=st;rmPub("s",JSON.parse(st),true)}
 for(const cid of Object.keys(RM.adm)){if(Date.now()-RM.adm[cid].seen>90000){delete RM.adm[cid];delete RM.lastAst[cid];continue}
  const a=JSON.stringify(rmAdminState(cid));if(a!==RM.lastAst[cid]){RM.lastAst[cid]=a;rmToAdmin(cid,JSON.parse(a))}}}
setInterval(rmTick,1000);
function rmPush(){setTimeout(rmTick,40)}

/* ---- команды ведущего ---- */
function rmCmd(o,cid){const c=o.c,p=o.id?RM.pl[o.id]:null,qo=()=>$("qlayer").classList.contains("open");
 switch(c){
  case "ping":break;
  case "approve":if(p){p.st="ok";rmEnsureTeam(p.team);rmTo(o.id,{t:"joined",st:"ok"});toast("В игру вошёл: "+p.name+(p.team?" · «"+p.team+"»":""))}break;
  case "reject":if(p){rmTo(o.id,{t:"rejected"});delete RM.pl[o.id]}break;
  case "mute":if(p){p.m=!!o.on;rmTo(o.id,{t:"muted",on:p.m});if(o.notify)rmNotice((p.m?"🔇 Мут: ":"🔊 Мут снят: ")+p.name)}break;
  case "muteAll":for(const [id,q] of Object.entries(RM.pl))if(q.st==="ok"){q.m=!!o.on;rmTo(id,{t:"muted",on:q.m})}if(o.notify)rmNotice(o.on?"🔇 Мут для всех игроков":"🔊 Мут снят со всех игроков");break;
  case "rename":if(p){const n=kdClean(o.name,24);if(n){p.name=n;rmTo(o.id,{t:"renamed",name:n})}}break;
  case "team":if(p){p.team=kdClean(o.team,24);rmEnsureTeam(p.team);rmTo(o.id,{t:"teamSet",team:p.team})}break;
  case "kick":if(p){p.st="kicked";p.m=true;rmTo(o.id,{t:"kicked"});if(o.notify)rmNotice("⛔ Удалён из игры: "+p.name)}break;
  case "forget":if(p)delete RM.pl[o.id];break;
  case "notifySet":RM.notify=!!o.on;break;
  case "readMsgs":RM.readMsgs=!!o.on;break;
  case "msgOk":{const m=RM.msgs.find(x=>x.id===o.mid);if(m&&m.st==="q"){m.st="ok";rmShowMsg(m.name,m.team,m.text);rmTo(m.cid,{t:"msgOk",id:m.id})}break}
  case "msgNo":{const m=RM.msgs.find(x=>x.id===o.mid);if(m&&m.st==="q"){m.st="no";rmTo(m.cid,{t:"msgNo",id:m.id})}break}
  case "board":RM.board=kdClean(o.text,300);RM.boardBy=rmAdmName(cid);rmBoard();break;
  case "boardHide":RM.board="";rmBoard();break;
  case "notice":{const t=kdClean(o.text,160);if(t)rmNotice(t);break}
  case "say":{const t=kdClean(o.text,300);if(t){if(o.show){RM.board=t;RM.boardBy=rmAdmName(cid);rmBoard()}rmTTS(t)}break}
  case "ttsPrep":rmTTSPrep();break;
  case "admName":{RM.admNames[cid]=kdClean(o.name,24)||"Ведущий";if(!$("adminBoard").hidden&&RM.boardBy)rmBoard(true);break}
  case "chat":{const t=kdClean(o.text,200);if(!t)break;const name=rmAdmName(cid);RM.msgs.push({id:kdRid(6),cid:"admin",name,team:"",text:t,st:"adm",t:Date.now()});rmShowMsg(name,"",t,true);break}
  case "upStart":rmUpStart(cid,o);return;
  case "upChunk":rmUpChunk(cid,o);return;
  case "upEnd":rmUpEnd(cid,o);break;
  case "libDel":rmLibDel(o.lib);break;
  case "sound":if(o.lib){const L=rmLib(o.lib);if(L&&L.kind==="snd")rmPlay(L.url)}else rmSound(o.url);break;
  case "soundStop":rmSoundStop();break;
  case "photo":if(o.lib){const L=rmLib(o.lib);if(L&&L.kind==="img")rmShowPhoto(L.url,o.mode,{lib:L.id,name:L.name})}else rmPhoto(o.url,o.mode);break;
  case "photoHide":rmPhoto(null);break;
  case "start":if(current==="intro"){$("rulesBox").classList.remove("open");$("startBtn").click()}break;
  case "toBoard":if(current!=="board"&&!qo())curtainTo("board",()=>renderBoard(true));break;
  case "results":if(qo())closeQuestion();curtainTo("results",renderResults);break;
  case "home":if(qo())closeQuestion();goHome();break;
  case "open":{if(current!=="board"||qo()||$("catlayer").classList.contains("open")||$("finallayer").classList.contains("open"))break;
   const el=document.querySelector(`.cell[data-id="${+o.ti}-${+o.i}"]`);if(el&&!el.classList.contains("played"))openCell(+o.ti,+o.i,el);break}
  case "final":if(current==="board"&&!qo()&&!S.finalPlayed)$("finalCell").click();break;
  case "finalGo":if($("finallayer").classList.contains("open"))$("finalGo").click();break;
  case "catGo":if($("catlayer").classList.contains("open"))$("catGo").click();break;
  case "reveal":if(qo())revealAnswer();break;
  case "close":if(qo())closeQuestion();break;
  case "undoQ":if(qo()&&!$("undoBtn").hidden)$("undoBtn").click();break;
  case "next":if(qo()&&!$("nextBtn").hidden)$("nextBtn").click();break;
  case "timer":if(qo()&&!$("timer").hidden)$("timer").click();break;
  case "award":{const k=+o.k;if(!S.teams[k])break;const v=Math.round(+o.v)||0;let btn=null;
   if(qo()){const row=document.querySelectorAll("#qScore .q-team")[k];btn=row&&row.querySelector(v>0?".plus":".minus");if(btn&&btn.disabled)break}
   award(k,v,btn||document.querySelectorAll("#scores .team")[k]||$("stage"));if(!qo())renderScores();break}
  case "turn":advanceTurn(o.d<0?-1:1,false);break;
  case "turnSet":if(S.teams[+o.k])setTurn(+o.k,true);break;
  case "lots":drawLots();break;
  case "undo":undoAward();break;
  case "auto":S.auto=!!o.on;save();renderTurn();break;
  case "readQ":if(qo())speakQ();break;
  case "readA":if(qo())say("Правильный ответ. "+Q.a);break;
  case "rules":rmRulesShow(true);break;
  case "rulesClose":rmRulesShow(false);break;
  case "voice":if(!!o.on!==!!S.voice)toggleVoice();break;
  case "voiceName":S.voiceName=o.v==="dmitri"?"dmitri":"irina";save();applyVoice();break;
  case "hush":hush();rmSoundStop();break;
  case "qr":$("qrLayer").hidden=!o.on;break;
  case "teamName":if(S.teams[+o.k]){const n=kdClean(o.name,30);if(n){S.teams[+o.k].name=n;save();renderScores()}}break;
  case "newGame":if(qo())closeQuestion();$("dlgYes").click();break}
 rmSavePl();rmPush()}

/* ---- элементы на экране презентации ---- */
$("stage").insertAdjacentHTML("beforeend",`<div id="rxLayer" aria-hidden="true"></div><div id="msgStack" aria-live="polite"></div>
 <div id="adminBoard" hidden><div class="ab-l">Ведущий</div><div class="ab-t"></div></div>
 <div id="photoLayer" hidden><div class="ph-box"><img alt="Фото от ведущего"></div></div>
 <div id="qrLayer" class="fxlayer" hidden><div class="fxbox paper qrbox"><h3>Пульт с телефона</h3><div class="qr-row"><div class="qr-img"></div><div class="qr-txt">
  <p>Отсканируйте QR-код камерой телефона, введите имя и название команды.</p><p>Вход откроется, когда ведущий войдёт в пульт, а каждую заявку он одобрит.</p>
  <p>Реакции появляются на экране сразу, сообщения — после проверки ведущим.</p><p class="qr-url"></p></div></div>
  <div class="fxbtns"><button class="btn small primary" id="qrClose">Закрыть</button></div></div></div>
 <div id="rulesLayer" class="fxlayer" hidden><div class="fxbox paper rulesbox2"><h3>Правила игры</h3><div class="rules-wrap"><div class="r-list"></div><aside class="rules-qr"><div class="qr-img"></div><div class="qr-cap">Пульт с телефона</div></aside></div>
  <div class="fxbtns"><button class="btn small" id="rulesVoice2">▶ Слушать правила</button><button class="btn small primary" id="rulesClose2">Понятно</button></div></div></div>
 <span id="rmInd" class="rmind" title="Пульт с телефона: нажмите, чтобы показать QR-код (Q)"><i></i>📱 <b>—</b></span>`);
document.querySelector("#board .brand").appendChild($("rmInd"));
$("rmInd").onclick=()=>{$("qrLayer").hidden=false};$("qrClose").onclick=()=>{$("qrLayer").hidden=true};
$("qrLayer").addEventListener("click",e=>{if(e.target===$("qrLayer"))$("qrLayer").hidden=true});
$("rulesLayer").addEventListener("click",e=>{if(e.target===$("rulesLayer"))rmRulesShow(false)});
(function(){const rb=$("rulesBox"),ol=rb.querySelector("ol"),w=document.createElement("div");w.className="rules-wrap";ol.before(w);w.appendChild(ol);
 w.insertAdjacentHTML("beforeend",'<aside class="rules-qr"><div class="qr-img"></div><div class="qr-cap">Пульт с телефона:<br>реакции и сообщения</div></aside>');
 $("rulesClose").insertAdjacentHTML("beforebegin",'<button class="btn small" id="rulesVoice">▶ Слушать правила</button> ');
 $("rulesLayer").querySelector(".r-list").innerHTML=ol.outerHTML;
 $("rulesVoice").onclick=$("rulesVoice2").onclick=rmRulesVoice;$("rulesClose2").onclick=()=>rmRulesShow(false);
 const rc=$("rulesClose").onclick;$("rulesClose").onclick=()=>{hush();rc&&rc()}})();
function rmRulesVoice(){if(!S.voice){S.voice=true;save();syncVoice()}playKeys([VK("rules")])}
function rmRulesShow(on){if(on){if(current==="intro"){$("rulesBox").classList.add("open");torn($("rulesBox"),.9)}else $("rulesLayer").hidden=false;rmRulesVoice()}
 else{$("rulesBox").classList.remove("open");$("rulesLayer").hidden=true;hush()}}
function rmQR(){const url=RM.on?rmUrl():"";document.querySelectorAll(".qr-img").forEach(d=>{
  if(!RM.on||typeof qrcode==="undefined"){d.innerHTML='<div class="qr-off">Пульт подключается…<br><small>нужен интернет</small></div>';return}
  const q=qrcode(0,"M");q.addData(url);q.make();d.innerHTML=q.createSvgTag({cellSize:4,margin:2,scalable:true})});
 document.querySelectorAll(".qr-url").forEach(p=>p.textContent=url?url.replace(/^https:\/\//,""):"")}
function rmInd(){const d=$("rmInd");if(!d)return;const ok=Object.values(RM.pl).filter(p=>p.st==="ok").length,pend=Object.values(RM.pl).filter(p=>p.st==="pending").length;
 d.querySelector("b").textContent=RM.on?String(ok)+(pend?` +${pend}`:""):"офлайн";d.classList.toggle("on",RM.on);d.classList.toggle("adm",rmAdminOn())}
function rmReact(e,p){const L=$("rxLayer");if(L.childElementCount>40)L.firstElementChild.remove();const d=document.createElement("div");d.className="rx";
 d.style.left=(6+Math.random()*86)+"%";d.style.setProperty("--dx",(Math.random()*120-60).toFixed(0)+"px");d.style.animationDuration=(3.2+Math.random()*1.6).toFixed(2)+"s";
 d.innerHTML=`<span>${e}</span><em></em>`;d.querySelector("em").textContent=p.name;L.appendChild(d);setTimeout(()=>d.remove(),5200)}
function rmEnsureTeam(name){name=kdClean(name,30);if(!name)return;if(S.teams.some(t=>t.name.trim().toLowerCase()===name.toLowerCase()))return;
 if(S.teams.length>=6){toast("На табло уже 6 команд — «"+name+"» не добавлена");return}
 S.teams.push({name,score:0,ok:0,bad:0,skip:0});save();if(current==="board")renderScores();else renderTurn();toast("На табло добавлена команда «"+name+"»")}
function rmShowMsg(name,team,text,adm){if(RM.readMsgs)setTimeout(()=>rmTTS(name+" пишет: "+text),400);const box=$("msgStack");if(box.childElementCount>3)box.firstElementChild.remove();const d=document.createElement("div");d.className="msgcard paper"+(adm?" adm":"");
 d.innerHTML='<div class="mc-h"><b></b><span></span></div><div class="mc-t"></div>';d.querySelector("b").textContent=name;d.querySelector("span").textContent=adm?"★ ведущий":team?"«"+team+"»":"";
 d.querySelector(".mc-t").textContent=text;box.appendChild(d);rmPlaceMsgs();tone(SND.open);setTimeout(()=>{d.classList.add("out");setTimeout(()=>d.remove(),600)},11000)}
function rmPlaceMsgs(){const b=$("adminBoard"),m=$("msgStack");m.style.top=(!b.hidden?Math.max(190,b.offsetTop+b.offsetHeight+18):190)+"px"}
function rmBoard(quiet){const b=$("adminBoard");b.querySelector(".ab-l").textContent=RM.boardBy||"Ведущий";
 if(RM.board){b.querySelector(".ab-t").textContent=RM.board;b.hidden=false;if(!quiet){b.classList.remove("in");void b.offsetWidth;b.classList.add("in");tone(SND.reveal)}}else b.hidden=true;rmPlaceMsgs()}
function rmNotice(t){const d=document.createElement("div");d.className="notice";d.textContent=t;stage.appendChild(d);tone(SND.minus);setTimeout(()=>d.remove(),4200)}
function rmGoodUrl(u){return typeof u==="string"&&/^https:\/\/[^\s"'<>]+$/i.test(u)}
function rmSound(u){if(!rmGoodUrl(u))return;rmPlay(u)}
function rmPlay(u){try{if(!RM.audio)RM.audio=new Audio();RM.audio.src=u;RM.audio.currentTime=0;RM.audio.play().catch(()=>toast("Браузер не дал включить звук: щёлкните один раз по экрану презентации"))}catch(e){}}
function rmSoundStop(){try{if(RM.audio){RM.audio.pause();RM.audio.currentTime=0}}catch(e){}}
function rmPhoto(u,mode){if(!u||!rmGoodUrl(u)){$("photoLayer").hidden=true;RM.photo=null;return}rmShowPhoto(u,mode,{url:u})}
function rmShowPhoto(src,mode,info){const L=$("photoLayer");RM.photo=Object.assign({mode:mode==="full"?"full":"pop"},info);L.className=RM.photo.mode;L.querySelector("img").src=src;L.hidden=false;tone(SND.open)}
function rmAdmName(cid){return (cid&&RM.admNames[cid])||"Ведущий"}
/* ---- файлы с телефона ведущего: приходят частями по зашифрованному каналу, хранятся в браузере презентации ---- */
const RM_MIME={img:["image/jpeg","image/png","image/webp","image/gif"],snd:["audio/mpeg","audio/mp4","audio/aac","audio/ogg","audio/wav","audio/x-wav","audio/webm","audio/x-m4a"]};
const RM_MAX={img:4e6,snd:12e6,total:80e6,chunk:24000,minChunk:8000}; // часть ≤ 24 КБ: публичный брокер shiftr.io пропускает сообщения < 64 КБ
function rmLib(id){return RM.lib.find(x=>x.id===id)}
function rmUpStart(cid,o){const kind=o.kind==="img"?"img":o.kind==="snd"?"snd":null,size=Math.floor(+o.size),n=Math.floor(+o.n),id=kdClean(o.id,16);
 const used=RM.lib.reduce((a,x)=>a+x.size,0);let err="";
 if(!kind||!RM_MIME[kind].includes(o.mime))err="Такой тип файла не поддерживается";else if(!(size>0&&size<=RM_MAX[kind]))err="Файл слишком большой";
 else if(used+size>RM_MAX.total)err="Память презентации заполнена — удалите старые файлы";else if(!id||!(n>0&&n<=Math.ceil(size/RM_MAX.minChunk)+1))err="Ошибка передачи";
 if(err){rmToAdmin(cid,{k:"upErr",id,msg:err});return}
 if(!RM.up[id])RM.up[id]={id,cid,kind,mime:o.mime,size,n,name:kdClean(o.name,60)||"файл",show:!!o.show,parts:new Array(n),got:0,t:Date.now()};
 rmToAdmin(cid,{k:"upAck",id,i:-1})}
function rmUpChunk(cid,o){const u=RM.up[o.id],i=Math.floor(+o.i);if(!u||u.cid!==cid||!(i>=0&&i<u.n)||typeof o.d!=="string"||o.d.length>RM_MAX.chunk*1.4+8)return;
 if(!u.parts[i]){u.parts[i]=o.d;u.got++}u.t=Date.now();rmToAdmin(cid,{k:"upAck",id:u.id,i})}
function rmUpEnd(cid,o){const u=RM.up[o.id];if(!u||u.cid!==cid)return;
 try{if(u.got!==u.n)throw new Error("не все части получены");const ps=u.parts.map(kdUb64),len=ps.reduce((a,p)=>a+p.length,0);if(len!==u.size)throw new Error("размер не совпал");
  const bytes=new Uint8Array(len);let off=0;for(const p of ps){bytes.set(p,off);off+=p.length}
  const blob=new Blob([bytes],{type:u.mime}),item={id:u.id,name:u.name,kind:u.kind,mime:u.mime,size:u.size,url:URL.createObjectURL(blob)};
  RM.lib.push(item);rmIdb("put",{id:item.id,name:item.name,kind:item.kind,mime:item.mime,size:item.size,blob,t:Date.now()});
  rmToAdmin(cid,{k:"upDone",id:u.id});toast((u.kind==="img"?"🖼 Фото":"🎵 Звук")+" от ведущего: "+u.name);
  if(u.show){if(u.kind==="img")rmShowPhoto(item.url,"pop",{lib:item.id,name:item.name});else rmPlay(item.url)}}
 catch(e){rmToAdmin(cid,{k:"upErr",id:u.id,msg:"Файл не собрался: "+e.message})}
 delete RM.up[u.id]}
function rmLibDel(id){const i=RM.lib.findIndex(x=>x.id===id);if(i<0)return;const L=RM.lib[i];if(RM.photo&&RM.photo.lib===id){$("photoLayer").hidden=true;RM.photo=null}
 try{URL.revokeObjectURL(L.url)}catch(e){}RM.lib.splice(i,1);rmIdb("delete",id)}
setInterval(()=>{const now=Date.now();for(const u of Object.values(RM.up))if(now-u.t>60000)delete RM.up[u.id]},15000);
/* медиатека хранится в IndexedDB браузера презентации (переживает перезагрузку страницы) */
function rmIdbOpen(){return new Promise((res,rej)=>{if(!window.indexedDB)return rej(new Error("нет IndexedDB"));const r=indexedDB.open("kd-media-"+GAME.id,1);
 r.onupgradeneeded=()=>r.result.createObjectStore("f",{keyPath:"id"});r.onsuccess=()=>res(r.result);r.onerror=()=>rej(r.error)})}
function rmIdb(op,arg){return rmIdbOpen().then(db=>new Promise((res,rej)=>{const tx=db.transaction("f",op==="all"?"readonly":"readwrite"),st=tx.objectStore("f");
 const r=op==="all"?st.getAll():op==="put"?st.put(arg):st.delete(arg);r.onsuccess=()=>res(r.result);r.onerror=()=>rej(r.error)})).catch(e=>{console.warn("медиатека:",e.message);return null})}
rmIdb("all").then(L=>{if(!L)return;for(const x of L.sort((a,b)=>a.t-b.t))if(!rmLib(x.id)&&RM_MIME[x.kind]&&x.blob)RM.lib.push({id:x.id,name:x.name,kind:x.kind,mime:x.mime,size:x.size,url:URL.createObjectURL(x.blob)});rmPush()});
/* озвучка произвольного текста голосом Piper прямо в браузере:
   фонемизатор espeak (WebAssembly) + нейросеть onnxruntime-web + модель Ирины/Дмитрия (Hugging Face), с кэшем; иначе — голос браузера */
const TTS={phon:"https://cdn.jsdelivr.net/npm/@diffusionstudio/piper-wasm@1.0.0/build/piper_phonemize",ort:"https://cdnjs.cloudflare.com/ajax/libs/onnxruntime-web/1.18.0/",
 model:"https://huggingface.co/rhasspy/piper-voices/resolve/main/ru/ru_RU/",v:{},busy:null};
(function(){const b=new URLSearchParams(location.search).get("ttsbase");if(b){TTS.phon=b+"piper_phonemize";TTS.ort=b;TTS.model=b+"models/"}})();
function ttsScript(src){return new Promise((res,rej)=>{const s=document.createElement("script");s.src=src;s.onload=res;s.onerror=()=>rej(new Error("не загрузился "+src));document.head.appendChild(s)})}
async function ttsFetch(url){try{if(window.caches&&window.isSecureContext){const c=await caches.open("kd-tts-v1");let r=await c.match(url);if(r)return r;r=await fetch(url);if(!r.ok)throw new Error("HTTP "+r.status);try{await c.put(url,r.clone())}catch(e){}return r}}catch(e){if(/HTTP/.test(e.message))throw e}
 const r=await fetch(url);if(!r.ok)throw new Error("HTTP "+r.status);return r}
async function ttsReady(name){if(typeof ort==="undefined")await ttsScript(TTS.ort+"ort.min.js");if(typeof createPiperPhonemize==="undefined")await ttsScript(TTS.phon+".js");
 ort.env.wasm.wasmPaths=TTS.ort;ort.env.wasm.numThreads=1;
 if(!TTS.v[name])TTS.v[name]=(async()=>{const path=name==="dmitri"?"dmitri/medium/ru_RU-dmitri-medium":"irina/medium/ru_RU-irina-medium";
  const cfg=await (await ttsFetch(TTS.model+path+".onnx.json")).json(),buf=await (await ttsFetch(TTS.model+path+".onnx")).arrayBuffer();
  return {cfg,sess:await ort.InferenceSession.create(buf,{executionProviders:["wasm"]})}})().catch(e=>{delete TTS.v[name];throw e});
 return TTS.v[name]}
function ttsIds(text,lang){return new Promise((res,rej)=>{let done=false;createPiperPhonemize({print:l=>{if(done)return;try{const ids=JSON.parse(l).phoneme_ids;done=true;res(ids)}catch(e){}},printErr:()=>{},
  locateFile:f=>f.endsWith(".wasm")?TTS.phon+".wasm":f.endsWith(".data")?TTS.phon+".data":f}).then(m=>{m.callMain(["-l",lang,"--input",JSON.stringify([{text}]),"--espeak_data","/espeak-ng-data"]);
  setTimeout(()=>{if(!done)rej(new Error("фонемизатор не ответил"))},20000)}).catch(rej)})}
function ttsPrep(text){for(const [a,b] of Object.entries(typeof PRON==="object"?PRON:{}))text=text.split(a).join(b);
 return text.replace(/\s+/g," ").split(/(?<=[.!?…])\s+/).map(s=>s.trim()).filter(Boolean)}
async function ttsSynth(text,name){const v=await ttsReady(name),inf=v.cfg.inference,sr=v.cfg.audio.sample_rate,parts=[];
 for(const s of ttsPrep(text)){const ids=await ttsIds(s,v.cfg.espeak.voice);if(!ids||!ids.length)continue;
  const feeds={input:new ort.Tensor("int64",BigInt64Array.from(ids,x=>BigInt(x)),[1,ids.length]),input_lengths:new ort.Tensor("int64",BigInt64Array.from([BigInt(ids.length)]),[1]),
   scales:new ort.Tensor("float32",Float32Array.from([inf.noise_scale,inf.length_scale*1.06,inf.noise_w]),[3])};
  if((v.cfg.num_speakers|0)>1)feeds.sid=new ort.Tensor("int64",BigInt64Array.from([0n]),[1]);
  const out=await v.sess.run(feeds);parts.push(out.output.data,new Float32Array(Math.round(sr*.25)))}
 const n=parts.reduce((a,p)=>a+p.length,0),pcm=new Float32Array(n);let o=0,mx=1e-6;for(const p of parts){pcm.set(p,o);o+=p.length}for(const x of pcm)mx=Math.max(mx,Math.abs(x));
 for(let i=0;i<n;i++)pcm[i]=pcm[i]/mx*.9;return {pcm,sr}}
async function rmTTS(t){hush();const my=VSEQ;try{const {pcm,sr}=await ttsSynth(t,S.voiceName==="dmitri"?"dmitri":"irina");if(my!==VSEQ)return;
  const c=vctx(),b=c.createBuffer(1,pcm.length,sr);b.copyToChannel(pcm,0);const s=c.createBufferSource();s.buffer=b;s.playbackRate.value=S.rate||1;s.connect(c.destination);s.start();VSRC.push(s);
  VEND=c.currentTime+b.duration/(S.rate||1);RM.ttsOk=true}
 catch(e){console.warn("Piper в браузере недоступен:",e);if(!RM.ttsWarned){RM.ttsWarned=true;toast("Голос Piper не загрузился — читает голос браузера")}sayBrowser(t)}}
async function rmTTSPrep(){toast("Загружаю голос для озвучки сообщений…");try{await ttsSynth("Голос готов.",S.voiceName==="dmitri"?"dmitri":"irina");RM.ttsOk=true;toast("Голос для сообщений готов")}
 catch(e){console.warn(e);toast("Голос Piper недоступен — сообщения прочитает голос браузера")}}
/* звук разрешается после первого касания экрана */
addEventListener("pointerdown",()=>{try{vctx()}catch(e){}},{passive:true});
addEventListener("keydown",e=>{if(e.target.tagName==="INPUT")return;if(e.code==="KeyQ"&&!e.ctrlKey&&!e.metaKey){$("qrLayer").hidden=!$("qrLayer").hidden}
 else if(e.key==="Escape"){$("qrLayer").hidden=true;if(!$("rulesLayer").hidden)rmRulesShow(false)}});
/* настройки: QR и новая комната */
(function(){const box=$("setLayer").querySelector(".fxbox"),btns=box.querySelector(".fxbtns");
 btns.insertAdjacentHTML("beforebegin",'<div class="srow"><span>Пульт с телефона</span><div class="seg"><button id="setQR">QR-код</button><button id="setRoom">Новая комната</button></div></div>');
 $("setQR").onclick=()=>{$("setLayer").hidden=true;$("qrLayer").hidden=false};
 $("setRoom").onclick=()=>{rmInit(true);toast("Создана новая комната: покажите игрокам новый QR-код")}})();
rmInit(false);
