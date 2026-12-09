
/* ===================== ПУЛЬТ НА ТЕЛЕФОНЕ ===================== */
const P={room:null,topic:null,key:null,cli:null,cid:null,pub:null,adm:false,sk:null,eph:null,ppk:null,seq:Date.now(),ast:null,lastAst:0,tab:"ctl",my:[],media:null,notify:true,custom:false,nick:"Ведущий",up:null,upQ:[],thumbs:{}};
try{P.nick=localStorage.getItem("kd_nick")||"Ведущий"}catch(e){}
const $=id=>document.getElementById(id);
const esc=s=>String(s==null?"":s).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
function show(id){document.querySelectorAll(".scr").forEach(s=>s.hidden=s.id!==id)}
function toast(t){const d=$("toast");d.textContent=t;d.classList.remove("on");void d.offsetWidth;d.classList.add("on")}
function vib(){try{navigator.vibrate&&navigator.vibrate(18)}catch(e){}}
function send(o){if(!P.cli||!P.cli.connected){toast("Нет связи, пробую переподключиться…");return false}P.cli.publish(P.topic+"/c",kdSeal(Object.assign({cid:P.cid},o),P.key));return true}

function init(){const q=new URLSearchParams(location.search);P.room=kdClean(q.get("r"),20);if(!P.room){show("sNoRoom");return}
 const k=kdRoom(P.room);P.topic=k.topic;P.key=k.key;
 try{P.cid=localStorage.getItem("kd_cid_"+P.room)||kdRid(12);localStorage.setItem("kd_cid_"+P.room,P.cid)}catch(e){P.cid=kdRid(12)}
 try{P.my=JSON.parse(localStorage.getItem("kd_my_"+P.room)||"[]")}catch(e){}
 const L=kdBrokerList(),bi=Math.min(L.length-1,Math.max(0,+q.get("b")||0)),[u,o]=L[bi];
 P.cli=mqtt.connect(u,Object.assign({},o,{clientId:"kdc_"+kdRid(10),reconnectPeriod:3000,connectTimeout:10000,clean:true}));
 P.cli.on("connect",()=>{net(true);P.cli.subscribe([P.topic+"/s",P.topic+"/p"]);send({t:"hello"});if(P.adm&&P.sk)adminHello()});
 P.cli.on("close",()=>net(false));P.cli.on("offline",()=>net(false));
 P.cli.on("message",(t,m)=>{const o=kdOpen(String(m),P.key);if(!o)return;if(t.endsWith("/s"))onState(o);else if(o.to===P.cid)onDirect(o)});
 try{const s=sessionStorage.getItem("kd_adm_"+P.room);if(s){P.sk=kdUb64(s);P.adm=true;show("sAdmin");renderAdmin()}}catch(e){}
 setTimeout(()=>{if(!P.pub&&!P.adm)show("sWait")},4000)}
function net(on){$("net").className=on?"on":"";$("net").title=on?"Связь есть":"Нет связи"}

/* ---------- игрок ---------- */
function onState(st){P.pub=st;if(P.adm)return;const me=st.pl&&st.pl[P.cid];
 if(me&&me[0]==="kicked"){out("Ведущий удалил вас из игры.");return}
 if(me&&me[0]==="ok"){renderPlay(me,st);return}
 if(me&&me[0]==="pending"){show("sPend");return}
 if(!st.admin){show("sWait");return}
 renderJoin(st)}
function out(t){$("outText").textContent=t;show("sOut")}
function renderJoin(st){if(!$("sJoin").hidden&&document.activeElement&&document.activeElement.closest("#sJoin"))return;
 const sel=$("jTeam"),cur=sel.value;sel.innerHTML=st.teams.map(n=>`<option>${esc(n)}</option>`).join("")+'<option value="__own">Другая команда…</option>';
 if(cur&&[...sel.options].some(o=>o.value===cur))sel.value=cur;$("jOwn").hidden=sel.value!=="__own";show("sJoin")}
$("jTeam").onchange=()=>{$("jOwn").hidden=$("jTeam").value!=="__own";if(!$("jOwn").hidden)$("jOwn").focus()};
$("jGo").onclick=()=>{const name=kdClean($("jName").value,24),team=$("jTeam").value==="__own"?kdClean($("jOwn").value,24):$("jTeam").value;
 if(!name){toast("Введите имя");$("jName").focus();return}if(!team){toast("Укажите команду");return}vib();if(send({t:"join",name,team}))show("sPend")};
