
/* ===================== ГОЛОСА, НАСТРОЙКИ, ЖРЕБИЙ, ОТМЕНА, ГОРЯЧИЕ КЛАВИШИ ===================== */
function fx(){if(S.voiceName==null)S.voiceName="irina";if(S.rate==null)S.rate=1;if(S.readAns==null)S.readAns=true;if(S.annTurn==null)S.annTurn=true;
 if(S.tick==null)S.tick=true;if(S.timeMode==null)S.timeMode="std";if(!Array.isArray(S.hist))S.hist=[]}
fx();
const VOICE_A=Object.assign({},VOICE);
const HAS_V2=typeof VOICE2!=="undefined"&&Object.keys(VOICE2).length>0;
function applyVoice(){fx();const src=(S.voiceName==="dmitri"&&HAS_V2)?VOICE2:VOICE_A;
 Object.keys(VOICE).forEach(k=>delete VOICE[k]);Object.assign(VOICE,src);Object.keys(VBUF).forEach(k=>delete VBUF[k])}
applyVoice();
const VK=k=>"w:vph:"+k;
let VEND=0;
playKeys=async function(keys,gaps){hush();const my=++VSEQ;try{const c=vctx();const bufs=[];for(const k of keys){if(k&&VOICE[k])bufs.push(await vbuf(k))}if(my!==VSEQ||!bufs.length)return;
 const R=S.rate||1;let t=c.currentTime+.05;bufs.forEach((b,i)=>{const s=c.createBufferSource();s.buffer=b;s.playbackRate.value=R;s.connect(c.destination);s.start(t);VSRC.push(s);t+=b.duration/R+((gaps&&gaps[i])||.05)});VEND=t}catch(e){}};
sayBrowser=function(t){try{if(!window.speechSynthesis)return;speechSynthesis.cancel();const u=new SpeechSynthesisUtterance(vnorm(t));u.lang="ru-RU";if(RU)u.voice=RU;u.rate=.95*(S.rate||1);speechSynthesis.speak(u)}catch(e){}};
function afterSpeech(fn,pad=220){let ms=0;try{if(VCTX)ms=Math.max(0,(VEND-VCTX.currentTime)*1000)}catch(e){}setTimeout(fn,ms+pad)}
function nameKey(k){const t=S.teams[k];if(!t)return null;const nk="w:name:"+String(t.name).trim().toLowerCase();return VOICE[nk]?nk:(VOICE["w:team"+(k+1)]?"w:team"+(k+1):null)}
sayScore=function(k,v,score){if(!S.voice)return;const a=numKeys(Math.abs(v)),b=numKeys(Math.abs(score)),nk=nameKey(k);
 if(!a||!b||!nk)return sayBrowser(`${S.teams[k].name}: ${v>0?"плюс":"минус"} ${Math.abs(v)}. Счёт: ${score}.`);
 const keys=[nk,v>0?"w:плюс":"w:минус",...a,"w:счёт",...(score<0?["w:минус"]:[]),...b];playKeys(keys,keys.map((x,i)=>i===0?.28:(i===a.length+1?.4:.04)))};
function toast(msg){const d=document.createElement("div");d.className="toast";d.textContent=msg;stage.appendChild(d);setTimeout(()=>d.remove(),2600)}

/* озвучка ответа при показе */
const _reveal=revealAnswer;revealAnswer=function(){const was=$("ansCard").classList.contains("show");_reveal();
 if(!was&&$("ansCard").classList.contains("show")&&Q&&S.voice&&S.readAns){const a=Q.a;setTimeout(()=>{if(Q&&Q.a===a)say("Правильный ответ. "+a)},380)}};
$("showAns").onclick=revealAnswer;

/* время на вопрос из настроек */
const _oq=openQuestion;openQuestion=function(o){fx();if(o&&o.time>0&&S.timeMode!=="std")o.time=S.timeMode==="off"?0:+S.timeMode;_oq(o)};

