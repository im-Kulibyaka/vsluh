/* ГЕОГРАФИЯ — плакатный стиль по референсу: зелёная зернистая бумага, чёрный сверхширокий шрифт, буквы-волны, пейзажи, капсулы.
   Исходник: src/art.src.js. Готовый art.js собирает src/pack.py (подставляет картинки, контуры букв, очертания материков).
   Движок (engine/) не меняется: оформление экранов — style.css и функции рисования ниже, которые переназначают функции шаблона.
   Все картинки нарисованы кодом для этой игры; рельеф глобуса — открытые данные Natural Earth. */
const GEO={doc:typeof document!=="undefined",on:false,img:{},P:null,W:1600,H:900,num:"",fin:"1000",t:0,g:0,t1:0,spin:0,lon:95,n:0};
const GEO_JPG={{IMG}};
const GEO_ABC={{GLYPHS}};
const GEO_LAND={{LAND}};
for(const k in GEO_JPG){GEO.img[k]="data:image/jpeg;base64,"+GEO_JPG[k];
 if(GEO.doc)try{const s=atob(GEO_JPG[k]),u=new Uint8Array(s.length);for(let i=0;i<s.length;i++)u[i]=s.charCodeAt(i);GEO.img[k]=URL.createObjectURL(new Blob([u],{type:"image/jpeg"}))}catch(e){}}