function renderPlay(me,st){show("sPlay");$("pName").textContent=me[2];$("pTeam").textContent=me[3]?"«"+me[3]+"»":"";
 $("pMuted").hidden=!me[1];document.querySelectorAll("#rxGrid button,#mSend,#mText").forEach(b=>b.disabled=!!me[1]);
 const t=st.teams[st.turn];$("pNow").textContent=st.q?`Сейчас: ${st.q.th} · ${st.q.v} баллов`:(t?`Ход команды «${t}»`:"");renderMy();
 const ch=st.chat||[];$("chatCard").hidden=!ch.length;$("chatFeed").innerHTML=ch.slice().reverse().map(([n,tm,tx,a])=>`<li class="${a?"adm":""}"><b>${esc(n)}</b>${a?"<i>ведущий</i>":tm?`<span>«${esc(tm)}»</span>`:""}<p>${esc(tx)}</p></li>`).join("")}
function renderMy(){$("myMsgs").innerHTML=P.my.slice(-6).reverse().map(m=>`<li class="${m.st}"><span>${esc(m.text)}</span><em>${m.st==="ok"?"показано":m.st==="no"?"отклонено":"на проверке"}</em></li>`).join("")}
function saveMy(){try{localStorage.setItem("kd_my_"+P.room,JSON.stringify(P.my.slice(-20)))}catch(e){}}
$("rxGrid").innerHTML=KD.reacts.map(e=>`<button data-e="${e}">${e}</button>`).join("");
let lastRx=0;$("rxGrid").onclick=e=>{const b=e.target.closest("button");if(!b||b.disabled)return;const now=Date.now();if(now-lastRx<1000){toast("Не так часто 🙂");return}
 lastRx=now;vib();if(send({t:"react",e:b.dataset.e})){b.classList.remove("pop");void b.offsetWidth;b.classList.add("pop")}};
$("mSend").onclick=()=>{const text=kdClean($("mText").value,160);if(!text)return;if(send({t:"msg",text})){$("mText").value="";$("mCount").textContent="0/160"}};
$("mText").oninput=()=>{$("mCount").textContent=$("mText").value.length+"/160"};
function onDirect(o){switch(o.t){
 case "wait":toast("Вход откроется, когда ведущий войдёт в пульт");show("sWait");break;
 case "joined":if(o.st==="pending")show("sPend");break;
 case "rejected":out("Ведущий отклонил заявку. Можно попробовать ещё раз с другим именем.");setTimeout(()=>{if(P.pub&&!P.adm)renderJoin(P.pub)},5000);break;
 case "kicked":out("Ведущий удалил вас из игры.");break;
 case "muted":toast(o.on?"Ведущий выключил вам реакции и сообщения":"Мут снят — можно писать");break;
 case "renamed":toast("Ведущий изменил ваше имя: "+o.name);break;
 case "teamSet":toast("Ведущий перевёл вас в команду «"+o.team+"»");break;
 case "slow":toast("Подождите несколько секунд перед следующим сообщением");break;
 case "msgQ":P.my.push({id:o.id,text:o.text,st:"q"});saveMy();renderMy();toast("Сообщение отправлено ведущему на проверку");break;
 case "msgOk":case "msgNo":{const m=P.my.find(x=>x.id===o.id);if(m){m.st=o.t==="msgOk"?"ok":"no";saveMy();renderMy()}toast(o.t==="msgOk"?"Ваше сообщение на экране!":"Ведущий не пропустил сообщение");break}
 case "adminOk":P.ppk=kdUb64(o.ppk);P.lastAst=Date.now();toast("Вы вошли как ведущий");cmd("admName",{name:P.nick},true);break;
 case "adminNo":toast("Презентация не приняла вход ведущего");break;
 case "a":if(P.adm&&P.ppk&&P.eph){const s=kdUnbox(o,P.ppk,P.eph.secretKey);if(s&&s.k==="ast"){P.ast=s;P.lastAst=Date.now();renderAdmin()}else if(s)upMsg(s)}break}}

