
/* ===================== ХОДЫ КОМАНД, СТАТИСТИКА, ЗАДАНИЯ НА «+» ===================== */
function ensureS(){if(S.turn==null||S.turn>=S.teams.length)S.turn=0;if(S.auto==null)S.auto=true;
 if(S.finalWinner!=null&&S.finalWinner>=S.teams.length)S.finalWinner=null;if(S.finalWinner===undefined)S.finalWinner=null;
 S.teams.forEach(t=>{t.ok=t.ok|0;t.bad=t.bad|0;t.skip=t.skip|0});if(!Array.isArray(S.log))S.log=[]}
ensureS();
let NOADV=false;
const plusMode=()=>!!(Q&&(Q.step||(Q.id==="final"&&S.finalWinner!=null&&Q.steps&&Q.steps.length<FINAL_PLUS.length)));
function eligible(k,plus){return !(plus&&S.finalWinner!=null&&k===S.finalWinner)}
function advanceTurn(dir=1,plus=plusMode()){ensureS();const n=S.teams.length;let k=S.turn;
 for(let g=0;g<n*4;g++){k=(k+dir+n)%n;if(!eligible(k,plus))continue;
  if(S.teams[k].skip>0){S.teams[k].skip--;continue}
  break}
 setTurn(k,true)}
function setTurn(k,anim){ensureS();S.turn=k;save();renderTurn(anim)}
function renderTurn(anim){ensureS();const t=S.teams[S.turn];
 const nm=$("tbName");if(nm){nm.textContent=t?t.name:"—";if(anim){nm.classList.remove("flip");void nm.offsetWidth;nm.classList.add("flip")}}
 const md=$("tbMode");if(md){md.textContent=S.auto?"АВТО":"ВРУЧНУЮ";md.classList.toggle("on",S.auto)}
 document.querySelectorAll("#scores .team").forEach((d,k)=>{d.classList.toggle("turn",k===S.turn);
  const sk=d.querySelector(".sk");if(sk){const s=S.teams[k]?S.teams[k].skip|0:0;sk.textContent=s?`ПРОПУСК ×${s}`:"ПРОПУСК";sk.classList.toggle("on",s>0)}});
 const qt=$("qTurn");if(qt){if(Q&&t){const p=Q.step;qt.innerHTML=`<i></i>${p?"Отвечает один игрок команды":"Ход команды"}: <b>${t.name.replace(/</g,"&lt;")}</b>`;qt.hidden=false;
   if(anim){qt.classList.remove("flip");void qt.offsetWidth;qt.classList.add("flip")}}else qt.hidden=true}
 document.querySelectorAll("#qScore .q-team").forEach((d,k)=>d.classList.toggle("turn",k===S.turn))}

/* панель ходов вместо подписи «ФИНАЛЬНЫЙ ВОПРОС» */
(function(){const b=$("turnBox");if(!b)return;
 b.innerHTML=`<div class="tb-top"><span class="tb-lbl">ХОД</span><b id="tbName"></b></div>
 <div class="tb-ctl"><button id="tbPrev" title="Ход предыдущей команде">◀</button><button id="tbNext" title="Ход следующей команде">▶</button><button id="tbSkip" title="Текущая команда пропускает ход">ПРОПУСК</button><button id="tbMode" title="Переключать ход автоматически после каждого вопроса или вручную">АВТО</button></div>`;
 $("tbPrev").onclick=()=>{tone(SND.open);advanceTurn(-1,false)};
 $("tbNext").onclick=()=>{tone(SND.open);advanceTurn(1,false)};
 $("tbSkip").onclick=()=>{tone(SND.minus);advanceTurn(1,false)};
 $("tbMode").onclick=()=>{S.auto=!S.auto;save();renderTurn()};
 $("qTheme").insertAdjacentHTML("afterend",'<div id="qTurn" class="q-turn" hidden></div>');})();