/* картинка-карточка; top — какая доля высоты важна, когда кадр широкий (телефон) */
const geoPic=(k,top=.5)=>`<svg class="geo-ph" viewBox="0 0 860 860" xmlns="http://www.w3.org/2000/svg" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><image href="${GEO.img[k]}" width="860" height="860" style="--py:${(220-440*top).toFixed(0)}px"/></svg>`;
const geoWide=(k,w,h)=>`<svg class="geo-ph" viewBox="0 0 ${w} ${h}" xmlns="http://www.w3.org/2000/svg" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><image href="${GEO.img[k]}" width="${w}" height="${h}"/></svg>`;
const geoEsc=t=>String(t).replace(/[&<>"]/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[c]));
/* типографика: число не отрывается от единицы, предлог — от слова, тире — от предыдущего слова */
const geoNb=t=>String(t).replace(/(\d) (?=(?:м|км|мм|см|м³|тыс|мая|лет|год|°|%|\d{3}))/g,"$1\u00a0").replace(/с\. ш\./g,"с.\u00a0ш.").replace(/з\. д\./g,"з.\u00a0д.").replace(/′ (?=[сз]\.)/g,"′\u00a0").replace(/1 : (?=\d)/g,"1\u00a0:\u00a0").replace(/ (→|—)/g,"\u00a0$1").replace(/(^|[\s(«>\u00a0])([А-Яа-яЁё]{1,2}) (?=[^\s—])/g,"$1$2\u00a0").replace(/([\s\u00a0])([а-яё]{1,2}) (?=[^\s—])/g,"$1$2\u00a0");

/* ---------- буквы, изогнутые по рельефу: t — строка; o.x0,o.x1 — края; o.top(u,x), o.bot(u,x) — верх и низ; o.grow(i) — рост 0..1 ---------- */
function geoWave(t,o){const G=o.gap||0;let W=-G;for(const c of t)W+=(c===" "?430:GEO_ABC[c][0])+G;const k=(o.x1-o.x0)/W;let x=0;const out=[];
 [...t].forEach((c,i)=>{if(c===" "){x+=430+G;return}const g=GEO_ABC[c],p=o.grow?o.grow(i):1;let d="";
  for(const q of g[1]){let px=q[q.length-2],py=q[q.length-1];
   for(let j=0;j<q.length;j+=2){const nx=q[j],ny=q[j+1],n=Math.max(1,Math.ceil(Math.hypot(nx-px,ny-py)/110));
    for(let s=1;s<=n;s++){const X=x+px+(nx-px)*s/n,Y=(py+(ny-py)*s/n)/1000*p,sx=o.x0+X*k,u=X/W,b=o.bot(u,sx);d+=`${d&&!(j===0&&s===1)?"L":"M"}${sx.toFixed(1)} ${(b+(o.top(u,sx)-b)*Y).toFixed(1)}`}
    px=nx;py=ny}
   d+="Z"}
  out.push(d);x+=g[0]+G});
 return out}
const geoEase=x=>{x=Math.max(0,Math.min(1,x));return 1-Math.pow(1-x,3)},geoBack=x=>{x=Math.max(0,Math.min(1,x));return 1+2.2*Math.pow(x-1,3)+1.2*Math.pow(x-1,2)};
const geoCut=(fn,w,step=20)=>{let d=`M0 0H${w}`;for(let x=w;x>=0;x-=step)d+=`L${x} ${fn(x).toFixed(1)}`;return d+"Z"};
const TAU=Math.PI*2;
/* значок-глобус: меридианы поворачиваются */
function geoGlobe(r,rot){const f=n=>n.toFixed(1);let d=`M0 ${-r}A${r} ${r} 0 1 1 0 ${r}A${r} ${r} 0 1 1 0 ${-r}`;
 for(const k of[-.62,-.26,.26,.62]){const w=r*Math.sqrt(1-k*k);d+=`M${f(-w)} ${f(k*r)}H${f(w)}`}
 for(let m=0;m<6;m++){const a=((rot+m*30)%180+180)%180-90,x=Math.sin(a*Math.PI/180);if(Math.abs(x)<.03)d+=`M0 ${-r}V${r}`;else d+=`M0 ${-r}A${f(Math.abs(x)*r)} ${r} 0 0 ${x>0?1:0} 0 ${r}`}
 return d}

/* ---------- кот в мешке с компасом ---------- */
function geoCat(still){const c=n=>still?"":n;return `<svg class="geo-cat" viewBox="0 0 560 560" xmlns="http://www.w3.org/2000/svg" aria-hidden="true"><defs>
  <radialGradient id="gcSun" cx=".42" cy=".34" r=".8"><stop offset="0" stop-color="#f2cd64"/><stop offset=".6" stop-color="#e0ac33"/><stop offset="1" stop-color="#b98320"/></radialGradient>
  <radialGradient id="gcEye" cx=".45" cy=".36" r=".7"><stop offset="0" stop-color="#fbf2b4"/><stop offset=".5" stop-color="#e4b23a"/><stop offset="1" stop-color="#8c6312"/></radialGradient>
  <linearGradient id="gcSack" x1="0" y1="0" x2="1" y2=".25"><stop offset="0" stop-color="#d8d3b4"/><stop offset=".45" stop-color="#c3bd9b"/><stop offset="1" stop-color="#837e62"/></linearGradient>
  <linearGradient id="gcFur" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#34392b"/><stop offset=".45" stop-color="#15170f"/><stop offset="1" stop-color="#0b0c09"/></linearGradient>
  <pattern id="gcWeave" width="7" height="7" patternUnits="userSpaceOnUse"><path d="M0 1.7H7M0 5.2H7" stroke="#6e6a50" stroke-width="1" opacity=".34"/><path d="M1.7 0V7M5.2 0V7" stroke="#f3efd6" stroke-width="1" opacity=".22"/></pattern>
  <clipPath id="gcC"><circle cx="280" cy="270" r="228"/></clipPath></defs>
 <g class="${c("sun-d")}"><circle cx="280" cy="270" r="228" fill="url(#gcSun)"/><g clip-path="url(#gcC)"><path d="M20 400L92 306L128 334L196 236L246 300L290 262L352 330L420 246L470 312L520 282V540H20Z" fill="#7d7a3f"/><path d="M20 440L110 352L170 398L232 340L300 404L380 332L446 392L540 336V540H20Z" fill="#474c2c"/></g></g>
 <g class="${c("sack-all")}"><g class="${c("sack-g")}">
  <ellipse cx="280" cy="352" rx="124" ry="30" fill="#2a2a1c"/>
  <g class="${c("cat-g")}">
   <path d="M352 372C420 352 446 306 432 252C426 224 440 204 462 206" stroke="#15170f" stroke-width="25" fill="none" stroke-linecap="round"/>
   <path d="M186 372C180 306 200 262 224 244H336C360 262 380 306 374 372Z" fill="url(#gcFur)"/>
   <path d="M190 172L176 70C176 62 184 60 190 65L262 118ZM370 172L384 70C384 62 376 60 370 65L298 118Z" fill="url(#gcFur)"/>
   <path d="M200 140L192 88L236 122ZM360 140L368 88L324 122Z" fill="#6d4a35"/>
   <path d="M280 104C336 104 376 138 378 190L394 200L377 208L388 226L368 226L372 246L350 240C332 258 308 266 280 266C252 266 228 258 210 240L188 246L192 226L172 226L183 208L166 200L182 190C184 138 224 104 280 104Z" fill="url(#gcFur)"/>
   <path d="M262 112L268 138M280 108V138M298 112L292 138" stroke="#4a4f3d" stroke-width="5" stroke-linecap="round"/>
   <g class="${c("eye")}"><ellipse cx="239" cy="188" rx="27" ry="28" fill="url(#gcEye)"/><ellipse cx="241" cy="189" rx="8.5" ry="23" fill="#0b0c09"/><circle cx="231" cy="177" r="6.5" fill="#fffdf0"/></g>
   <g class="${c("eye")}"><ellipse cx="321" cy="188" rx="27" ry="28" fill="url(#gcEye)"/><ellipse cx="319" cy="189" rx="8.5" ry="23" fill="#0b0c09"/><circle cx="311" cy="177" r="6.5" fill="#fffdf0"/></g>
   <path d="M268 219H292C296 219 297 223 294 226L283 235C281 237 279 237 277 235L266 226C263 223 264 219 268 219Z" fill="#c98a6a"/>
   <path d="M280 236V243C276 254 262 255 257 247M280 243C284 254 298 255 303 247" stroke="#b9bba4" stroke-width="3.2" fill="none" stroke-linecap="round"/>
   <path d="M246 228C214 220 186 218 152 222M246 236C214 236 188 240 158 250M314 228C346 220 374 218 408 222M314 236C346 236 372 240 402 250" stroke="#ecedde" stroke-width="2.6" fill="none" stroke-linecap="round" opacity=".85"/>
   <path d="M232 268C250 292 262 304 280 308C298 304 310 292 328 268" stroke="#8c3a1d" stroke-width="7" fill="none"/>
   <circle cx="280" cy="322" r="27" fill="#ecedde" stroke="#b98320" stroke-width="7"/><path d="M280 299V306M280 338V345M257 322H264M296 322H303" stroke="#0b0c09" stroke-width="3"/><path d="M291 306L285 326L275 318Z" fill="#8c3a1d"/><path d="M269 338L275 318L285 326Z" fill="#0b0c09"/>
   <path d="M168 352C164 334 178 322 200 322C222 322 234 334 232 352C230 368 216 376 200 376C184 376 172 368 168 352ZM392 352C396 334 382 322 360 322C338 322 326 334 328 352C330 368 344 376 360 376C376 376 388 368 392 352Z" fill="url(#gcFur)"/>
   <path d="M188 352V372M203 354V374M218 352V371M342 352V371M357 354V374M372 352V372" stroke="#5a6049" stroke-width="3.4" stroke-linecap="round"/>
  </g>
  <path d="M156 360C116 398 84 452 98 498C106 528 160 540 280 540C400 540 454 528 462 498C476 452 444 398 404 360C366 384 194 384 156 360Z" fill="url(#gcSack)"/>
  <path d="M156 360C116 398 84 452 98 498C106 528 160 540 280 540C400 540 454 528 462 498C476 452 444 398 404 360C366 384 194 384 156 360Z" fill="url(#gcWeave)"/>
  <path d="M182 384C164 420 150 462 156 520M230 386C226 410 224 424 226 436M378 384C396 420 410 462 404 520M330 386C334 410 336 424 334 436" stroke="#6e6a50" stroke-width="4" fill="none" stroke-linecap="round" opacity=".6"/>
  <path d="M150 362C178 386 382 386 410 362" stroke="#0b0c09" stroke-width="10" fill="none" stroke-linecap="round"/><path d="M170 372C158 396 162 420 150 442M180 376C184 398 178 416 184 438" stroke="#0b0c09" stroke-width="6.5" fill="none" stroke-linecap="round"/><circle cx="149" cy="447" r="8" fill="#0b0c09"/><circle cx="185" cy="444" r="8" fill="#0b0c09"/>
  <g transform="translate(280 472)" fill="none" stroke="#2a2a1c" opacity=".82"><path d="${geoGlobe(44,40)}" stroke-width="4"/></g>
 </g></g></svg>`}

/* ---------- волны экранов ---------- */
/* заставка: край фотографии и верх букв — одна и та же волна */
function geoIntroCut(t){return GEO.P?x=>742-46*Math.sin(x/900*TAU*.80+.55+t)+20*Math.sin(x/900*TAU*1.7+1.2-t*.7):x=>446-47*Math.sin(x/1600*TAU*.84+.42+t)+17*Math.sin(x/1600*TAU*1.9+1.5-t*.7)}
function geoIntro(t,g){if(!GEO.on)return;const P=GEO.P,c=geoIntroCut(t),lift=x=>c(x)+(1-geoEase(g*1.3))*(P?150:110);
 $("introCollage").style.clipPath=`path("${geoCut(lift,GEO.W,P?18:25)}")`;
 const o=P?{x0:58,x1:842,gap:-14,top:(u,x)=>c(x)+20,bot:(u,x)=>1000+20*Math.sin(u*TAU*.78+2.4-t*.8)}:{x0:76,x1:1524,gap:-14,top:(u,x)=>c(x)+17,bot:(u,x)=>606+17*Math.sin(u*TAU*.82+2.5-t*.8)};
 o.grow=i=>geoBack(g*1.75-.35-i*.075);
 const ps=geoWave("ГЕОГРАФИЯ",o),sv=$("geoTitle");if(sv.childElementCount!==ps.length){sv.setAttribute("viewBox",`0 0 ${GEO.W} ${GEO.H}`);sv.innerHTML=ps.map(()=>"<path/>").join("")}
 [...sv.children].forEach((e,i)=>e.setAttribute("d",ps[i]))}
function geoIntroStart(){GEO.t1=performance.now()+900;GEO.g=geoStill()?1:0;geoIntro(GEO.t,GEO.g)}
const geoStill=()=>matchMedia("(prefers-reduced-motion: reduce)").matches;
/* вопрос: фотография обрезана волной, на ней стоит число */
function geoNum(t){if(!GEO.on)return;GEO.num=String(t);const P=GEO.P,L=GEO.num.length,c=P?x=>384-24*Math.sin(x/900*TAU*.9+.4):x=>592-27*Math.sin(x/592*TAU*.80+.5);
 $("qArt").style.clipPath=`path("${geoCut(c,P?900:592,16)}")`;
 const w=P?[0,190,330,460,560][L]:[0,210,350,470,480][L];
 const o=P?{x0:50,x1:50+w,gap:-10,top:(u,x)=>c(x)+16,bot:(u,x)=>538+7*Math.sin(u*TAU*.8+2)}:{x0:52,x1:52+w,gap:-10,top:(u,x)=>c(x)+17,bot:(u,x)=>784+9*Math.sin(u*TAU*.8+2.2)};
 const sv=$("geoNum");$("geoUnit").style.left=P?(50+w+26)+"px":"";sv.setAttribute("viewBox",P?"0 0 900 600":"0 0 592 900");sv.setAttribute("aria-label",GEO.num);sv.innerHTML=geoWave(GEO.num,o).map(d=>`<path d="${d}"/>`).join("")}
function geoCatTitle(){const P=GEO.P,o=P?{x0:56,x1:844,gap:-10,top:u=>985-30*Math.sin(u*TAU*.9+.4),bot:u=>1160+14*Math.sin(u*TAU*.8+2.2)}:{x0:60,x1:1540,gap:-4,top:u=>560-26*Math.sin(u*TAU*.95+.3),bot:u=>716+12*Math.sin(u*TAU*.8+2.4)};
 $("catTitle").innerHTML=`<svg class="geo-w" viewBox="0 0 ${GEO.W} ${GEO.H}">${geoWave("КОТ В МЕШКЕ!",o).map((d,i)=>`<path d="${d}" style="animation-delay:${(2+i*.055).toFixed(2)}s"/>`).join("")}</svg>`}
function geoFinal(t){GEO.fin=String(t);const P=GEO.P,L=GEO.fin.length,k=[0,.22,.5,.78,1][L],m=P?450:800,w=(P?780:1120)*k/2;
 const o=P?{x0:m-w,x1:m+w,gap:-10,top:u=>620-34*Math.sin(u*TAU*.85+.4),bot:u=>950+20*Math.sin(u*TAU*.8+2.3)}:{x0:m-w,x1:m+w,gap:-10,top:u=>262-34*Math.sin(u*TAU*.85+.4),bot:u=>596+20*Math.sin(u*TAU*.8+2.3)};
 const sv=$("geoFin");sv.setAttribute("viewBox",`0 0 ${GEO.W} ${GEO.H}`);sv.innerHTML=geoWave(GEO.fin,o).map(d=>`<path d="${d}"/>`).join("")}
function geoResTitle(g=1){const P=GEO.P,c=x=>604-28*Math.sin(x/900*TAU*.9+.4);
 if(P)$("geoPhoto").style.clipPath=`path("${geoCut(c,900,18)}")`;
 else{const e=y=>652-30*Math.sin(y/900*TAU*.9+.6);let d="M0 0";for(let y=0;y<=900;y+=20)d+=`L${e(y).toFixed(1)} ${y}`;$("geoPhoto").style.clipPath=`path("${d}L0 900Z")`}
 const o=P?{x0:56,x1:844,gap:-10,top:(u,x)=>c(x)+18,bot:u=>772+12*Math.sin(u*TAU*.8+2.2)}:{x0:752,x1:1522,gap:-10,top:u=>78-20*Math.sin(u*TAU*.85+.4),bot:u=>232+12*Math.sin(u*TAU*.8+2.3)};
 o.grow=i=>geoBack(g*1.5-.1-i*.08);const sv=$("geoRes");sv.setAttribute("viewBox",`0 0 ${GEO.W} ${GEO.H}`);sv.innerHTML=geoWave("ИТОГИ",o).map(d=>`<path d="${d}"/>`).join("")}

/* ---------- вращающийся глобус финала ---------- */
const GEO_LP=GEO_LAND.map(r=>{const o=[];for(let i=0;i<r.length;i+=2){const a=r[i]/2*Math.PI/180,b=r[i+1]/2*Math.PI/180;o.push([Math.cos(b)*Math.sin(a),Math.sin(b),Math.cos(b)*Math.cos(a)])}return o});
const GEO_GR=[];for(let m=0;m<180;m+=15){const o=[];for(let a=0;a<=360;a+=6){const b=a*Math.PI/180,l=m*Math.PI/180;o.push([Math.cos(b)*Math.sin(l),Math.sin(b),Math.cos(b)*Math.cos(l)])}GEO_GR.push(o)}
for(let p=-75;p<=75;p+=15){const o=[],b=p*Math.PI/180;for(let a=0;a<=360;a+=6){const l=a*Math.PI/180;o.push([Math.cos(b)*Math.sin(l),Math.sin(b),Math.cos(b)*Math.cos(l)])}GEO_GR.push(o)}
function geoDrawGlobe(lon){const gc=$("geoGlobe").getContext("2d"),R=418,C=450,l=lon*Math.PI/180,cl=Math.cos(l),sl=Math.sin(l),ct=Math.cos(.55),st=Math.sin(.55);gc.clearRect(0,0,900,900);gc.lineJoin="round";
 const pr=v=>{const x=v[0]*cl-v[2]*sl,z=v[0]*sl+v[2]*cl;return[C+R*x,C-R*(v[1]*ct-z*st),v[1]*st+z*ct]};
 const line=(arr,front,w,col)=>{gc.beginPath();for(const o of arr){let on=false;for(const v of o){const q=pr(v);if((q[2]>0)===front){on?gc.lineTo(q[0],q[1]):gc.moveTo(q[0],q[1]);on=true}else on=false}}gc.lineWidth=w;gc.strokeStyle=col;gc.stroke()};
 line(GEO_GR,false,1.2,"rgba(142,158,121,.13)");line(GEO_LP,false,1.6,"rgba(142,158,121,.20)");line(GEO_GR,true,1.7,"rgba(142,158,121,.42)");line(GEO_LP,true,3.4,"rgba(163,180,140,.95)");
 gc.beginPath();gc.arc(C,C,R,0,7);gc.lineWidth=5;gc.strokeStyle="#a3b48c";gc.stroke()}
function geoFinalRun(){const L=$("finallayer");if(!L.classList.contains("open"))return;const still=geoStill();GEO.lon=40;geoDrawGlobe(GEO.lon);let pt=performance.now(),last=-1;const t0=pt;
 (function c(now){if(!L.classList.contains("open"))return;const p=still?1:Math.min(1,Math.max(0,(now-t0)/1400)),n=Math.round(1000*(1-Math.pow(1-p,3)));if(n!==last){geoFinal(n);last=n}
  if(!still&&!(p>=1&&stage.classList.contains("lite"))){GEO.lon+=Math.min(60,now-pt)*.011;pt=now;geoDrawGlobe(GEO.lon);requestAnimationFrame(c)}})(t0)}

/* ---------- смена экранов: поднимаются горы ---------- */
function geoMountains(){const cols=["#8f9b7c","#5a6648","#2f3725","#0b0c09"];let q=7;const rnd=()=>(q=(q*16807)%2147483647)/2147483647;let h="";
 cols.forEach((c,k)=>{const pk=[];for(let i=0;i<7;i++)pk.push([(i+.15+rnd()*.7)*1600/7+(k%2?90:-60),rnd(),.62+rnd()*.5,.62+rnd()*.5]);const base=[58,84,108,132][k];let d="";
  for(let x=0;x<=1600;x+=10){let y=1e9;for(const p of pk)y=Math.min(y,base+(1-p[1])*78+(x<p[0]?(p[0]-x)*p[2]:(x-p[0])*p[3])*.62);y=Math.min(y,base+158)+(rnd()-.5)*7;d+=`${x?"L":"M"}${x} ${y.toFixed(1)}`}
  h+=`<svg viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMin slice"><path d="${d}V1000H0Z" fill="${c}"/></svg>`});
 return h}

/* ---------- диаграмма ходов в стиле плаката ---------- */
const GEO_COL=["#e4b23a","#ecedde","#e2703f","#7fb8dc","#9cc46a","#d9a0d4"];
function geoChart(){ensureS();const P=GEO.P,Tm=S.teams,L=S.log.filter(m=>m.k<Tm.length),N=L.length,W=P?808:540,H=P?500:788,X0=P?86:78,X1=W-(P?208:46),Y1=P?98:112,Y0=P?H-74:H-150-Tm.length*(Tm.length>4?33:42);
 const xs=i=>X0+(X1-X0)*(N?i/N:0),ys=v=>Y0-(Y0-Y1)*v,fs=P?22:19;let s="",mk="",lab=[];
 const series=Tm.map((t,k)=>{let ok=0,all=0,v=null;const p=[];L.forEach(m=>{if(m.k===k){all++;if(m.ok)ok++;v=ok/all}p.push(v)});return p});
 [0,.25,.5,.75,1].forEach(v=>{s+=`<path d="M${X0} ${ys(v).toFixed(1)}H${X1}" stroke="#ecedde" stroke-width="${v?1.2:3}" opacity="${v?.24:.9}"/><text x="${X0-12}" y="${(ys(v)+fs*.35).toFixed(1)}" text-anchor="end" font-family="Geo Narrow,Arial Narrow,Arial" font-size="${fs}" fill="#ecedde" opacity=".8">${v*100}%</text>`});
 const every=Math.max(1,Math.ceil(N/8));for(let i=1;i<=N;i++)if(i%every===0&&(N-i>=every*.6||i===N)||i===N){const x=xs(i).toFixed(1);s+=`<path d="M${x} ${Y0}v9" stroke="#ecedde" stroke-width="3"/><text x="${x}" y="${Y0+fs+13}" text-anchor="middle" font-family="Geo Narrow,Arial Narrow,Arial" font-size="${fs}" fill="#ecedde" opacity=".8">${i}</text>`}
 series.forEach((p,k)=>{const c=GEO_COL[k%6],f=p.findIndex(v=>v!=null);if(f<0)return;const st=(X1-X0)/Math.max(N,1),off=(k-(Tm.length-1)/2)*3.2;let d=`M${X0} ${(ys(p[f])+off).toFixed(1)}`,pv=p[f];
  for(let i=f+1;i<N;i++)if(p[i]!==pv){d+=`L${(xs(i+1)-st*.55).toFixed(1)} ${(ys(pv)+off).toFixed(1)}L${xs(i+1).toFixed(1)} ${(ys(p[i])+off).toFixed(1)}`;pv=p[i]}
  d+=`L${X1} ${(ys(pv)+off).toFixed(1)}`;
  s+=`<path class="mcLine" style="animation-delay:${(.3+k*.2).toFixed(2)}s" pathLength="1" d="${d}" fill="none" stroke="#0b0c09" stroke-width="13" stroke-linejoin="round"/><path class="mcLine" style="animation-delay:${(.3+k*.2).toFixed(2)}s" pathLength="1" d="${d}" fill="none" stroke="${c}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"/>`;
  L.forEach((m,i)=>{if(m.k===k)mk+=`<g class="mcDot" style="animation-delay:${(1+i*.05).toFixed(2)}s"><circle cx="${xs(i+1).toFixed(1)}" cy="${(ys(p[i])+off).toFixed(1)}" r="${N>40?5:8}" fill="${m.ok?c:"#0b0c09"}" stroke="${c}" stroke-width="3.4"/></g>`});
  lab.push({k,c,y:ys(pv)+off})});
 const row=(k,x,y,w,h,f)=>{const t=Tm[k],tot=t.ok+t.bad,pc=tot?Math.round(t.ok/tot*100):0,mxc=Math.floor((w-250)/(f*.56)),nm=t.name.length>mxc?t.name.slice(0,mxc-1)+"…":t.name;
  return `<g class="mcDot" style="animation-delay:${(.5+k*.12).toFixed(2)}s"><circle cx="${x+9}" cy="${y-f*.33}" r="9" fill="${GEO_COL[k%6]}"/><text x="${x+30}" y="${y}" font-family="Geo Text,Arial" font-weight="740" font-size="${f}" fill="#ecedde">${geoEsc(nm)}</text><g font-family="Geo Narrow,Arial Narrow,Arial" font-size="${f}" text-anchor="end" fill="#ecedde">${S.finalWinner===k?`<text x="${x+w-184}" y="${y}" fill="#e4b23a">1000</text>`:""}<text x="${x+w-118}" y="${y}">+${t.ok}</text><text x="${x+w-68}" y="${y}">−${t.bad}</text><text x="${x+w}" y="${y}" fill="${GEO_COL[k%6]}">${pc}%</text></g></g>`};
 if(P){lab.sort((a,b)=>a.y-b.y);for(let i=1;i<lab.length;i++)if(lab[i].y-lab[i-1].y<44)lab[i].y=lab[i-1].y+44;const over=lab.length?Math.max(0,lab[lab.length-1].y-(Y0-6)):0;
  lab.forEach(l=>{const t=Tm[l.k],tot=t.ok+t.bad,y=l.y-over,nm=t.name.length>13?t.name.slice(0,12)+"…":t.name;s+=`<g class="mcDot" style="animation-delay:${(1.2+l.k*.15).toFixed(2)}s"><text x="${X1+22}" y="${(y+1).toFixed(1)}" font-family="Geo Text,Arial" font-weight="740" font-size="22" fill="${l.c}">${geoEsc(nm)}</text><text x="${X1+22}" y="${(y+22).toFixed(1)}" font-family="Geo Narrow,Arial Narrow,Arial" font-size="20" fill="#ecedde" opacity=".85">+${t.ok}  −${t.bad}  ${tot?Math.round(t.ok/tot*100):0}%${S.finalWinner===l.k?"  · 1000":""}</text></g>`})}
 else Tm.forEach((t,k)=>{const h=Tm.length>4?33:42;s+=row(k,44,Y0+112+k*h,W-88,h,Tm.length>4?21:24)});
 return `<svg class="svgA geo-chart" viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMidYMid meet" aria-label="Диаграмма верных ответов команд по ходу игры">
 <text x="${P?44:44}" y="${P?60:66}" font-family="Geo Wide,Arial Black,Arial" font-size="${P?30:27}" fill="#ecedde">ХОДЫ КОМАНД</text><text x="${P?W-44:44}" y="${P?59:92}"${P?' text-anchor="end"':""} font-family="Geo Text,Arial" font-weight="560" font-size="${P?22:19}" fill="#ecedde" opacity=".8">доля верных ответов</text>
 ${N?s+mk:`<text x="${W/2}" y="${(Y0+Y1)/2}" text-anchor="middle" font-family="Geo Text,Arial" font-weight="600" font-size="24" fill="#ecedde" opacity=".8">Ходов пока не было</text>`}</svg>`}

/* ---------- названия команд не обрезаются: не помещается — шрифт меньше ---------- */
function geoShrink(sel,min){document.querySelectorAll(sel).forEach(e=>{e.style.fontSize="";if(!e.clientWidth)return;let f=parseFloat(getComputedStyle(e).fontSize);while(f>min&&e.scrollWidth>e.clientWidth+1){f-=1;e.style.fontSize=f+"px"}})}

/* ---------- список итогов ---------- */
function geoResults(){const arr=S.teams.map(t=>({...t})).sort((a,b)=>b.score-a.score),max=Math.max(1,...arr.map(t=>Math.abs(t.score))),R=$("resList");
 R.classList.toggle("many",arr.length>4);R.classList.toggle("few",arr.length<3);R.style.setProperty("--d",Math.max(...arr.map(t=>String(t.score).length)));
 R.innerHTML=arr.map((t,i)=>`<div class="res-row ${i===0&&t.score>0&&(arr.length<2||t.score>arr[1].score)?"win":""}" style="animation-delay:${.3+i*.15}s"><div class="place">${i+1}</div><div><div class="nm">${geoEsc(t.name)}</div><div class="bar"><i data-w="${Math.max(0,t.score)/max*100}"></i></div></div><div class="sc">${t.score}</div></div>`).join("");
 setTimeout(()=>{document.querySelectorAll(".res-row .bar i").forEach(i=>{i.style.width=i.dataset.w+"%"});geoShrink("#resList .nm",GEO.P?24:19)},100);
 if(GEO.on&&!geoStill()){const t0=performance.now()+250;(function g(now){const p=Math.min(1,Math.max(0,(now-t0)/1300));geoResTitle(p);if(p<1&&current==="results")requestAnimationFrame(g)})(t0)}
 setTimeout(()=>confetti($("results"),60),900)}

/* ---------- сцена: 1600×900 или 900×1600 (телефон вертикально) ---------- */
function geoFit(){const p=innerHeight>innerWidth*1.08,st=document.getElementById("stage");
 if(p!==GEO.P){GEO.P=p;GEO.W=p?900:1600;GEO.H=p?1600:900;st.classList.toggle("portrait",p);st.style.width=GEO.W+"px";st.style.height=GEO.H+"px";const c=document.getElementById("fx");c.width=GEO.W;c.height=GEO.H;if(GEO.on)geoRedraw()}
 scale=Math.min(innerWidth/GEO.W,innerHeight/GEO.H);st.style.transform=`translate(-50%,-50%) scale(${scale})`}
function geoRedraw(){$("geoTitle").innerHTML="";geoIntro(GEO.t,GEO.g);geoCatTitle();geoFinal(GEO.fin);geoResTitle();
 if(Q){geoNum(GEO.num);requestAnimationFrame(()=>{fitText($("qText"));fitAns()})}
 if(current==="board")renderScores();if(current==="results"&&document.querySelector("#resArt.chart"))$("resArt").innerHTML=geoChart()}
function geoFitText(el,max,min){const P=GEO.P,lo=Math.min(min||30,22);let s=P?60:58;el.style.fontSize=s+"px";const inner=el.firstElementChild;if(!inner)return;while(s>lo&&inner.scrollHeight>el.clientHeight){s-=1;el.style.fontSize=s+"px"}}
function geoFitAns(){const P=GEO.P,c=$("ansCard"),t=$("aText"),n=$("aNote");if(!c.classList.contains("show"))return;let a=P?46:36,b=P?32:24;const la=P?28:22,lb=P?23:18;t.style.fontSize=a+"px";n.style.fontSize=b+"px";
 const need=()=>[...c.querySelectorAll(".lbl,.txt,.note")].reduce((h,e)=>h+e.offsetHeight+6,0),avail=c.clientHeight-(P?54:40);
 while(need()>avail&&(a>la||b>lb)){if(a>la)a-=1;if(b>lb&&a%2===0||a<=la)b=Math.max(lb,b-1);t.style.fontSize=a+"px";n.style.fontSize=b+"px"}}

/* ---------- частицы: пух, лепестки, конфетти ---------- */
const GEO_MOTES=Array.from({length:46},()=>({x:Math.random(),y:Math.random(),r:.8+Math.random()*2,vy:-(.00005+Math.random()*.0002),vx:(Math.random()-.4)*.0002,p:Math.random()*6.28}));
function geoBurst(x,y,n){if(geoStill())return;for(let i=0;i<n;i++){const a=Math.random()*6.28,s=1.5+Math.random()*4.5;sparks.push({x,y,vx:Math.cos(a)*s,vy:Math.sin(a)*s-2.5,life:1,r:Math.random()*6,c:i%4?"228,178,58":"11,12,9"})}}
function geoConfetti(host,n){if(geoStill())return;const cols=["#e4b23a","#0b0c09","#ecedde","#f0c95c","#4b5638"];
 for(let i=0;i<n;i++){const c=document.createElement("div");c.className="confetti";c.style.left=(Math.random()*GEO.W)+"px";c.style.background=cols[i%cols.length];
  c.animate([{transform:"translateY(0) rotate(0)"},{transform:`translate(${(Math.random()-.5)*260}px,${GEO.H+60+Math.random()*100}px) rotate(${Math.random()*900}deg)`}],{duration:2600+Math.random()*2200,delay:Math.random()*600,easing:"cubic-bezier(.2,.5,.5,1)",fill:"forwards"});host.appendChild(c)}}
function geoTick(now){now=now||performance.now();requestAnimationFrame(tick);if(!GEO.on)return;GEO.n++;const lite=stage.classList.contains("lite"),q=$("qlayer").classList.contains("open");
 if(current==="intro"&&(GEO.g<1||!$("curtain").classList.contains("closed"))){
  if(GEO.g<1){GEO.g=Math.max(0,Math.min(1,(now-GEO.t1)/1700));geoIntro(GEO.t,GEO.g)}
  else if(!lite&&GEO.n%2===0){GEO.t=.16*Math.sin(now/5200);geoIntro(GEO.t,1)}}
 if(!lite&&GEO.n%3===0&&!q){GEO.spin+=.35;const d=geoGlobe(47,GEO.spin);for(const g of GEO.globes)if(g.closest(".screen").id===current)g.firstChild.setAttribute("d",d)}
 cx.clearRect(0,0,GEO.W,GEO.H);
 if(!q&&!lite&&current!=="intro")for(const m of GEO_MOTES){m.y+=m.vy;m.x+=m.vx;m.p+=.02;if(m.y<-.02){m.y=1.02;m.x=Math.random()}if(m.x>1.02)m.x=-.02;
  cx.fillStyle=`rgba(236,237,222,${.16+.16*Math.sin(m.p)})`;cx.beginPath();cx.arc(m.x*GEO.W,m.y*GEO.H,m.r,0,6.28);cx.fill()}
 if(sparks.length){sparks=sparks.filter(s=>s.life>0);for(const s of sparks){s.x+=s.vx;s.y+=s.vy;s.vy+=.13;s.r=(s.r||0)+.09;s.life-=.018;cx.save();cx.translate(s.x,s.y);cx.rotate(s.r);cx.fillStyle=`rgba(${s.c||"228,178,58"},${Math.max(0,Math.min(1,s.life*1.6))})`;cx.beginPath();cx.ellipse(0,0,8,4.4,0,0,6.28);cx.fill();cx.restore()}}}

/* ---------- вопрос перед показом: текст голоса, неразрывные пробелы, короткая подпись темы ---------- */
function geoPrep(o){const m=/^(\d+)-(\d+)$/.exec(o.id||"");if(m){const it=THEMES[m[1]].q[m[2]];if(it&&!it.cat){if(it.say)o.say=it.say;o.eyebrow="Тема "+(+m[1]+1)}else o.eyebrow="Кот в мешке"}
 else if(o.id==="final")o.eyebrow="Финальный вопрос";
 for(const s of [o,...(o.steps||[])])for(const k of ["q","a","n","theme"])if(s[k])s[k]=geoNb(s[k])}

/* ---------- подключение к шаблону ---------- */
if(GEO.doc){
 /* функции рисования шаблона — в плакатном стиле */
 torn=function(){};fit=geoFit;fitText=geoFitText;fitAns=geoFitAns;burst=geoBurst;confetti=geoConfetti;tick=geoTick;movesChart=geoChart;renderResults=geoResults;
 {const show0=show;show=function(id){show0(id);if(id==="intro")geoIntroStart()}}
 {const open0=openQuestion;openQuestion=function(o){geoPrep(o);open0(o);geoNum(o.value);const c=$("qlayer").classList;c.toggle("quiet",!!o.noVoice&&o.time===0);c.toggle("catq",o.art==="cat")}}
 {const board0=renderBoard;renderBoard=function(a){board0(a);document.querySelectorAll("#grid .theme").forEach((t,i)=>{t.querySelector(".cameo").innerHTML=`<img src="${GEO.img["t-"+THEMES[i].art]}" alt="">`;const n=t.querySelector(".nm");n.innerHTML=geoNb(n.innerHTML)})}}
 /* зерно плёнки поверх фотографий */
 {const c=document.createElement("canvas");c.width=c.height=220;const x=c.getContext("2d"),d=x.createImageData(220,220);for(let i=0;i<d.data.length;i+=4){const v=Math.random();d.data[i]=d.data[i+1]=d.data[i+2]=v<.5?0:255;d.data[i+3]=Math.pow(Math.abs(v-.5)*2,2.2)*64}x.putImageData(d,0,0);const st=document.documentElement.style;st.setProperty("--grain",`url(${c.toDataURL()})`);st.setProperty("--flowers",`url(${GEO.img.flowers})`);st.setProperty("--ridge",`url(${GEO.img.ridge})`)}
 Promise.resolve().then(geoInit)}
function geoInit(){const add=(id,where,html)=>$(id).insertAdjacentHTML(where,html),gl=c=>`<svg class="wg ${c||""}" data-globe viewBox="-50 -50 100 100" aria-hidden="true"><path/></svg>`,lines=`<svg class="contours" viewBox="0 0 1600 900" preserveAspectRatio="none" aria-hidden="true">{{CONTOURS}}</svg>`;
 /* сцена */
 add("stage","afterbegin",lines);add("curtain","beforebegin",'<div id="frame"></div>');$("curtain").innerHTML=geoMountains();
 /* заставка */
 $("introCollage").innerHTML=geoWide("hero",1600,860);add("intro","beforeend",`<svg class="geo-w" id="geoTitle" aria-hidden="true"></svg>${gl("l fade")}${gl("r fade")}`);$("intro").appendChild($("rulesBox"));
 {const e=document.querySelector("#intro .eyebrow");e.textContent=e.textContent.replace(/^.*·\s*/,"");for(const id of ["rulesVoice","rulesVoice2"])$(id).textContent="Слушать правила"}
 /* табло */
 $("fsBtn").title="Во весь экран";$("fsBtn").setAttribute("aria-label","Во весь экран");if(!document.documentElement.requestFullscreen)$("fsBtn").hidden=true;
 const fl=document.querySelector("#board .brand .fleur");if(fl)fl.outerHTML=gl();
 /* вопрос */
 document.querySelector(".q-art").insertAdjacentHTML("beforeend",'<svg class="geo-w" id="geoNum" role="img"></svg><div id="geoUnit">баллов</div>');
 document.querySelector("#timer svg").insertAdjacentHTML("afterbegin",'<path class="tg" d="M48 6V90M10 32H86M10 64H86M48 6C22 24 22 72 48 90M48 6C74 24 74 72 48 90"/>');
 const seal=document.querySelector(".ans-card .seal");seal.setAttribute("viewBox","0 0 120 120");seal.innerHTML='<defs><path id="sealP" d="M60 60m-43 0a43 43 0 1 1 86 0a43 43 0 1 1-86 0"/></defs><circle cx="60" cy="60" r="57" fill="none" stroke="currentColor" stroke-width="3.5"/><circle cx="60" cy="60" r="32" fill="none" stroke="currentColor" stroke-width="3"/><path d="M60 28V92M31 49H89M31 71H89M60 28C42 42 42 78 60 92M60 28C78 42 78 78 60 92" fill="none" stroke="currentColor" stroke-width="2.4"/><text font-family="Geo Wide,Arial Black,Arial" font-size="13.5" fill="currentColor"><textPath href="#sealP" textLength="262">ВЕРНО · ВЕРНО · ВЕРНО · </textPath></text>';
 $("nextBtn").addEventListener("click",()=>{if(Q&&Q.step)geoNum("+"+Q.value)});
 /* кот */
 add("catlayer","afterbegin",lines);$("catScene").innerHTML=geoCat();ART.cat=()=>geoCat(true);
 $("catVal").insertAdjacentHTML("afterend",'<span class="t">Передайте вопрос другой&nbsp;команде!</span>');[...document.querySelector(".cat-sub").childNodes].forEach(n=>{if(n.nodeType===3)n.remove()});
 {const oc=openCat;openCat=function(v,n){oc(v,n);$("catVal").textContent=`Вопрос за ${v} баллов`}}
 /* финал */
 add("finallayer","afterbegin",'<canvas id="geoGlobe" width="900" height="900"></canvas><svg class="geo-w" id="geoFin" role="img" aria-label="1000"></svg>');
 $("finalCell").addEventListener("click",()=>{geoFinalRun();geoSign()});$("finalGo").addEventListener("click",geoSign);
 /* итоги */
 add("results","afterbegin",`<div id="geoPhoto">${geoWide("river",860,860)}</div><svg class="geo-w" id="geoRes" aria-hidden="true"></svg>`);
 {const col=$("resList").parentElement,ac=col.querySelector(".actions"),sg=col.querySelector(".sig"),b=document.createElement("div");col.classList.add("col");b.className="bottom";col.appendChild(b);if(sg)b.appendChild(sg);b.appendChild(ac)}
 /* счёт: ширина числа, класс по числу команд */
 {const rs=renderScores;renderScores=function(){rs();const box=$("scores"),n=S.teams.length;for(let i=1;i<7;i++)box.classList.toggle("t"+i,i===n);
   box.querySelectorAll("input.pts").forEach(p=>{const w=()=>p.style.setProperty("--n",Math.max(1,p.value.length));w();p.addEventListener("input",w);p.addEventListener("blur",w)});
   const nm=()=>geoShrink("#scores input.nm",GEO.P?17:14);nm();box.querySelectorAll("input.nm").forEach(i=>i.addEventListener("input",nm))};
  const rq=renderQScore;renderQScore=function(){rq();const n=S.teams.length,P=GEO.P,L=$("qlayer");L.classList.toggle("many-q",n>(P?2:3));L.classList.toggle("tri-q",!P&&n===3);L.classList.toggle("big-v",Q&&Q.value>=1000&&!Q.step);$("qScore").style.setProperty("--cols",P?2:n<=3?n:n===4?2:3);
   if(Q&&Q.step)document.querySelectorAll("#qScore .minus").forEach(m=>{m.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 4L20 20M20 4L4 20"/></svg>';m.setAttribute("aria-label","Неверно, баллы не снимаются")});
   const nm=()=>geoShrink("#qScore .q-team span",GEO.P?16:13);nm();requestAnimationFrame(nm)}}
 {const rs=renderSettings;renderSettings=function(){rs();document.querySelectorAll("#setRows .srow").forEach(r=>r.classList.toggle("wide",r.querySelectorAll("button").length>2))}}
 {const nm=openNamePick;openNamePick=function(k,c){nm(k,c);const p=$("namePick");if(p&&GEO.P){p.style.left="60px";p.style.bottom="330px"}else if(p)p.style.left=Math.min(1600-570,Math.max(50,parseFloat(p.style.left)-45))+"px"}}
 GEO.globes=[...document.querySelectorAll("[data-globe]")];GEO.globes.forEach(g=>g.firstChild.setAttribute("d",geoGlobe(47,12)));
 GEO.on=true;geoRedraw();geoIntroStart();renderScores()}
function geoSign(){document.querySelector(".sign").classList.toggle("inv",$("finallayer").classList.contains("open"))}

const ART={
 globe(){return geoPic("globe",.42)},
 volcano(){return geoPic("volcano",.30)},
 halo(){return geoPic("halo",.30)},
 river(){return geoPic("river",.60)},
 taiga(){return geoPic("taiga",.45)},
 peak(){return geoPic("elbrus",.40)},
 sea(){return geoPic("sea",.52)},
 tundra(){return geoPic("tundra",.62)},
 map(){return geoPic("map",.50)},
 soil(){return geoPic("soil",.30)},
 portrait(){return geoWide("hero",1600,860)},
 school(){return geoPic("map",.50)},
 words(){return geoPic("soil",.30)},
 stage(){return geoPic("river",.60)},