/* ---------- вход ведущего ---------- */
$("admBtn").onclick=()=>{if(P.adm){adminLogout();return}$("pwd").hidden=false;$("pwIn").value="";setTimeout(()=>$("pwIn").focus(),50)};
$("pwCancel").onclick=()=>$("pwd").hidden=true;
$("pwIn").onkeydown=e=>{if(e.key==="Enter")$("pwGo").click()};
$("pwGo").onclick=async()=>{const pw=$("pwIn").value.normalize("NFKC").trim();if(!pw)return;$("pwGo").disabled=true;$("pwErr").textContent="Проверяю…";
 try{if(!(window.crypto&&crypto.subtle))throw new Error("Браузер не поддерживает шифрование");
  const base=await crypto.subtle.importKey("raw",KDenc.encode(pw),"PBKDF2",false,["deriveBits"]);
  const bits=await crypto.subtle.deriveBits({name:"PBKDF2",salt:KDenc.encode(KD.salt),iterations:KD.iter,hash:"SHA-256"},base,256);
  const kp=nacl.sign.keyPair.fromSeed(new Uint8Array(bits));if(kdB64(kp.publicKey)!==KD.adminPub)throw new Error("Неверный пароль");
  P.sk=kp.secretKey;P.adm=true;try{sessionStorage.setItem("kd_adm_"+P.room,kdB64(P.sk))}catch(e){}
  $("pwd").hidden=true;$("pwErr").textContent="";adminHello();show("sAdmin");renderAdmin()}
 catch(e){$("pwErr").textContent=e.message||"Ошибка"}finally{$("pwGo").disabled=false}};
function adminHello(){P.eph=nacl.box.keyPair();P.ppk=null;const ts=Date.now(),epk=kdB64(P.eph.publicKey);
 send({t:"adminHello",epk,ts,sig:kdB64(nacl.sign.detached(KDenc.encode(P.room+"|"+P.cid+"|"+epk+"|"+ts),P.sk))})}
function adminLogout(){if(!confirm("Выйти из режима ведущего?"))return;P.adm=false;P.sk=null;P.ppk=null;P.ast=null;try{sessionStorage.removeItem("kd_adm_"+P.room)}catch(e){}if(P.pub)onState(P.pub);else show("sWait")}
function cmd(c,x,quiet){if(!P.ppk||!P.eph){if(!quiet)toast("Нет связи с презентацией");return false}P.seq++;send(Object.assign({t:"a"},kdBox(Object.assign({c,seq:P.seq},x||{}),P.ppk,P.eph.secretKey)));if(!quiet)vib();return true}
setInterval(()=>{if(!P.adm||!P.sk)return;if(P.ppk)cmd("ping");if(Date.now()-P.lastAst>15000&&P.cli&&P.cli.connected)adminHello()},8000);