/* объявление хода */
let LOTS=false;
const _setTurn=setTurn;setTurn=function(k,anim){_setTurn(k,anim);
 if(anim&&!LOTS&&S.voice&&S.annTurn&&!$("qlayer").classList.contains("open"))afterSpeech(()=>{if(!$("qlayer").classList.contains("open")){const nk=nameKey(S.turn);if(nk)playKeys([VK("turn"),nk],[.25])}})};

/* жребий: кто ходит первым */
function drawLots(){if(LOTS||S.teams.length<2)return;LOTS=true;hush();const n=S.teams.length,win=Math.floor(Math.random()*n);
 const total=n*3+((win-S.turn+n)%n);let s=0,k=S.turn;
 (function step(){k=(k+1)%n;S.turn=k;renderTurn(false);tone([[520+s*18,.06,0]]);s++;
  if(s<total)setTimeout(step,55+s*s*1.4);
  else{setTurn(k,true);LOTS=false;const card=document.querySelectorAll("#scores .team")[k];if(card){const o=originOf(card);burst(o[0],o[1]-30,40)}
   tone(SND.reveal);toast("Жребий: первой ходит «"+S.teams[k].name+"»");if(S.voice){const nk=nameKey(k);if(nk)playKeys([VK("lots"),nk],[.3])}}})()}

/* отмена последнего начисления */
const _awardF=award;award=function(k,v,btn){fx();const t=S.teams[k];if(!t)return;const prev={k,score:t.score,ok:t.ok|0,bad:t.bad|0,log:S.log.length,fw:S.finalWinner};
 _awardF(k,v,btn);if(t.score!==prev.score||(t.ok|0)!==prev.ok||(t.bad|0)!==prev.bad){S.hist.push(prev);if(S.hist.length>80)S.hist.shift();save()}
 if(Q&&Q.id==="final"&&!Q.step&&v>0&&S.finalWinner===k&&S.voice)afterSpeech(()=>playKeys([VK("plus")]),300)};
function undoAward(){fx();const h=S.hist.pop();if(!h){toast("Отменять нечего");return}const t=S.teams[h.k];if(t){t.score=h.score;t.ok=h.ok;t.bad=h.bad}
 S.log.length=Math.min(S.log.length,h.log);S.finalWinner=h.fw;save();tone(SND.minus);if(Q)renderQScore();renderScores();
 toast("Отменено последнее начисление: «"+(t?t.name:"")+"»");if(S.voice)playKeys([VK("undo")])}

/* кнопки на панели хода */
(function(){const ctl=document.querySelector("#turnBox .tb-ctl");if(!ctl)return;
 ctl.insertAdjacentHTML("beforeend",'<button id="tbLots" title="Жребий: случайно выбрать, кто ходит (L)">🎲</button><button id="tbUndo" title="Отменить последнее начисление баллов (U или Ctrl+Z)">↶</button>');
 $("tbLots").onclick=drawLots;$("tbUndo").onclick=undoAward;
 const md=$("tbMode");ctl.appendChild(md)})();

/* корона лидера, прогресс, выбор имени команды */
function updProgress(){const tot=THEMES.length*VALUES.length,pl=Object.keys(S.played).filter(id=>/^\d+-\d+$/.test(id)).length;let p=$("gameProg");
 if(!p){document.querySelector("#board .brand").insertAdjacentHTML("beforeend",'<span id="gameProg" class="prog"><i><b></b></i><em></em></span>');p=$("gameProg")}
 p.querySelector("b").style.width=(pl/tot*100).toFixed(1)+"%";p.querySelector("em").textContent=`${pl} из ${tot}`;p.title=`Сыграно вопросов: ${pl} из ${tot}`}
const _rsF=renderScores;renderScores=function(){_rsF();const sc=S.teams.map(t=>t.score),mx=Math.max(...sc),uniq=mx>0&&sc.filter(x=>x===mx).length===1;
 document.querySelectorAll("#scores .team").forEach((d,k)=>{d.classList.toggle("leader",uniq&&sc[k]===mx);
  const np=document.createElement("button");np.className="np";np.textContent="▾";np.title="Выбрать название из списка (с озвучкой)";
  np.onclick=e=>{e.stopPropagation();openNamePick(k,d)};d.querySelector(".ed").after(np)});
 updProgress()};