/* карточки команд: подсветка хода, клик — передать ход, кнопка пропуска */
const _renderScores=renderScores;
renderScores=function(){ensureS();_renderScores();
 document.querySelectorAll("#scores .team").forEach((d,k)=>{
  const sk=document.createElement("button");sk.className="sk";sk.title="Назначить пропуск следующего хода (нажмите ещё раз, чтобы добавить; третий раз — отменить)";
  sk.onclick=e=>{e.stopPropagation();const t=S.teams[k];t.skip=((t.skip|0)+1)%3;save();tone(SND.open);renderTurn()};d.appendChild(sk);
  d.addEventListener("click",e=>{if(e.target.closest("button,input.pts"))return;if(S.turn!==k){tone(SND.open);setTurn(k,true)}});
  d.title="Нажмите на карточку, чтобы передать ход этой команде"});
 renderTurn()};

/* счёт в вопросе: подсветка хода; в заданиях на «+» — без штрафа, победитель 1000 не отвечает */
const _renderQScore=renderQScore;
renderQScore=function(){ensureS();_renderQScore();
 const plus=Q&&Q.step;document.querySelectorAll("#qScore .q-team").forEach((d,k)=>{
  if(plus){const m=d.querySelector(".minus");m.textContent="✗";m.title="Неверно (баллы не снимаются)";m.onclick=e=>award(k,0,e.currentTarget);
   if(S.finalWinner===k){d.classList.add("locked");d.querySelectorAll("button").forEach(b=>{b.disabled=true});d.title="Команда выиграла вопрос на 1000 и не отвечает на задания на «+»"}}});
 renderTurn()};

/* учёт верных и неверных ходов, победитель вопроса на 1000 */
const _award=award;
award=function(k,v,btn){ensureS();const t=S.teams[k];if(!t)return;
 if(Q&&Q.step&&S.finalWinner===k)return;
 if(v>0)t.ok++;else t.bad++;S.log.push({k,ok:v>0});
 if(Q&&Q.id==="final"&&!Q.step){if(v>0)S.finalWinner=k;else if(S.finalWinner===k)S.finalWinner=null}
 save();
 if(v!==0)_award(k,v,btn);
 else{tone(SND.minus);const s=stage.getBoundingClientRect(),r=btn.getBoundingClientRect();const f=document.createElement("div");f.className="floatpts";f.textContent="✗";f.style.color="#e07a5f";
  f.style.left=((r.left-s.left)/scale)+"px";f.style.top=((r.top-s.top)/scale-40)+"px";stage.appendChild(f);setTimeout(()=>f.remove(),1200)}
 if(Q&&Q.id==="final"&&!Q.step)renderQScore()};

/* автоматическая смена хода */
const _closeQuestion=closeQuestion;
closeQuestion=function(){const was=Q&&$("qlayer").classList.contains("open");const plus=plusMode();_closeQuestion();if(was&&S.auto&&!NOADV)advanceTurn(1,false);else renderTurn()};
$("closeQ").onclick=closeQuestion;
const _undo=$("undoBtn").onclick;$("undoBtn").onclick=()=>{NOADV=true;try{_undo()}finally{NOADV=false}};
$("nextBtn").addEventListener("click",()=>{if(!Q||!Q.steps||!Q.steps.length)return;if(S.auto||(S.finalWinner!=null&&S.turn===S.finalWinner))advanceTurn(1,true)},true);
$("nextBtn").addEventListener("click",()=>renderTurn(true));
const _openQuestion=openQuestion;openQuestion=function(o){_openQuestion(o);renderTurn(true)};

/* новая игра — сброс ходов */
const _dlgYes=$("dlgYes").onclick;$("dlgYes").onclick=()=>{_dlgYes();ensureS();S.turn=0;S.finalWinner=null;save();renderTurn()};