/* ---------- панель ведущего ---------- */
const SCR={intro:"Заставка",board:"Табло",results:"Итоги"};
document.querySelectorAll("#tabs button").forEach(b=>b.onclick=()=>{P.tab=b.dataset.t;renderAdmin()});
function btn(c,label,x,cls){return `<button class="${cls||""}" data-c="${c}" data-x='${esc(JSON.stringify(x||{}))}'>${label}</button>`}
$("sAdmin").addEventListener("click",e=>{const b=e.target.closest("button[data-c]");if(!b)return;const c=b.dataset.c;let x={};try{x=JSON.parse(b.dataset.x||"{}")}catch(er){}
 if(c==="_medload")return;
 if(c==="_nick"){const n=prompt("Ваш ник на экране (подпись в чате и на доске):",P.nick);if(n==null)return;P.nick=kdClean(n,24)||"Ведущий";try{localStorage.setItem("kd_nick",P.nick)}catch(er){}cmd("admName",{name:P.nick});renderAdmin(true);toast("Ник: "+P.nick);return}
 if(c==="_chat"){const t=kdClean($("cText").value,200);if(!t){toast("Напишите сообщение");return}if(cmd("chat",{text:t})){$("cText").value="";toast("Отправлено в чат")}return}
 if(c==="_pick"){$("upFile").click();return}
 if(c==="_upCancel"){upCancel("Отменено");return}
 if(b.dataset.confirm&&!confirm(b.dataset.confirm))return;
 if(c==="_rename"){const n=prompt("Новое имя игрока:",x.name||"");if(n!=null)cmd("rename",{id:x.id,name:n});return}
 if(c==="_team"){const n=prompt("Команда игрока:",x.team||"");if(n!=null)cmd("team",{id:x.id,team:n});return}
 if(c==="_teamName"){const n=prompt("Название команды на табло:",x.name||"");if(n!=null)cmd("teamName",{k:x.k,name:n});return}
 if(c==="_award"){const v=+$("cv").value||0;if(!v){toast("Введите количество баллов");return}cmd("award",{k:x.k,v:x.s*v});return}
 if(["board","say","notice"].includes(c)){const t=$("bText").value.trim();if(!t){toast("Напишите текст");return}x.text=t;if(c==="say")x.show=$("bShow").checked}
 if(c==="_url"){const u=$("mUrl").value.trim();if(!/^https:\/\//.test(u)){toast("Нужна ссылка https://…");return}cmd(x.k,{url:u,mode:x.mode});return}
 if(["mute","muteAll","kick"].includes(c))x.notify=$("nNotify").checked;
 cmd(c,x)});
function renderAdmin(force){document.querySelectorAll("#tabs button").forEach(b=>b.classList.toggle("on",b.dataset.t===P.tab));const a=P.ast,box=$("aBody");
 const pend=a?Object.values(a.pl).filter(p=>p.st==="pending").length:0,mq=a?a.msgs.filter(m=>m.st==="q").length:0;
 $("bdgP").textContent=pend||"";$("bdgM").textContent=mq||"";
 if(!a){box.innerHTML='<p class="muted">Связываюсь с презентацией… Презентация должна быть открыта и подключена к интернету.</p>';return}
 if(!force&&document.activeElement&&box.contains(document.activeElement)&&/INPUT|TEXTAREA/.test(document.activeElement.tagName))return;
 box.innerHTML=({ctl:tabCtl,pl:tabPl,msg:tabMsg,brd:tabBrd,med:tabMed})[P.tab](a)}
function tabCtl(a){const q=a.q,v=q?q.v:0;let h=`<div class="stat">Экран: <b>${SCR[a.scr]||a.scr}</b>${a.cat?" · кот в мешке":""}${a.fin?" · финал":""}</div>`;
 if(a.cat)h+=`<div class="row">${btn("catGo","🐈 Показать вопрос кота",0,"big")}</div>`;
 if(a.fin)h+=`<div class="row">${btn("finalGo","Показать вопрос на 1000",0,"big")}</div>`;
 if(q){h+=`<div class="qcard"><div class="eb">${esc(q.eb)}</div><div class="qq">${esc(q.q)}</div><div class="ans"><span>Ответ</span>${esc(q.a)}${q.n?`<small>${esc(q.n)}</small>`:""}</div></div>
  <div class="row">${q.shown?"":btn("reveal","Показать ответ",0,"pri")}${btn("close","Закрыть",0)}${q.undo?btn("undoQ","Вернуть на табло",0):""}${q.next?btn("next",esc(q.nextLbl),0,"pri"):""}</div>
  <div class="row">${btn("readQ","🔊 Вопрос")}${btn("readA","🔊 Ответ")}${a.timer.on?btn("timer",(a.timer.run?"⏸ ":"▶ ")+"Таймер "+a.timer.left+" с"):""}</div>`}
 h+=`<h4>Счёт${q?` · ${q.step?"+":""}${v} баллов`:""}</h4><div class="teams">`+a.teams.map((t,k)=>`<div class="tm${k===a.turn?" turn":""}${q&&q.step&&a.fw===k?" locked":""}"><b>${esc(t.name)}</b><em>${t.score}</em>
  ${q?btn("award","+"+v,{k,v},"plus")+btn("award",q.step?"✗":"−"+v,{k,v:q.step?0:-v},"minus"):""}<button data-c="_teamName" data-x='${esc(JSON.stringify({k,name:t.name}))}' class="ic">✏</button></div>`).join("")+
  `</div><div class="row"><input id="cv" type="number" inputmode="numeric" placeholder="баллы" title="Свои баллы: введите число и нажмите + К1, − К2 и т.д.">${a.teams.map((t,k)=>btn("_award","+ К"+(k+1),{k,s:1},"sm")+btn("_award","− К"+(k+1),{k,s:-1},"sm")).join("")}</div>`;
 h+=`<h4>Ход: ${esc((a.teams[a.turn]||{}).name||"")}</h4><div class="row">${btn("turn","◀",{d:-1})}${btn("turn","▶",{d:1})}${btn("lots","🎲 Жребий")}${btn("turn","Пропуск",{d:1})}${btn("undo","↶ Отменить начисление")}${btn("auto",a.auto?"Авто ✓":"Вручную",{on:!a.auto})}</div>`;
 if(a.scr==="board"&&!q&&!a.cat&&!a.fin){h+=`<h4>Табло</h4><div class="grid">`+a.themes.map((th,ti)=>`<div class="th">${esc(th)}</div>`+a.values.map((val,i)=>{const pl=a.played.includes(ti+"-"+i);return `<button data-c="open" data-x='{"ti":${ti},"i":${i}}' ${pl?"disabled":""}>${val}</button>`}).join("")).join("")+`</div>`;
  if(!a.finalPlayed)h+=`<div class="row">${btn("final","★ Вопрос на 1000",0,"big")}</div>`}
 h+=`<h4>Экран и звук</h4><div class="row">${a.scr==="intro"?btn("start","▶ Начать игру",0,"pri"):""}${a.scr!=="board"?btn("toBoard","Табло"):""}${btn("results","Итоги")}${btn("home","На старт")}
  ${a.rules?btn("rulesClose","Скрыть правила"):btn("rules","📜 Правила + озвучка")}${a.qr?btn("qr","Скрыть QR",{on:false}):btn("qr","QR на экран",{on:true})}
  ${btn("voice",a.voice?"Озвучка ✓":"Озвучка выкл",{on:!a.voice})}${btn("voiceName",a.vn==="dmitri"?"Голос: Дмитрий":"Голос: Ирина",{v:a.vn==="dmitri"?"irina":"dmitri"})}${btn("hush","🔇 Тишина")}</div>
  <div class="row"><button data-c="newGame" data-confirm="Начать новую игру? Счёт обнулится." class="warn">Новая игра</button></div>`;
 return h}
function tabPl(a){const L=Object.entries(a.pl),pend=L.filter(([,p])=>p.st==="pending"),ok=L.filter(([,p])=>p.st==="ok"),kk=L.filter(([,p])=>p.st==="kicked");
 let h=`<label class="chk"><input type="checkbox" id="nNotify" ${P.notify?"checked":""} onchange="P.notify=this.checked"> Оповещать на экране о муте и удалении</label>
  <div class="row">${btn("muteAll","🔇 Мут всем",{on:true},"warn")}${btn("muteAll","🔊 Снять мут со всех",{on:false})}</div>`;
 h+=`<h4>Заявки (${pend.length})</h4>`+(pend.length?pend.map(([id,p])=>`<div class="pl"><b>${esc(p.name)}</b><span>${esc(p.team)}</span>${btn("approve","✓ Принять",{id},"pri")}${btn("reject","✗",{id})}</div>`).join(""):'<p class="muted">Новых заявок нет</p>');
 h+=`<h4>В игре (${ok.length})</h4>`+(ok.length?ok.map(([id,p])=>`<div class="pl${p.m?" mute":""}"><b>${esc(p.name)}</b><span>${esc(p.team)}</span>
  ${btn("mute",p.m?"🔊":"🔇",{id,on:!p.m})}<button data-c="_rename" data-x='${esc(JSON.stringify({id,name:p.name}))}'>✏</button><button data-c="_team" data-x='${esc(JSON.stringify({id,team:p.team}))}'>👥</button>
  <button data-c="kick" data-x='${esc(JSON.stringify({id}))}' data-confirm="Удалить «${esc(p.name)}» из игры?" class="warn">⛔</button></div>`).join(""):'<p class="muted">Пока никого</p>');
 if(kk.length)h+=`<h4>Удалены</h4>`+kk.map(([id,p])=>`<div class="pl kicked"><b>${esc(p.name)}</b><span>${esc(p.team)}</span>${btn("forget","Разрешить вернуться",{id})}</div>`).join("");
 return h}
function tabMsg(a){const q=a.msgs.filter(m=>m.st==="q"),old=a.msgs.filter(m=>m.st!=="q").reverse();
 return `<div class="nick">Ваш ник: <b>${esc(a.me||P.nick)}</b><button data-c="_nick" class="sm">✏ Изменить</button></div>
 <h4>Написать в чат</h4><div class="mrow"><textarea id="cText" maxlength="200" placeholder="Сообщение появится на экране сразу, с вашим ником"></textarea></div>
 <div class="row">${btn("_chat","➤ Отправить в чат",0,"pri")}</div>
 <h4>На проверке (${q.length})</h4>`+(q.length?q.map(m=>`<div class="msg"><div><b>${esc(m.name)}</b> <span>${esc(m.team)}</span></div><p>${esc(m.text)}</p><div class="row">${btn("msgOk","✓ Показать на экране",{mid:m.id},"pri")}${btn("msgNo","✗ Отклонить",{mid:m.id})}</div></div>`).join(""):'<p class="muted">Новых сообщений нет</p>')+
  (old.length?`<h4>Недавние</h4>`+old.map(m=>`<div class="msg old ${m.st}"><b>${esc(m.name)}:</b> ${esc(m.text)} <em>${m.st==="adm"?"★ ведущий":m.st==="ok"?"показано":"отклонено"}</em></div>`).join(""):"")}
function tabBrd(a){return `<h4>Написать на экран</h4><textarea id="bText" maxlength="300" placeholder="Текст для экрана или для озвучки"></textarea>
 <div class="row">${btn("board","📝 На доску",0,"pri")}${btn("boardHide","Убрать с доски")}</div>
 <label class="chk"><input type="checkbox" id="bShow" checked> показывать текст на доске при озвучке</label>
 <div class="row">${btn("say","🔊 Озвучить нашим голосом",0,"pri")}${btn("notice","📣 Оповещение")}${btn("ttsPrep",a.tts?"Голос готов ✓":"Подготовить голос")}</div>
 <div class="row">${btn("readMsgs",a.readMsgs?"Читать одобренные сообщения: да":"Читать одобренные сообщения: нет",{on:!a.readMsgs})}</div>
 <p class="muted">На доске сейчас: ${a.board?"«"+esc(a.board)+"»":"ничего"}. Озвучка идёт голосом ${a.vn==="dmitri"?"Дмитрия":"Ирины"}; первая загрузка голоса занимает до минуты, без интернета прочитает голос браузера.</p>`}
function tabMed(a){let h=`<div class="row">${btn("soundStop","■ Стоп звук")}${btn("photoHide","Скрыть фото")}</div>
 <h4>С телефона</h4><div class="row">${btn("_pick","📤 Загрузить фото или звук",0,"big")}</div>
 <label class="chk"><input type="checkbox" id="upShow" ${P.upShow!==false?"checked":""} onchange="P.upShow=this.checked"> сразу показать фото / включить звук</label>
 ${P.up?`<div class="upb"><span>${esc(P.up.name)} — ${Math.round(100*P.up.acked.size/P.up.n)}%${P.upQ.length?` · ещё ${P.upQ.length}`:""}</span><i style="width:${(100*P.up.acked.size/P.up.n).toFixed(1)}%"></i></div>${btn("_upCancel","Отменить")}`:""}
 <p class="muted">Фото уменьшаются до 1920 px, звук — до 12 МБ. Файлы хранятся в браузере презентации и остаются после перезагрузки.</p>`;
 const lib=a.lib||[],li=lib.filter(x=>x.kind==="img"),ls=lib.filter(x=>x.kind==="snd");
 if(ls.length)h+=`<h4>Загруженные звуки (${ls.length})</h4>`+ls.map(f=>`<div class="mf"><span>🎵 ${esc(f.name)} <small>${kb(f.size)}</small></span><span class="row">${btn("sound","▶",{lib:f.id})}<button data-c="libDel" data-x='${esc(JSON.stringify({lib:f.id}))}' data-confirm="Удалить «${esc(f.name)}»?" class="warn">🗑</button></span></div>`).join("");
 if(li.length)h+=`<h4>Загруженные фото (${li.length})</h4><div class="imgs">`+li.map(f=>`<div class="im">${P.thumbs[f.id]?`<img src="${P.thumbs[f.id]}" alt="">`:`<div class="noth">🖼</div>`}<span>${esc(f.name)}</span><div class="row">${btn("photo","Окно",{lib:f.id,mode:"pop"})}${btn("photo","Весь экран",{lib:f.id,mode:"full"})}<button data-c="libDel" data-x='${esc(JSON.stringify({lib:f.id}))}' data-confirm="Удалить «${esc(f.name)}»?" class="warn">🗑</button></div></div>`).join("")+`</div>`;
 h+=`<h4>С GitHub</h4><div class="row">${btn("_medload","⟳ Обновить список с GitHub")}</div>`;
 const M=P.media;if(!M)h+='<p class="muted">Нажмите «Обновить список», чтобы загрузить файлы из папки media игры на GitHub.</p>';
 else if(M.err)h+=`<p class="muted">${esc(M.err)}</p>`;
 else{h+=`<h4>Звуки (${M.snd.length})</h4>`+(M.snd.map(f=>`<div class="mf"><span>🎵 ${esc(f.name)}</span>${btn("sound","▶",{url:f.url})}</div>`).join("")||'<p class="muted">Нет mp3-файлов</p>');
  h+=`<h4>Фото (${M.img.length})</h4><div class="imgs">`+M.img.map(f=>`<div class="im"><img src="${esc(f.url)}" alt="" loading="lazy"><span>${esc(f.name)}</span><div class="row">${btn("photo","Окно",{url:f.url,mode:"pop"})}${btn("photo","Весь экран",{url:f.url,mode:"full"})}</div></div>`).join("")+`</div>`}
 h+=`<h4>Своя ссылка</h4><input id="mUrl" placeholder="https://…mp3 или картинка"><div class="row">${btn("_url","▶ Звук",{k:"sound"})}${btn("_url","🖼 Окно",{k:"photo",mode:"pop"})}${btn("_url","⛶ Весь экран",{k:"photo",mode:"full"})}</div>
  ${a.photo?`<p class="muted">Сейчас на экране фото (${a.photo.mode==="full"?"весь экран":"окно"}).</p>`:""}`;return h}
async function loadMedia(){P.media={snd:[],img:[],err:"Загружаю…"};renderAdmin();
 try{const r=await fetch(KD.media.api,{headers:{Accept:"application/vnd.github+json"}});if(!r.ok)throw new Error("GitHub ответил "+r.status);const L=await r.json();
  const f=L.filter(x=>x.type==="file").map(x=>({name:x.name,url:x.download_url||KD.media.site+encodeURIComponent(x.name)}));
  P.media={snd:f.filter(x=>/\.(mp3|m4a|ogg|wav)$/i.test(x.name)),img:f.filter(x=>/\.(jpe?g|png|webp|gif)$/i.test(x.name))}}
 catch(e){P.media={snd:[],img:[],err:"Не удалось получить список с GitHub ("+e.message+"). Можно вставить ссылку вручную."}}renderAdmin()}
$("sAdmin").addEventListener("click",e=>{if(e.target.closest('[data-c="_medload"]'))loadMedia()},true);
/* ---------- загрузка файлов с телефона на презентацию ---------- */
function kb(n){return n>=1e6?(n/1e6).toFixed(1)+" МБ":Math.max(1,Math.round(n/1e3))+" КБ"}
const UP={chunk:16000,win:6,maxImg:4e6,maxSnd:12e6};
$("upFile").onchange=async e=>{const fs=[...e.target.files];e.target.value="";for(const f of fs){try{P.upQ.push(await upPrepare(f))}catch(er){toast(er.message)}}upNext()};
async function upPrepare(f){const t=f.type||"",name=kdClean(f.name,60).replace(/\.[^.]+$/,"")||"файл";
 if(/^image\//.test(t)){if(t==="image/gif"&&f.size<=UP.maxImg)return {kind:"img",mime:t,name,bytes:new Uint8Array(await f.arrayBuffer()),thumb:URL.createObjectURL(f)};
  const img=await new Promise((res,rej)=>{const i=new Image();i.onload=()=>res(i);i.onerror=()=>rej(new Error("Не удалось открыть картинку «"+name+"»"));i.src=URL.createObjectURL(f)});
  const k=Math.min(1,1920/Math.max(img.naturalWidth,img.naturalHeight)),c=document.createElement("canvas");c.width=Math.round(img.naturalWidth*k);c.height=Math.round(img.naturalHeight*k);
  const x=c.getContext("2d");x.fillStyle="#fff";x.fillRect(0,0,c.width,c.height);x.drawImage(img,0,0,c.width,c.height);
  let q=.86,blob;do{blob=await new Promise(r=>c.toBlob(r,"image/jpeg",q));q-=.12}while(blob&&blob.size>UP.maxImg&&q>.3);
  if(!blob||blob.size>UP.maxImg)throw new Error("Картинка «"+name+"» слишком большая");return {kind:"img",mime:"image/jpeg",name,bytes:new Uint8Array(await blob.arrayBuffer()),thumb:img.src}}
 if(/^audio\//.test(t)||/\.(mp3|m4a|ogg|wav|aac)$/i.test(f.name)){if(f.size>UP.maxSnd)throw new Error("Звук «"+name+"» больше 12 МБ");
  const mime=/^audio\//.test(t)?(t==="audio/mp3"?"audio/mpeg":t):({mp3:"audio/mpeg",m4a:"audio/mp4",ogg:"audio/ogg",wav:"audio/wav",aac:"audio/aac"})[f.name.split(".").pop().toLowerCase()];
  return {kind:"snd",mime,name,bytes:new Uint8Array(await f.arrayBuffer())}}
 throw new Error("«"+f.name+"»: можно только фото и звуки")}
function upNext(){if(P.up||!P.upQ.length){renderAdmin();return}const f=P.upQ.shift(),n=Math.ceil(f.bytes.length/UP.chunk);
 P.up=Object.assign(f,{id:kdRid(10),n,acked:new Set(),fly:new Map(),next:0,started:false,tries:{}});
 if(!cmd("upStart",{id:P.up.id,name:f.name,kind:f.kind,mime:f.mime,size:f.bytes.length,n,show:P.upShow!==false},true)){upCancel("Нет связи с презентацией");return}
 P.up.t0=Date.now();renderAdmin()}
function upSend(i){const u=P.up;u.fly.set(i,Date.now());u.tries[i]=(u.tries[i]||0)+1;cmd("upChunk",{id:u.id,i,d:kdB64(u.bytes.subarray(i*UP.chunk,(i+1)*UP.chunk))},true)}
function upPump(){const u=P.up;if(!u||!u.started)return;while(u.fly.size<UP.win&&u.next<u.n){if(!u.acked.has(u.next))upSend(u.next);u.next++}
 if(u.acked.size===u.n&&!u.ended){u.ended=true;cmd("upEnd",{id:u.id},true)}}
function upMsg(s){const u=P.up;if(!u||s.id!==u.id)return;
 if(s.k==="upAck"){if(s.i===-1){u.started=true;upPump();return}u.fly.delete(s.i);if(!u.acked.has(s.i)){u.acked.add(s.i);if(u.acked.size%5===0||u.acked.size===u.n)renderAdmin(true)}upPump()}
 else if(s.k==="upDone"){if(u.thumb)P.thumbs[u.id]=u.thumb;toast("✓ Загружено: "+u.name);P.up=null;upNext()}
 else if(s.k==="upErr")upCancel(s.msg||"Ошибка загрузки")}
function upCancel(msg){if(msg)toast(msg);P.up=null;P.upQ.length=0;renderAdmin(true)}
setInterval(()=>{const u=P.up;if(!u)return;const now=Date.now();
 if(!u.started){if(now-u.t0>8000){u.t0=now;u.st=(u.st||0)+1;if(u.st>3)return upCancel("Презентация не отвечает");cmd("upStart",{id:u.id,name:u.name,kind:u.kind,mime:u.mime,size:u.bytes.length,n:u.n,show:P.upShow!==false},true)}return}
 for(const [i,t] of u.fly)if(now-t>4000){if(u.tries[i]>6)return upCancel("Связь прерывается — попробуйте ещё раз");upSend(i)}
 if(u.ended&&now-(u.endT||(u.endT=now))>5000){u.endT=now;cmd("upEnd",{id:u.id},true)}},1000);
init();