function closeNamePick(){const p=$("namePick");if(p)p.remove()}
function openNamePick(k,card){closeNamePick();const o=originOf(card),p=document.createElement("div");p.id="namePick";p.className="namepick paper";
 p.innerHTML=`<div class="np-h">Название команды</div><div class="np-g">${TEAM_NAMES.map(n=>`<button data-n="${n}">${n}</button>`).join("")}</div><button class="np-own">Своё название…</button>`;
 p.style.left=Math.min(1600-430,Math.max(20,o[0]-210))+"px";p.style.bottom=(900-o[1]+60)+"px";stage.appendChild(p);
 p.querySelectorAll(".np-g button").forEach(b=>b.onclick=e=>{e.stopPropagation();S.teams[k].name=b.dataset.n;save();closeNamePick();renderScores();tone(SND.plus);
  if(S.voice)playKeys(["w:name:"+b.dataset.n.toLowerCase()])});
 p.querySelector(".np-own").onclick=e=>{e.stopPropagation();closeNamePick();const i=$("team-"+k);if(i){i.focus();i.select()}};
 p.onclick=e=>e.stopPropagation()}
addEventListener("click",closeNamePick);

/* настройки */
document.querySelector("#board .tools").insertBefore(Object.assign(document.createElement("button"),{className:"btn small ghost",id:"setBtn",textContent:"Настройки",title:"Голос, скорость речи, время на вопрос (S)"}),$("resultsBtn"));
$("stage").insertAdjacentHTML("beforeend",`<div id="setLayer" class="fxlayer" hidden><div class="fxbox paper"><h3>Настройки</h3><div id="setRows"></div>
 <div class="fxbtns"><button class="btn small" id="setTest">Проверить голос</button><button class="btn small" id="setKeys">Горячие клавиши</button><button class="btn small primary" id="setClose">Готово</button></div></div></div>
 <div id="keysLayer" class="fxlayer" hidden><div class="fxbox paper"><h3>Горячие клавиши</h3><div class="keys">
 <p><kbd>Пробел</kbd>/<kbd>Enter</kbd> показать ответ</p><p><kbd>Esc</kbd> закрыть вопрос</p><p><kbd>1</kbd>…<kbd>6</kbd> плюс баллы команде</p><p><kbd>Shift</kbd>+<kbd>1</kbd>…<kbd>6</kbd> минус баллы</p>
 <p><kbd>N</kbd> следующее задание на «+»</p><p><kbd>R</kbd> прочитать вопрос ещё раз</p><p><kbd>A</kbd> прочитать ответ</p><p><kbd>←</kbd> <kbd>→</kbd> передать ход</p>
 <p><kbd>L</kbd> жребий</p><p><kbd>U</kbd> или <kbd>Ctrl</kbd>+<kbd>Z</kbd> отменить начисление</p><p><kbd>I</kbd> кто лидирует</p><p><kbd>V</kbd> озвучка вкл/выкл</p>
 <p><kbd>S</kbd> настройки</p><p><kbd>F</kbd> во весь экран</p><p><kbd>?</kbd> эта подсказка</p></div><div class="fxbtns"><button class="btn small primary" id="keysClose">Понятно</button></div></div></div>`);