/* ===================== ДИАГРАММА ХОДОВ В ИТОГАХ ===================== */
function movesChart(){ensureS();const T=S.teams,L=S.log.filter(m=>m.k<T.length),N=L.length,W=500,H=640;
 const COL=["#c9e47c","#6fb4e6","#e9895f","#f2df86","#b9a6e8","#f2a3c4"];
 const X0=66,X1=392,Y0=470,Y1=140,xs=i=>X0+(X1-X0)*(N?i/N:0),ys=v=>Y0-(Y0-Y1)*v;
 const esc=s=>String(s).replace(/&/g,"&amp;").replace(/</g,"&lt;");
 let defs="",areas="",lines="",marks="",labels=[];
 const series=T.map((t,k)=>{let ok=0,all=0,v=null;const pts=[];L.forEach((m,i)=>{if(m.k===k){all++;if(m.ok)ok++;v=ok/all}pts.push(v)});return pts});
 series.forEach((pts,k)=>{const c=COL[k%COL.length];const f=pts.findIndex(v=>v!=null);if(f<0)return;
  const step=(X1-X0)/Math.max(N,1);let d=`M${X0},${ys(pts[f]).toFixed(1)}`,prev=pts[f];
  for(let i=f+1;i<N;i++){const v=pts[i];if(v!==prev){d+=` L${(xs(i+1)-step*.55).toFixed(1)},${ys(prev).toFixed(1)} L${xs(i+1).toFixed(1)},${ys(v).toFixed(1)}`;prev=v}}
  d+=` L${X1},${ys(prev).toFixed(1)}`;
  const ag=`mcA${k}`;defs+=`<linearGradient id="${ag}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${c}" stop-opacity=".3"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></linearGradient><pattern id="${ag}h" width="7" height="7" patternUnits="userSpaceOnUse" patternTransform="rotate(${45+k*30})"><line x1="0" y1="0" x2="0" y2="7" stroke="${c}" stroke-width="1" opacity=".55"/></pattern>`;
  areas+=`<path class="mcArea" style="animation-delay:${(.4+k*.2).toFixed(2)}s" d="${d} L${X1},${Y0} L${X0},${Y0}Z" fill="url(#${ag})"/><path class="mcArea" style="animation-delay:${(.5+k*.2).toFixed(2)}s" d="${d} L${X1},${Y0} L${X0},${Y0}Z" fill="url(#${ag}h)" opacity=".35"/>`;
  lines+=`<path class="mcLine" style="animation-delay:${(.3+k*.2).toFixed(2)}s" pathLength="1" d="${d}" fill="none" stroke="#0b1218" stroke-width="7.5" stroke-linejoin="round" stroke-linecap="round" opacity=".85"/><path class="mcLine" style="animation-delay:${(.3+k*.2).toFixed(2)}s" pathLength="1" d="${d}" fill="none" stroke="${c}" stroke-width="3.2" stroke-linejoin="round" stroke-linecap="round"/>`;
  const mv=[];let cnt=0;L.forEach((m,i)=>{if(m.k===k){cnt++;mv.push([i,cnt])}});const need=Math.min(3,cnt);let bi=mv[mv.length-1][0];
  mv.forEach(([i,c])=>{if(c>=need&&pts[i]>=pts[bi])bi=i});const bxx=xs(bi+1),by=ys(pts[bi]);
  const X=bxx.toFixed(1),Yb=by.toFixed(1);marks+=`<g class="mcDot" style="animation-delay:${(1.4+k*.2).toFixed(2)}s"><path d="M${X},${(by+12).toFixed(1)} V${Y0}" stroke="${c}" stroke-width="1.4" stroke-dasharray="1 5" stroke-linecap="round" opacity=".8"/><circle class="glowS" cx="${X}" cy="${Yb}" r="18" fill="${c}" opacity=".25"/><circle cx="${X}" cy="${Yb}" r="12" fill="none" stroke="${c}" stroke-width="1" stroke-dasharray="2 3" opacity=".8"/><path transform="translate(${X},${Yb})" d="M0,-10 Q1.6,-1.6 10,0 Q1.6,1.6 0,10 Q-1.6,1.6 -10,0 Q-1.6,-1.6 0,-10Z" fill="#ffffff" stroke="#0b1218" stroke-width="1.2"/></g>`;
  labels.push({k,c,y:ys(prev)})});
 labels.sort((a,b)=>a.y-b.y);for(let i=1;i<labels.length;i++)if(labels[i].y-labels[i-1].y<22)labels[i].y=labels[i-1].y+22;
 const lab=labels.map(l=>{const nm=T[l.k].name.length>9?T[l.k].name.slice(0,8)+"…":T[l.k].name;return `<g class="mcDot" style="animation-delay:${(1.6+l.k*.2).toFixed(2)}s"><path transform="translate(${X1+12},${l.y.toFixed(1)})" d="M0,-6 L6,0 L0,6 L-6,0Z" fill="${l.c}" stroke="#0b1218" stroke-width="1.4"/><text x="${X1+24}" y="${(l.y+5).toFixed(1)}" font-family="Prata,serif" font-size="15" fill="${l.c}">${esc(nm)}</text></g>`}).join("");
 let axis=`<path d="M${X0},${Y1-14} V${Y0}" stroke="#5a86a6" stroke-width="1.6"/><path transform="translate(${X0},${Y1-16})" d="M0,-6 L4,0 L0,6 L-4,0Z" fill="#9fc3dc"/>`;
 [0,.25,.5,.75,1].forEach(v=>axis+=`${v?`<path d="M${X0},${ys(v).toFixed(1)} H${X1}" stroke="#5a86a6" stroke-width=".6" stroke-dasharray="2 6" opacity=".45"/>`:""}<text x="${X0-12}" y="${(ys(v)+5).toFixed(1)}" text-anchor="end" font-family="Prata,serif" font-size="13" fill="#9fc3dc">${v*100}%</text>`);
 axis+=`<path d="M${X0},${Y0} H${X1}" stroke="#5a86a6" stroke-width="1.6"/>`;
 const every=Math.max(1,Math.ceil(N/8));for(let i=1;i<=N;i++)if(i%every===0||i===N){const x=xs(i);axis+=`<path transform="translate(${x.toFixed(1)},${Y0})" d="M0,-5 L4,0 L0,5 L-4,0Z" fill="#9fc3dc"/><text x="${x.toFixed(1)}" y="${Y0+26}" text-anchor="middle" font-family="Prata,serif" font-size="14" fill="#d6e8f4">${i}</text>`}
 axis+=`<text x="${(X0+X1)/2}" y="${Y0+50}" text-anchor="middle" font-family="Montserrat,Arial" font-size="10" letter-spacing="4" fill="#c9e47c" opacity=".8">НОМЕР ХОДА</text>`;
 const stats=T.map((t,k)=>{const tot=t.ok+t.bad,pc=tot?Math.round(t.ok/tot*100):0,c=COL[k%COL.length],y=548+k*(T.length>4?14:18),nm=t.name.length>16?t.name.slice(0,15)+"…":t.name;
  return `${k?`<path d="M56,${y-13} H452" stroke="#5a86a6" stroke-width=".6" stroke-dasharray="2 4" opacity=".5"/>`:""}<path transform="translate(64,${y-4})" d="M0,-5 L5,0 L0,5 L-5,0Z" fill="${c}"/><text x="76" y="${y}" font-family="Prata,serif" font-size="${T.length>4?11:13}" fill="#e6eef3">${esc(nm)}</text><g font-family="Montserrat,Arial" font-size="${T.length>4?10:12}" text-anchor="end"><text x="300" y="${y}" fill="#c9e47c">✓ ${t.ok}</text><text x="350" y="${y}" fill="#e07a5f">✗ ${t.bad}</text><text x="400" y="${y}" fill="#cfd6db">${pc}%</text><text x="452" y="${y}" fill="#f2df86">${S.finalWinner===k?"★ 1000":""}</text></g>`}).join("");
 return `<svg class="svgA" viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMidYMid meet" aria-label="Диаграмма верных ходов команд по ходу игры"><defs>${defs}</defs>
 <linearGradient id="mcSky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1d3a50"/><stop offset=".55" stop-color="#132430"/><stop offset="1" stop-color="#0c141a"/></linearGradient>
 <radialGradient id="mcVg" cx=".5" cy=".45" r=".75"><stop offset=".6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".45"/></radialGradient>
 <rect width="${W}" height="${H}" fill="url(#mcSky)"/>
 ${Array.from({length:46},(_,i)=>`<circle class="twinkle" style="animation-delay:${((i*.37)%2.6).toFixed(2)}s" cx="${(20+(i*97)%460)}" cy="${(24+(i*53)%600)}" r="${i%5?0.8:1.5}" fill="#d6e8f4" opacity=".7"/>`).join("")}
 <path d="M24,616 V586 h18 v-10 h10 v10 h40 v-22 l12,-12 l12,12 v22 h54 v-36 c0,-14 10,-24 24,-34 c14,10 24,20 24,34 v36 h50 v-22 l12,-12 l12,12 v22 h44 v-10 h10 v10 h40 v30Z" fill="#0b1218" opacity=".75"/>
 <path d="M250,520 V504 M243,510 H257" stroke="#0b1218" stroke-width="3" opacity=".75"/>
 <rect width="${W}" height="${H}" fill="url(#mcVg)"/>
 <rect x="10" y="10" width="${W-20}" height="${H-20}" fill="none" stroke="#9fc3dc" stroke-width="1.6" opacity=".55"/><rect x="17" y="17" width="${W-34}" height="${H-34}" fill="none" stroke="#9fc3dc" stroke-width=".7" opacity=".4"/>
 ${[[17,17,1,1],[W-17,17,-1,1],[17,H-17,1,-1],[W-17,H-17,-1,-1]].map(([x,y,a,b])=>`<path transform="translate(${x},${y}) scale(${a},${b})" d="M0,26 C0,10 10,0 26,0 M6,34 C4,16 16,4 34,6 M10,12 a2.5,2.5 0 1,0 5,0 a2.5,2.5 0 1,0 -5,0" fill="none" stroke="#c9e47c" stroke-width="1.3" opacity=".7"/>`).join("")}
 <g transform="translate(${W/2},62)">
  <path d="M-150,6 L-176,-14 L-160,6 L-176,26 L-130,26Z M150,6 L176,-14 L160,6 L176,26 L130,26Z" fill="#1d4a68" stroke="#0b1218" stroke-width="1.6"/>
  <path d="M-140,-20 H140 L150,6 L140,32 H-140 L-150,6Z" fill="#2f6f98" stroke="#0b1218" stroke-width="2"/>
  <path d="M-134,-14 H134 M-134,26 H134" stroke="#9fd0ef" stroke-width=".8" opacity=".6"/>
  <text x="14" y="15" text-anchor="middle" font-family="Prata,serif" font-size="26" fill="#ffffff">Ходы команд</text>
  <g transform="translate(-112,6)"><circle r="17" fill="#c9e47c" stroke="#0b1218" stroke-width="1.6"/><path d="M-8,-8 V8 H8 M-5,4 L-1,-1 L2,2 L7,-5" fill="none" stroke="#0b1218" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></g>
 </g>
 <text x="${W/2}" y="122" text-anchor="middle" font-family="Cormorant Garamond,serif" font-style="italic" font-size="18" fill="#9fc3dc">доля верных ответов по ходу игры</text>
 ${N?axis+areas+lines+marks+lab+stats:`<text x="${W/2}" y="320" text-anchor="middle" font-family="Montserrat,Arial" font-size="16" fill="#aeb6bc">Ходов пока не было</text>`}
 </svg>`}
const _renderResults=renderResults;renderResults=function(){_renderResults();const a=$("resArt");a.innerHTML=movesChart();a.classList.add("chart");a.style.clipPath="none"};
$("resultsBtn").onclick=()=>curtainTo("results",renderResults);

/* первая отрисовка */
renderScores();