function seg(label,opts,cur,on){return `<div class="srow"><span>${label}</span><div class="seg">${opts.map(([v,t])=>`<button data-v="${v}" class="${String(v)===String(cur)?"on":""}">${t}</button>`).join("")}</div></div>`}
function renderSettings(){fx();const R=$("setRows");
 R.innerHTML=seg("Озвучка",[[1,"Вкл"],[0,"Выкл"]],S.voice?1:0)+
  (HAS_V2?seg("Голос",[["irina","Ирина"],["dmitri","Дмитрий"]],S.voiceName):"")+
  seg("Скорость речи",[[.9,"0,9×"],[1,"1×"],[1.15,"1,15×"],[1.3,"1,3×"]],S.rate)+
  seg("Читать ответ вслух",[[1,"Да"],[0,"Нет"]],S.readAns?1:0)+
  seg("Объявлять ход команды",[[1,"Да"],[0,"Нет"]],S.annTurn?1:0)+
  seg("Время на вопрос",[["std","30/45 с"],["60","60 с"],["90","90 с"],["off","Без таймера"]],S.timeMode)+
  seg("Тиканье таймера (5 с)",[[1,"Да"],[0,"Нет"]],S.tick?1:0)+
  seg("Звуки",[[1,"Вкл"],[0,"Выкл"]],S.sound?1:0)+
  seg("Смена хода",[[1,"Авто"],[0,"Вручную"]],S.auto?1:0)+
  seg("Эффекты"+(S.perf==="auto"&&typeof PERF!=="undefined"&&PERF.auto?" (сейчас лёгкие)":""),[["auto","Авто"],["full","Полные"],["lite","Лёгкие"]],S.perf||"auto");
 const keys=["voice",...(HAS_V2?["voiceName"]:[]),"rate","readAns","annTurn","timeMode","tick","sound","auto","perf"];
 R.querySelectorAll(".seg").forEach((sg,i)=>sg.querySelectorAll("button").forEach(b=>b.onclick=()=>{const key=keys[i],v=b.dataset.v;
  if(key==="voice"){if((v==="1")!==!!S.voice)toggleVoice()}
  else if(key==="voiceName"){S.voiceName=v;save();applyVoice();if(S.voice)playKeys([VK(v)])}
  else if(key==="rate"){S.rate=+v;save();if(S.voice)playKeys([VK(S.voiceName)])}
  else if(key==="timeMode"){S.timeMode=v;save()}
  else if(key==="perf"){S.perf=v;if(v!=="auto")PERF.auto=false;save();perfApply()}
  else{S[key]=v==="1";save();if(key==="sound")syncSound();if(key==="auto")renderTurn()}
  tone(SND.open);renderSettings()}))}
function openSettings(){renderSettings();$("setLayer").hidden=false}
$("setBtn").onclick=openSettings;$("setClose").onclick=()=>$("setLayer").hidden=true;
$("setTest").onclick=()=>{if(!S.voice)toggleVoice();else playKeys([VK(S.voiceName)])};
$("setKeys").onclick=()=>{$("setLayer").hidden=true;$("keysLayer").hidden=false};$("keysClose").onclick=()=>$("keysLayer").hidden=true;
document.querySelectorAll(".fxlayer").forEach(l=>l.addEventListener("click",e=>{if(e.target===l)l.hidden=true}));

/* таймер: тиканье и «Время вышло» */
let lastTick=-1,upSaid=false;
setInterval(()=>{if(!Q||!T.total){upSaid=false;lastTick=-1;return}if(T.left>.4)upSaid=false;const s=Math.ceil(T.left);
 if(T.run&&S.tick&&s<=5&&s>0&&s!==lastTick){lastTick=s;tone([[s===1?988:784,.08,0,"square"]])}
 if(T.left<=0&&!upSaid){upSaid=true;lastTick=-1;toast("Время вышло!");if(S.voice)afterSpeech(()=>playKeys([VK("timeup")]),0)}},120);

/* итоги: объявление победителя и скачивание */
function sortedTeams(){return S.teams.map((t,k)=>({...t,k})).sort((a,b)=>b.score-a.score)}
const _rrF=renderResults;renderResults=function(){_rrF();const a=sortedTeams();
 if(!$("dlRes")){const b=document.createElement("button");b.className="btn ghost";b.id="dlRes";b.textContent="Скачать итоги";b.onclick=downloadResults;document.querySelector("#results .actions").appendChild(b)}
 if(S.voice)setTimeout(()=>{const win=a.length>1&&a[0].score===a[1].score?null:a[0];playKeys(win?[VK("over"),VK("winner"),nameKey(win.k)]:[VK("over"),VK("draw")],[.5,.25])},1200)};
function downloadResults(){const a=sortedTeams(),d=new Date(),pad=n=>String(n).padStart(2,"0");
 const lines=["Своя игра «"+GAME.title+"» — итоги",`${pad(d.getDate())}.${pad(d.getMonth()+1)}.${d.getFullYear()} ${pad(d.getHours())}:${pad(d.getMinutes())}`,"",
  ...a.map((t,i)=>{const tot=(t.ok|0)+(t.bad|0);return `${i+1}. ${t.name} — ${t.score} баллов (верно: ${t.ok|0}, неверно: ${t.bad|0}, ${tot?Math.round((t.ok|0)/tot*100):0}% верных)${S.finalWinner===t.k?" ★ взяла 1000":""}`}),
  "","Ходы по порядку:",...S.log.map((m,i)=>`${i+1}. ${S.teams[m.k]?S.teams[m.k].name:"?"} — ${m.ok?"верно":"неверно"}`)];
 const blob=new Blob([lines.join("\r\n")],{type:"text/plain;charset=utf-8"}),u=URL.createObjectURL(blob),l=document.createElement("a");
 l.href=u;l.download="Itogi_"+GAME.file+".txt";document.body.appendChild(l);l.click();setTimeout(()=>{URL.revokeObjectURL(u);l.remove()},500);toast("Итоги сохранены в файл")}

/* горячие клавиши */
function sayLeader(){const a=sortedTeams();if(a.length>1&&a[0].score===a[1].score){toast("Пока ничья");return}toast("Лидирует «"+a[0].name+"»: "+a[0].score);if(S.voice){const nk=nameKey(a[0].k);if(nk)playKeys([VK("leader"),nk],[.25])}}
addEventListener("keydown",e=>{if(e.target.tagName==="INPUT")return;
 if(e.key==="?"||e.code==="F1"){e.preventDefault();$("keysLayer").hidden=!$("keysLayer").hidden;return}
 if(!$("setLayer").hidden||!$("keysLayer").hidden){if(e.key==="Escape"){$("setLayer").hidden=true;$("keysLayer").hidden=true}return}
 if((e.ctrlKey||e.metaKey)&&e.code==="KeyZ"){e.preventDefault();undoAward();return}
 if(e.ctrlKey||e.metaKey||e.altKey)return;
 if(e.code==="KeyV"){toggleVoice();return}if(e.code==="KeyF"){$("fsBtn").click();return}if(e.code==="KeyU"){undoAward();return}if(e.code==="KeyI"){sayLeader();return}
 if($("qlayer").classList.contains("open")){
  if(e.code==="KeyR")speakQ();else if(e.code==="KeyA"){if(Q&&$("ansCard").classList.contains("show"))say("Правильный ответ. "+Q.a)}
  else if(e.code==="KeyN"&&!$("nextBtn").hidden)$("nextBtn").click();
  else{const m=e.code.match(/^Digit([1-6])$/);if(m){const row=document.querySelectorAll("#qScore .q-team")[+m[1]-1];const b=row&&row.querySelector(e.shiftKey?".minus":".plus");if(b&&!b.disabled)b.click()}}
  return}
 if(current!=="board")return;
 if(e.code==="ArrowRight")advanceTurn(1,false);else if(e.code==="ArrowLeft")advanceTurn(-1,false);else if(e.code==="KeyL")drawLots();else if(e.code==="KeyS")openSettings()});

/* новая игра сохраняет настройки */
const _dyF=$("dlgYes").onclick;$("dlgYes").onclick=()=>{fx();const keep={voiceName:S.voiceName,rate:S.rate,readAns:S.readAns,annTurn:S.annTurn,tick:S.tick,timeMode:S.timeMode,auto:S.auto,perf:S.perf};_dyF();Object.assign(S,keep);S.hist=[];save();renderScores()};

renderScores();
