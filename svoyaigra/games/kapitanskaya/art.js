/* ===================== ИЛЛЮСТРАЦИИ (тушь + небо + листва, по референсам) ===================== */
const AK={ink:"#17222c",stone:"#aab4bb",stoneD:"#7b8791",sky1:"#4a7fa8",sky2:"#9fc3dc",sky3:"#eef5f9",cloud:"#ffffff",leaf:"#c9e47c",leafM:"#8db63e",leafD:"#4f6e22",sand:"#d9b86a",paper:"#f6fafc"};
const frameK=()=>{const v="vg"+(agid++);return `<defs><radialGradient id="${v}" cx=".5" cy=".5" r=".72"><stop offset=".62" stop-color="#17222c" stop-opacity="0"/><stop offset="1" stop-color="#17222c" stop-opacity=".32"/></radialGradient></defs><rect width="400" height="500" fill="url(#${v})"/><rect x="9" y="9" width="382" height="482" fill="none" stroke="#17222c" stroke-width="2" opacity=".6"/><rect x="15" y="15" width="370" height="470" fill="none" stroke="#17222c" stroke-width=".8" opacity=".45"/>${[[15,15,1,1],[385,15,-1,1],[15,485,1,-1],[385,485,-1,-1]].map(([x,y,a,b])=>`<path transform="translate(${x},${y}) scale(${a},${b})" d="M0,26 C0,10 10,0 26,0 M6,34 C4,16 16,4 34,6 M10,12 a2.5,2.5 0 1,0 5,0 a2.5,2.5 0 1,0 -5,0" fill="none" stroke="#17222c" stroke-width="1.3" opacity=".6"/>`).join("")}`};
const sv=(vb,inner)=>`<svg class="svgA" viewBox="${vb}" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" preserveAspectRatio="xMidYMid slice">${inner}${vb==="0 0 400 500"?frameK():""}</svg>`;
const hatchK=(id,c="#17222c",w=.9,g=5)=>`<pattern id="${id}" width="${g}" height="${g}" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><line x1="0" y1="0" x2="0" y2="${g}" stroke="${c}" stroke-width="${w}"/></pattern>`;
let agid=0;const AID=(p)=>p+(agid++);
const skyG=(id)=>`<linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${AK.sky1}"/><stop offset=".62" stop-color="${AK.sky2}"/><stop offset="1" stop-color="${AK.sky3}"/></linearGradient>`;
const stoneP=(id,s=1)=>`<pattern id="${id}" width="${22*s}" height="${14*s}" patternUnits="userSpaceOnUse"><rect width="${22*s}" height="${14*s}" fill="${AK.stone}"/><path d="M0 0H${22*s}M0 ${7*s}H${22*s}M${11*s} 0V${7*s}M${5.5*s} ${7*s}V${14*s}M${16.5*s} ${7*s}V${14*s}" stroke="${AK.ink}" stroke-width="1" fill="none" opacity=".5"/></pattern>`;
const cloud=(x,y,s,cls)=>`<g class="${cls||"drift"}"><path transform="translate(${x},${y}) scale(${s})" d="M0 22 C-6 4 14 -2 22 8 C28 -6 52 -4 54 12 C68 8 76 22 66 30 H4 C-4 30 -8 26 0 22Z" fill="${AK.cloud}" fill-opacity=".92" stroke="${AK.ink}" stroke-width="1.1" stroke-opacity=".45"/></g>`;
const bird=(y,s,d,dur)=>`<g class="fly" style="animation-delay:${d}s;animation-duration:${dur}s"><g transform="translate(0,${y}) scale(${s})"><path class="flap" d="M-12 0Q-6 -9 0 0Q6 -9 12 0" fill="none" stroke="${AK.ink}" stroke-width="1.7" stroke-linecap="round"/></g></g>`;
const leafC=(x,y,r,n,seed=0)=>{let s="";for(let k=0;k<n;k++){const a=(k*137.508+seed*17)*Math.PI/180;const d=r*Math.sqrt((k+.5)/n);const cx=x+d*Math.cos(a),cy=y+d*Math.sin(a)*.75;const rot=(k*47+seed*13)%180-90;const big=k%3===0;s+=`<g transform="translate(${cx.toFixed(1)},${cy.toFixed(1)}) rotate(${rot})"><ellipse class="leaf" style="animation-delay:${(-(k%7)*0.7).toFixed(1)}s" rx="${big?11:7}" ry="${big?5.5:4}" fill="${k%4===0?AK.leafM:AK.leaf}" stroke="${AK.leafD}" stroke-width=".9"/></g>`}return s};

const R1K=(i,s)=>{const x=Math.sin(i*12.9898+s*78.233)*43758.5453;return x-Math.floor(x)};
const leavesFallK=(n,x0,x1,s=1)=>Array.from({length:n},(_,i)=>{const x=(x0+R1K(i,s)*(x1-x0)).toFixed(0),d=(-R1K(i,s+3)*9).toFixed(1),du=(7+R1K(i,s+5)*5).toFixed(1);return `<g transform="translate(${x},-16)"><ellipse class="fallL" style="animation-delay:${d}s;animation-duration:${du}s" rx="5.5" ry="2.8" fill="${i%2?AK.leaf:AK.leafM}" stroke="${AK.leafD}" stroke-width=".7"/></g>`}).join("");
const snowSK=(n,s=1)=>Array.from({length:n},(_,i)=>{const x=(R1K(i,s)*420-10).toFixed(0),d=(-R1K(i,s+2)*8).toFixed(1),du=(5+R1K(i,s+4)*5).toFixed(1),r=(1+R1K(i,s+6)*2.2).toFixed(1);return `<g transform="translate(${x},-10)"><circle class="snowS" style="animation-delay:${d}s;animation-duration:${du}s" r="${r}" fill="#fff" opacity=".9"/></g>`}).join("");
const sparkK=(x,y,s,d)=>`<g transform="translate(${x},${y}) scale(${s})"><path class="spk" style="animation-delay:${d}s" d="M0,-10 Q1.5,-1.5 10,0 Q1.5,1.5 0,10 Q-1.5,1.5 -10,0 Q-1.5,-1.5 0,-10Z" fill="#fff"/></g>`;
const candleK=(x,y,s=1)=>`<g transform="translate(${x},${y}) scale(${s})"><circle class="glowS" cx="0" cy="-46" r="26" fill="#ffe9a8" opacity=".35"/><rect x="-7" y="-34" width="14" height="40" fill="#f6fafc" stroke="${AK.ink}" stroke-width="1.4"/><path d="M0,-34 v-5" stroke="${AK.ink}" stroke-width="1.2"/><path class="flame" d="M0,-56 Q7,-44 0,-38 Q-7,-44 0,-56Z" fill="#ffd54a" stroke="#c98a1a" stroke-width=".6"/><rect x="-14" y="6" width="28" height="5" fill="${AK.stoneD}" stroke="${AK.ink}" stroke-width="1"/></g>`;
const smokeK=(x,y,n)=>Array.from({length:n},(_,i)=>`<circle class="smoke" style="animation-delay:${(-i*0.9).toFixed(1)}s" cx="${x}" cy="${y}" r="6" fill="#dfe9ef" opacity=".5"/>`).join("");
const grassK=(x0,x1,y,n)=>Array.from({length:n},(_,i)=>{const x=x0+(x1-x0)*i/n;return `<path class="sway" style="animation-duration:${(3+R1K(i,9)*2).toFixed(1)}s" d="M${x.toFixed(0)},${y} q-3,-10 -1,-${(10+R1K(i,4)*10).toFixed(0)} M${(x+3).toFixed(0)},${y} q2,-8 5,-${(8+R1K(i,5)*8).toFixed(0)}" stroke="${AK.leafD}" stroke-width="1.4" fill="none"/>`}).join("");

const ART={
 /* Пушкин и повесть: стрельчатое окно в каменной стене, стол, рукопись, перо в чернильнице */
 portrait(){const id=AID("pa");return sv("0 0 400 500",
`<defs>${skyG(id+"s")}${stoneP(id+"p")}${hatchK(id+"h")}</defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
<circle cx="250" cy="150" r="22" fill="#f5fbd8" opacity=".9"/><circle class="glowS" cx="250" cy="150" r="36" fill="#f5fbd8" opacity=".3"/>
${cloud(120,170,.9,"drift")}${bird(140,.8,-3,16)}${bird(118,.6,-9,20)}
<path fill-rule="evenodd" d="M0,0 H400 V500 H0Z M112,334 V196 A88,88 0 0 1 288,196 V334Z" fill="url(#${id}p)" stroke="${AK.ink}" stroke-width="2.4"/>
${Array.from({length:13},(_,k)=>{const a=Math.PI*(1+k/12);return `<path d="M${(200+88*Math.cos(a)).toFixed(1)},${(196+88*Math.sin(a)).toFixed(1)} L${(200+110*Math.cos(a)).toFixed(1)},${(196+110*Math.sin(a)).toFixed(1)}" stroke="${AK.ink}" stroke-width="1.6"/>`}).join("")}
<path d="M90,334 V196 A110,110 0 0 1 310,196 V334" fill="none" stroke="${AK.ink}" stroke-width="1.6"/>
<path d="M200,108 V334 M112,236 H288" stroke="${AK.ink}" stroke-width="3"/>
<polygon class="rayS" points="112,240 288,240 360,380 40,380" fill="#ffffff"/>
<rect x="96" y="334" width="208" height="12" fill="${AK.stone}" stroke="${AK.ink}" stroke-width="2"/>
<rect x="30" y="378" width="340" height="16" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/>
<rect x="44" y="394" width="312" height="106" fill="#2d3a46" stroke="${AK.ink}" stroke-width="2"/>
<rect x="70" y="414" width="110" height="40" fill="none" stroke="#7b8791" stroke-width="1.5"/><rect x="220" y="414" width="110" height="40" fill="none" stroke="#7b8791" stroke-width="1.5"/>
<circle cx="125" cy="434" r="3" fill="#c9e47c"/><circle cx="275" cy="434" r="3" fill="#c9e47c"/>
<path d="M126,378 L132,352 Q166,344 200,352 Q234,344 268,352 L274,378 Q237,370 200,378 Q163,370 126,378Z" fill="${AK.paper}" stroke="${AK.ink}" stroke-width="1.8"/>
<path d="M200,352 V378" stroke="${AK.ink}" stroke-width="1.2"/>
${[0,1,2].map(i=>`<path class="write" pathLength="100" style="animation-delay:${-i*1.4}s" d="M${142},${360+i*5} Q166,${356+i*5} 190,${360+i*5}" fill="none" stroke="${AK.ink}" stroke-width="1.2"/><path class="write" pathLength="100" style="animation-delay:${-i*1.4-.7}s" d="M${210},${360+i*5} Q234,${356+i*5} 258,${360+i*5}" fill="none" stroke="${AK.ink}" stroke-width="1.2"/>`).join("")}
<path d="M300,378 h28 v-14 q0,-8 -14,-8 q-14,0 -14,8z" fill="${AK.ink}"/><ellipse cx="314" cy="357" rx="9" ry="2.5" fill="#3d5a70"/>
<g class="quillK" style="transform-origin:312px 360px">
 <path d="M312,360 L346,272" stroke="${AK.ink}" stroke-width="1.8"/>
 <path d="M340,288 C330,300 322,318 318,336 C330,322 344,304 352,280 C360,262 358,250 350,242 C350,262 346,276 340,288Z" fill="#ffffff" stroke="${AK.ink}" stroke-width="1.4"/>
 <path d="M346,272 L334,308" stroke="${AK.ink}" stroke-width=".8" opacity=".6"/>
</g>
${candleK(80,378,.9)}
${sparkK(150,280,.6,0)}${sparkK(240,300,.5,1.2)}${sparkK(170,140,.7,1.9)}`)},
 /* Маша: анфас в каменной арке, бант, серьги, ветка с листвой */
 lady(){const id=AID("la");const SK="#f6e6da";return sv("0 0 400 500",
`<defs>${skyG(id+"s")}${stoneP(id+"p")}</defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
${cloud(250,96,.9,"drift2")}${cloud(70,150,.7,"drift")}${bird(60,.8,-2,18)}
<path d="M48,500 V220 A152,152 0 0 1 352,220 V500" fill="none" stroke="url(#${id}p)" stroke-width="36"/>
<path d="M30,500 V220 A170,170 0 0 1 370,220 V500 M66,500 V220 A134,134 0 0 1 334,220 V500" fill="none" stroke="${AK.ink}" stroke-width="2"/>
<path d="M186,52 H214 L210,88 H190Z" fill="${AK.stone}" stroke="${AK.ink}" stroke-width="2"/>
<path d="M66,120 C96,110 120,120 140,140" stroke="${AK.leafD}" stroke-width="3" fill="none"/>
<g class="sway" style="animation-duration:6s">${leafC(100,124,46,22,11)}</g>
<path d="M100,500 C104,424 140,392 200,386 C260,392 296,424 300,500Z" fill="#2f4f68" stroke="${AK.ink}" stroke-width="2.4"/>
<path d="M150,500 C156,452 168,420 180,400 M250,500 C244,452 232,420 220,400 M200,500 V410" stroke="#1d3446" stroke-width="2" fill="none"/>
<path d="M184,330 H216 V392 H184Z" fill="${SK}" stroke="${AK.ink}" stroke-width="2"/>
<path d="M156,392 Q164,404 172,394 Q180,406 188,396 Q196,408 204,396 Q212,406 220,394 Q228,404 236,394 Q240,402 246,394 L244,388 Q200,402 154,388Z" fill="#ffffff" stroke="${AK.ink}" stroke-width="1.4"/>
<circle cx="200" cy="372" r="5" fill="#c9e47c" stroke="${AK.ink}" stroke-width="1.2"/><path d="M190,352 Q200,368 210,352" fill="none" stroke="${AK.ink}" stroke-width="1"/>
<ellipse cx="200" cy="292" rx="44" ry="54" fill="${SK}" stroke="${AK.ink}" stroke-width="2.2"/>
<path d="M154,306 C144,228 176,214 200,214 C224,214 256,228 246,306 C242,262 226,244 200,246 C174,244 158,262 154,306Z" fill="#2b2420" stroke="${AK.ink}" stroke-width="2"/>
<path d="M200,216 V246" stroke="#5a4a40" stroke-width="1.4"/>
<path d="M170,236 C176,226 188,222 198,222 M230,236 C224,226 212,222 202,222" stroke="#5a4a40" stroke-width="1.2" fill="none"/>
<circle cx="200" cy="208" r="20" fill="#2b2420" stroke="${AK.ink}" stroke-width="2"/>
<g class="pulseS"><path d="M200,196 C186,180 166,184 168,198 C170,210 188,206 200,198Z M200,196 C214,180 234,184 232,198 C230,210 212,206 200,198Z" fill="${AK.leaf}" stroke="${AK.leafD}" stroke-width="1.6"/><circle cx="200" cy="197" r="5" fill="${AK.leafM}" stroke="${AK.leafD}" stroke-width="1.2"/></g>
<path d="M176,280 q10,-6 20,0 M204,280 q10,-6 20,0" stroke="${AK.ink}" stroke-width="2" fill="none"/>
<ellipse cx="186" cy="294" rx="3.4" ry="4.2" fill="${AK.ink}"/><ellipse cx="214" cy="294" rx="3.4" ry="4.2" fill="${AK.ink}"/>
<circle cx="187.2" cy="292.6" r="1.1" fill="#fff"/><circle cx="215.2" cy="292.6" r="1.1" fill="#fff"/>
<path d="M180,290 l-4,-3 M220,290 l4,-3" stroke="${AK.ink}" stroke-width="1.2"/>
<path d="M200,298 q-3,10 0,13 q3,1 5,-1" stroke="${AK.ink}" stroke-width="1.4" fill="none"/>
<path d="M191,322 Q200,328 209,322 Q200,320 191,322Z" fill="#d97a7a" stroke="#a24e4e" stroke-width="1"/>
<ellipse cx="176" cy="312" rx="8" ry="5" fill="#f2b0b0" opacity=".6"/><ellipse cx="224" cy="312" rx="8" ry="5" fill="#f2b0b0" opacity=".6"/>
${[155,245].map(x=>`<circle cx="${x}" cy="312" r="2.6" fill="#e6f2b0" stroke="${AK.ink}"/><g class="sway" style="transform-origin:${x}px 314px;transform-box:view-box"><path d="M${x},314 v7" stroke="${AK.ink}"/><circle cx="${x}" cy="324" r="3.6" fill="#9fd0ef" stroke="${AK.ink}"/></g>`).join("")}
${leavesFallK(6,60,340,2)}${sparkK(300,170,.8,.4)}${sparkK(100,300,.6,1.3)}`)},
 /* Учителя и дядька: стол, стопка книг со свечой, песочные часы, чернильница с пером */
 school(){const id=AID("sc");return sv("0 0 400 500",
`<defs>${skyG(id+"s")}${stoneP(id+"p",.8)}</defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
<rect width="400" height="500" fill="url(#${id}p)" opacity=".18"/>
${cloud(40,70,.8,"drift")}${cloud(250,110,.6,"drift2")}${bird(60,.7,-6,18)}
${["А","Б","В","a","b","c"].map((c,i)=>`<text class="floatT" style="animation-delay:${-i*0.8}s" x="${66+i*30}" y="${226+Math.abs(i-2.5)*6}" text-anchor="middle" font-family="Prata,serif" font-size="22" fill="${AK.ink}">${c}</text>`).join("")}
<rect x="20" y="384" width="360" height="16" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/>
<path d="M40,400 V500 M360,400 V500" stroke="${AK.ink}" stroke-width="10"/>
${[["#2d3a46",44,198],["#4f6e22",52,182],["#6f8fa8",40,206]].map(([c,x,w],i)=>{const y=354-i*30;return `<rect x="${x}" y="${y}" width="${w}" height="30" rx="3" fill="${c}" stroke="${AK.ink}" stroke-width="2"/><path d="M${x+18},${y} V${y+30} M${x+w-18},${y} V${y+30}" stroke="#e6f2c4" stroke-width="2" opacity=".7"/><rect x="${x+w/2-24}" y="${y+9}" width="48" height="12" fill="#e6f2c4" stroke="${AK.ink}" stroke-width="1"/>`}).join("")}
${candleK(140,294,.85)}
<rect x="262" y="226" width="76" height="10" rx="2" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/>
<rect x="262" y="374" width="76" height="10" rx="2" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/>
<path d="M270,236 V374 M330,236 V374" stroke="${AK.ink}" stroke-width="4"/>
<path d="M278,236 C278,282 298,296 300,305 C302,296 322,282 322,236Z M278,374 C278,328 298,314 300,305 C302,314 322,328 322,374Z" fill="#eef5f9" fill-opacity=".75" stroke="${AK.ink}" stroke-width="2"/>
<path d="M286,262 C290,284 298,296 300,304 C302,296 310,284 314,262Z" fill="${AK.sand}"/>
<path d="M282,373 Q300,340 318,373Z" fill="${AK.sand}"/>
<rect class="sandFall" x="299" y="304" width="2.4" height="40" fill="${AK.sand}"/>
<path d="M226,384 h26 v-14 q0,-8 -13,-8 q-13,0 -13,8z" fill="${AK.ink}"/>
<g class="quillK" style="transform-origin:239px 364px"><path d="M239,364 L262,300" stroke="${AK.ink}" stroke-width="1.6"/><path d="M257,314 C250,326 246,338 244,350 C252,340 262,326 266,310 C270,296 268,286 262,280 C262,296 260,306 257,314Z" fill="#fff" stroke="${AK.ink}" stroke-width="1.2"/></g>
${sparkK(340,180,.7,.6)}${sparkK(60,440,.5,1.5)}`)},
 /* Пугачёв: казак в папахе, борода, кафтан с галунами, костёр, знамя, метель */
 pugachev(){const id=AID("pu");const SK="#ead8c8";return sv("0 0 400 500",
`<defs><linearGradient id="${id}s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0f1d28"/><stop offset=".55" stop-color="#2d5878"/><stop offset="1" stop-color="#7fa9c4"/></linearGradient><radialGradient id="${id}f" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="#ffcf6a" stop-opacity=".8"/><stop offset="1" stop-color="#ff8a2c" stop-opacity="0"/></radialGradient></defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
${[...Array(26)].map((_,k)=>`<circle class="twinkle" style="animation-delay:${((k*0.37)%2.6).toFixed(2)}s" cx="${(k*71)%400}" cy="${(k*37)%170}" r="${k%3?0.9:1.6}" fill="#fff"/>`).join("")}
${cloud(-10,110,1.1,"drift")}${cloud(250,140,.9,"drift2")}
<path d="M330,500 V110" stroke="${AK.ink}" stroke-width="4"/><circle cx="330" cy="106" r="5" fill="#e6f2b0" stroke="${AK.ink}" stroke-width="1.5"/>
<path class="banner" d="M332,116 Q358,126 384,114 L380,172 Q356,182 332,170Z" fill="${AK.leaf}" stroke="${AK.leafD}" stroke-width="1.6"/>
<path d="M96,500 C100,410 132,374 200,368 C268,374 300,410 304,500Z" fill="#7a2a22" stroke="${AK.ink}" stroke-width="2.4"/>
<path d="M200,368 V500" stroke="${AK.ink}" stroke-width="2"/>
${[0,1,2,3].map(i=>`<path d="M172,${400+i*22} H228" stroke="#e6f2b0" stroke-width="3"/><circle cx="172" cy="${400+i*22}" r="3.4" fill="#e6f2b0" stroke="${AK.ink}"/><circle cx="228" cy="${400+i*22}" r="3.4" fill="#e6f2b0" stroke="${AK.ink}"/>`).join("")}
<path d="M120,470 Q200,486 280,470 L282,486 Q200,500 118,486Z" fill="${AK.leafM}" stroke="${AK.ink}" stroke-width="1.6"/>
<path d="M184,318 H216 V370 H184Z" fill="${SK}" stroke="${AK.ink}" stroke-width="2"/>
<ellipse cx="200" cy="284" rx="40" ry="48" fill="${SK}" stroke="${AK.ink}" stroke-width="2.2"/>
<path d="M162,282 C162,342 184,372 200,374 C216,372 238,342 238,282 C230,312 216,320 200,320 C184,320 170,312 162,282Z" fill="#3a2b22" stroke="${AK.ink}" stroke-width="2"/>
<path d="M180,306 Q190,298 200,304 Q210,298 220,306 Q210,312 200,308 Q190,312 180,306Z" fill="#3a2b22" stroke="${AK.ink}" stroke-width="1.4"/>
<path d="M176,268 q10,-7 20,-2 M204,266 q10,-5 20,2" stroke="${AK.ink}" stroke-width="3" fill="none" stroke-linecap="round"/>
<ellipse cx="187" cy="280" rx="3" ry="3.6" fill="${AK.ink}"/><ellipse cx="213" cy="280" rx="3" ry="3.6" fill="${AK.ink}"/>
<path d="M200,284 q-6,12 -1,16 q4,2 7,-1" stroke="${AK.ink}" stroke-width="1.6" fill="none"/>
<path d="M156,252 L164,172 Q200,150 236,172 L244,252Z" fill="#1b2630" stroke="${AK.ink}" stroke-width="2.2"/>
<path d="M170,168 Q200,144 230,168 Q214,180 200,178 Q186,180 170,168Z" fill="#7a2a22" stroke="${AK.ink}" stroke-width="1.6"/>
${Array.from({length:46},(_,k)=>{const x=162+R1K(k,3)*76,y=184+R1K(k,4)*58;return `<path d="M${x.toFixed(0)},${y.toFixed(0)} l${(R1K(k,5)*4-2).toFixed(1)},-6" stroke="#4a5b68" stroke-width="1.3"/>`}).join("")}
<rect x="150" y="238" width="100" height="20" rx="6" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/>
${Array.from({length:16},(_,k)=>`<path d="M${154+k*6},256 l2,-14" stroke="#5f7180" stroke-width="1.3"/>`).join("")}
<ellipse cx="78" cy="488" rx="78" ry="26" fill="url(#${id}f)"/>
<path d="M44,494 L112,478 M44,478 L112,494" stroke="#4a3020" stroke-width="7" stroke-linecap="round"/>
<path class="flame" d="M56,486 C52,460 66,448 70,430 C78,450 92,454 98,474 C100,482 96,488 92,488Z" fill="#ff8a2c"/>
<path class="flame" style="animation-delay:-.4s" d="M64,486 C62,468 72,460 76,446 C82,462 90,468 90,486Z" fill="#ffd54a"/>
${[...Array(8)].map((_,k)=>`<circle class="ember" style="--dx:${(k%2?14:-12)}px;animation-delay:${(-k*0.45).toFixed(2)}s" cx="${64+k*3}" cy="452" r="2" fill="#ffd27a"/>`).join("")}
${smokeK(76,430,4)}${snowSK(24,3)}`)},
 /* Белогорская крепость: башня с луковичным куполом, стены с зубцами, дерево, холм */
 stage(){const id=AID("st");return sv("0 0 400 500",
`<defs>${skyG(id+"s")}${stoneP(id+"p")}${hatchK(id+"h")}</defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
${cloud(-14,50,1.2,"drift")}${cloud(250,80,1,"drift2")}
${bird(54,1,-4,20)}${bird(92,.7,-11,24)}${bird(30,.6,-17,26)}
<path d="M0,452 C80,436 160,444 200,440 C260,436 330,446 400,440 V500 H0Z" fill="${AK.leafM}" stroke="${AK.ink}" stroke-width="2"/>
<rect x="30" y="360" width="122" height="88" fill="url(#${id}p)" stroke="${AK.ink}" stroke-width="2.2"/>
<rect x="248" y="360" width="122" height="88" fill="url(#${id}p)" stroke="${AK.ink}" stroke-width="2.2"/>
${[0,1,2,3,4].map(i=>`<rect x="${30+i*25}" y="346" width="14" height="14" fill="${AK.stone}" stroke="${AK.ink}" stroke-width="1.6"/><rect x="${258+i*25}" y="346" width="14" height="14" fill="${AK.stone}" stroke="${AK.ink}" stroke-width="1.6"/>`).join("")}
${[60,90,120,278,308,338].map(x=>`<rect x="${x-3}" y="384" width="6" height="22" rx="3" fill="${AK.ink}"/>`).join("")}
<rect x="320" y="360" width="50" height="88" fill="url(#${id}h)" opacity=".45"/>
<path d="M40,346 V300" stroke="${AK.ink}" stroke-width="2.4"/><path class="banner" d="M41,302 Q54,306 66,300 L64,318 Q52,324 41,318Z" fill="${AK.leaf}" stroke="${AK.leafD}" stroke-width="1.2"/>
<rect x="150" y="170" width="100" height="280" fill="url(#${id}p)" stroke="${AK.ink}" stroke-width="2.4"/>
<rect x="222" y="170" width="28" height="280" fill="url(#${id}h)" opacity=".5"/>
<rect x="144" y="226" width="112" height="10" fill="${AK.stoneD}" stroke="${AK.ink}" stroke-width="2"/>
<rect x="144" y="320" width="112" height="8" fill="${AK.stoneD}" stroke="${AK.ink}" stroke-width="2"/>
${[0,1,2].map(c=>`<path d="M${166+c*28},${300} v-34 q8,-12 16,0 v34z" fill="${AK.ink}"/>`).join("")}
<path class="lit" d="M196,298 v-30 q4,-6 8,0 v30z" fill="#f2df86"/>
<path d="M178,450 V386 Q178,362 200,362 Q222,362 222,386 V450Z" fill="#4a3020" stroke="${AK.ink}" stroke-width="2.4"/>
<path d="M189,450 V370 M200,450 V362 M211,450 V370" stroke="#2d1d12" stroke-width="1.4"/>
<circle cx="214" cy="410" r="2.5" fill="#e6f2b0"/>
<rect x="162" y="110" width="76" height="60" fill="url(#${id}p)" stroke="${AK.ink}" stroke-width="2.2"/>
${[0,1,2].map(c=>`<path d="M${170+c*22},168 v-32 q7,-11 14,0 v32z" fill="${AK.ink}"/>`).join("")}
<path class="sway" style="transform-origin:199px 140px;transform-box:view-box" d="M193,146 Q193,138 199,138 Q205,138 205,146 L207,152 H191Z" fill="#c9e47c" stroke="${AK.ink}" stroke-width="1.2"/>
<path d="M162,110 C162,82 186,74 200,50 C214,74 238,82 238,110Z" fill="${AK.stone}" stroke="${AK.ink}" stroke-width="2.2"/>
<path d="M200,50 C214,74 238,82 238,110 H210 C214,86 206,70 200,50Z" fill="url(#${id}h)" opacity=".55"/>
<path d="M200,50 V16 M188,28 H212 M190,40 L210,36" stroke="${AK.ink}" stroke-width="3" stroke-linecap="round"/>
<path d="M58,500 C62,440 66,380 84,330 C90,312 96,296 98,280 C102,300 100,318 96,336 C86,384 84,440 84,500Z" fill="#2b2420" stroke="${AK.ink}" stroke-width="2"/>
<path d="M88,350 C70,334 56,318 46,296 M92,316 C108,300 122,292 136,290" stroke="#2b2420" stroke-width="5" fill="none" stroke-linecap="round"/>
<g class="sway">${leafC(96,250,64,34,5)}</g>
<g class="sway" style="animation-duration:7.5s">${leafC(48,292,34,14,21)}${leafC(138,288,30,12,9)}</g>
${Array.from({length:22},(_,i)=>{const x=10+i*18+(i%3)*4,h=8+(i%4)*3;return `<path d="M${x},${450+(i%2)*3} q-2,-${h} -6,-${h+2} M${x},${450+(i%2)*3} q2,-${h-2} 6,-${h}" stroke="${AK.leafD}" stroke-width="1.6" fill="none" stroke-linecap="round"/>`}).join("")}
${leavesFallK(5,40,380,7)}${sparkK(300,150,.7,.2)}`)},
 /* Эпиграф: свиток на валиках в арке, печать, перо */
 words(){const id=AID("wo");return sv("0 0 400 500",
`<defs>${skyG(id+"s")}${stoneP(id+"p")}<linearGradient id="${id}r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6fafc"/><stop offset="1" stop-color="#d6e4ed"/></linearGradient><linearGradient id="${id}w" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7b8791"/><stop offset=".5" stop-color="#c9d3da"/><stop offset="1" stop-color="#5a6670"/></linearGradient></defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
${cloud(40,50,.9,"drift")}${cloud(260,70,.7,"drift2")}${bird(40,.7,-7,18)}
<path d="M44,500 V200 A156,156 0 0 1 356,200 V500" fill="none" stroke="url(#${id}p)" stroke-width="32"/>
<path d="M28,500 V200 A172,172 0 0 1 372,200 V500 M60,500 V200 A140,140 0 0 1 340,200 V500" fill="none" stroke="${AK.ink}" stroke-width="2"/>
<rect x="84" y="150" width="232" height="230" fill="url(#${id}r)" stroke="${AK.ink}" stroke-width="2"/>
<path d="M96,150 V380 M304,150 V380" stroke="${AK.ink}" stroke-width=".8" opacity=".35"/>
<rect x="68" y="138" width="264" height="18" rx="9" fill="url(#${id}w)" stroke="${AK.ink}" stroke-width="2"/>
<rect x="68" y="374" width="264" height="18" rx="9" fill="url(#${id}w)" stroke="${AK.ink}" stroke-width="2"/>
${[60,340].map(x=>`<circle cx="${x}" cy="147" r="9" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/><circle cx="${x}" cy="383" r="9" fill="#3b4a57" stroke="${AK.ink}" stroke-width="2"/>`).join("")}
<text class="tw" style="animation-delay:.3s" x="200" y="212" text-anchor="middle" font-family="Prata,serif" font-size="34" fill="${AK.ink}">Береги</text>
<text class="tw" style="animation-delay:.9s" x="200" y="256" text-anchor="middle" font-family="Prata,serif" font-size="34" fill="${AK.ink}">честь</text>
<text class="tw" style="animation-delay:1.5s" x="200" y="300" text-anchor="middle" font-family="Prata,serif" font-size="34" fill="${AK.ink}">смолоду</text>
<path class="write" pathLength="100" style="animation-delay:2s" d="M130,322 C160,314 180,330 200,322 C220,314 240,330 270,322" stroke="${AK.ink}" stroke-width="1.6" fill="none"/>
<text class="tw" style="animation-delay:2.4s" x="200" y="350" text-anchor="middle" font-family="Cormorant Garamond,serif" font-style="italic" font-size="17" fill="${AK.ink}">эпиграф к повести</text>
<path d="M186,404 L176,452 L190,442 L200,456 L200,404Z M214,404 L224,452 L210,442 L200,456 L200,404Z" fill="#2f6f98" stroke="${AK.ink}" stroke-width="1.6"/>
<g class="pulseS"><circle cx="200" cy="404" r="24" fill="#2f6f98" stroke="#173b54" stroke-width="2.4"/><circle cx="200" cy="404" r="17" fill="none" stroke="#bfe0f2" stroke-width="1.2" stroke-dasharray="2 2"/><text x="200" y="412" text-anchor="middle" font-family="Prata,serif" font-size="22" fill="#eef5f9">П</text></g>
<g class="quillK" style="transform-origin:300px 470px"><path d="M300,470 L352,404" stroke="${AK.ink}" stroke-width="1.6"/><path d="M342,418 C334,428 326,440 320,452 C332,444 346,432 354,418 C362,404 364,394 358,386 C356,400 350,410 342,418Z" fill="#fff" stroke="${AK.ink}" stroke-width="1.2"/></g>
${sparkK(110,120,.8,.3)}${sparkK(300,110,.6,1.2)}${sparkK(70,430,.5,2)}`)},
 /* Ротонда (по фото-референсу 2): взгляд вверх сквозь круглый двор, листва, звёзды, «1000» */
 rotunda(){const id=AID("ro");const C=[200,200];
 const win=(r,n,sz,off)=>Array.from({length:n},(_,k)=>{const a=(k*360/n+off)*Math.PI/180,x=C[0]+r*Math.cos(a),y=C[1]+r*Math.sin(a)*1.05;const lit=k%5===2;return `<g transform="translate(${x.toFixed(1)},${y.toFixed(1)}) rotate(${(k*360/n+off+90).toFixed(1)}) scale(${sz})"><path ${lit?'class="lit" ':''}d="M-7,12 v-13 q7,-11 14,0 v13z" fill="${lit?"#f2df86":AK.ink}"/><path d="M-10,14 H10" stroke="${AK.ink}" stroke-width="1.2"/></g>`}).join("");
 return sv("0 0 400 500",
`<defs><radialGradient id="${id}n" cx=".5" cy=".45" r=".6"><stop offset="0" stop-color="#3a4d5c"/><stop offset="1" stop-color="#121c24"/></radialGradient><radialGradient id="${id}g"><stop offset="0" stop-color="#c9e47c" stop-opacity=".55"/><stop offset="1" stop-color="#c9e47c" stop-opacity="0"/></radialGradient><clipPath id="${id}c"><ellipse cx="200" cy="200" rx="146" ry="152"/></clipPath>${stoneP(id+"p",.8)}</defs>
<rect width="400" height="500" fill="#dfe6ea"/>
<rect width="400" height="500" fill="url(#${id}p)" opacity=".35"/>
${Array.from({length:24},(_,k)=>{const a=(k*15+7.5)*Math.PI/180;return `<path d="M${(200+150*Math.cos(a)).toFixed(1)},${(200+156*Math.sin(a)).toFixed(1)} L${(200+420*Math.cos(a)).toFixed(1)},${(200+430*Math.sin(a)).toFixed(1)}" stroke="${AK.ink}" stroke-width=".9" opacity=".55"/>`}).join("")}
<ellipse cx="200" cy="200" rx="192" ry="200" fill="none" stroke="${AK.ink}" stroke-width="1.6"/>
<ellipse cx="200" cy="200" rx="250" ry="262" fill="none" stroke="${AK.ink}" stroke-width="1.6"/>
${win(172,24,1,0)}${win(222,24,1.5,7.5)}${win(290,30,2,0)}
<ellipse cx="200" cy="200" rx="146" ry="152" fill="url(#${id}n)" stroke="${AK.ink}" stroke-width="3"/>
<g clip-path="url(#${id}c)">
 ${Array.from({length:60},(_,k)=>`<circle class="twinkle" style="animation-delay:${((k*0.29)%2.6).toFixed(2)}s" cx="${(60+R1K(k,1)*280).toFixed(0)}" cy="${(50+R1K(k,2)*300).toFixed(0)}" r="${k%4?0.8:1.5}" fill="#fff"/>`).join("")}
 <g class="shoot"><path d="M90,90 l-34,-14" stroke="#fff" stroke-width="1.6" stroke-linecap="round"/><circle cx="90" cy="90" r="2" fill="#fff"/></g>
 <circle class="glowS" cx="200" cy="206" r="92" fill="url(#${id}g)"/>
 <text x="200" y="222" text-anchor="middle" font-family="Prata,serif" font-size="60" fill="#ffffff" stroke="#17222c" stroke-width="1.4" paint-order="stroke">1000</text>
 <text x="200" y="244" text-anchor="middle" font-family="Montserrat,Arial" font-size="10" letter-spacing="4" fill="#eef5f9" stroke="#17222c" stroke-width=".6" paint-order="stroke">БАЛЛОВ</text>
 ${sparkK(150,150,.9,0)}${sparkK(262,176,.7,.9)}${sparkK(232,262,.6,1.7)}
</g>
<path d="M28,500 C40,400 70,330 112,262 C116,232 108,182 100,126" stroke="${AK.ink}" stroke-width="9" fill="none" stroke-linecap="round"/>
<path d="M112,262 C170,318 250,322 330,300 M108,200 C96,170 86,150 64,140 M100,136 C170,92 250,84 300,90" stroke="${AK.ink}" stroke-width="3.5" fill="none" stroke-linecap="round"/>
<g class="sway" style="animation-duration:7s">${leafC(110,120,80,40,3)}</g>
<g class="sway" style="animation-duration:8.5s">${leafC(300,96,70,34,8)}</g>
<g class="sway" style="animation-duration:6.5s">${leafC(330,300,50,20,13)}</g>
<g class="sway" style="animation-duration:9s">${leafC(70,300,50,18,17)}</g>
${leavesFallK(8,40,380,11)}
<g transform="translate(200,452) scale(.9)"><path d="M-30,10 H30 M-30,10 v8 M30,10 v8 M-24,10 v-14 M24,10 v-14 M-30,-4 H30" stroke="${AK.ink}" stroke-width="2" fill="none"/><path d="M-6,-4 Q-7,-26 0,-30 Q7,-26 6,-4Z" fill="${AK.ink}"/><circle cy="-35" r="5.5" fill="${AK.ink}"/></g>
${bird(330,.7,-6,20)}`)},
 /* Значок 1000: орден на ленте — эмаль, бусины, венок, лучи, блик */
 gold(){const id=AID("go");const C=262;
 const beads=Array.from({length:48},(_,k)=>{const a=k*7.5*Math.PI/180;return `<circle cx="${(200+170*Math.cos(a)).toFixed(1)}" cy="${(C+170*Math.sin(a)).toFixed(1)}" r="3.4" fill="#f5fbd8" stroke="${AK.ink}" stroke-width="1"/>`}).join("");
 const rays=Array.from({length:24},(_,k)=>{const a1=(k*15-3.5)*Math.PI/180,a2=(k*15+3.5)*Math.PI/180;return `<path d="M200,${C} L${(200+340*Math.cos(a1)).toFixed(0)},${(C+340*Math.sin(a1)).toFixed(0)} L${(200+340*Math.cos(a2)).toFixed(0)},${(C+340*Math.sin(a2)).toFixed(0)}Z" fill="#ffffff" opacity="${k%2?.16:.3}"/>`}).join("");
 const guil=Array.from({length:30},(_,k)=>`<ellipse cx="200" cy="${C}" rx="112" ry="40" fill="none" stroke="#9fd0ef" stroke-width=".6" opacity=".35" transform="rotate(${k*6} 200 ${C})"/>`).join("");
 return sv("0 0 400 500",`<defs>${skyG(id+"s")}<linearGradient id="${id}g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f5fbd8"/><stop offset=".45" stop-color="#b9d15a"/><stop offset="1" stop-color="#4f6a22"/></linearGradient><radialGradient id="${id}e" cx=".4" cy=".35" r=".75"><stop offset="0" stop-color="#3f7fae"/><stop offset=".7" stop-color="#1d4a68"/><stop offset="1" stop-color="#0f2a3c"/></radialGradient><clipPath id="${id}c"><circle cx="200" cy="${C}" r="184"/></clipPath><linearGradient id="${id}r" x1="0" x2="1"><stop offset="0" stop-color="#2f6f98"/><stop offset=".22" stop-color="#2f6f98"/><stop offset=".22" stop-color="#eef5f9"/><stop offset=".32" stop-color="#eef5f9"/><stop offset=".32" stop-color="#2f6f98"/><stop offset=".68" stop-color="#2f6f98"/><stop offset=".68" stop-color="#eef5f9"/><stop offset=".78" stop-color="#eef5f9"/><stop offset=".78" stop-color="#2f6f98"/></linearGradient></defs>
<rect width="400" height="500" fill="url(#${id}s)"/>
<g class="spinS" style="transform-origin:200px ${C}px;transform-box:view-box">${rays}</g>
${cloud(-20,430,1.2,"drift")}${cloud(260,450,1,"drift2")}
<path d="M128,-10 L168,112 L200,98 L232,112 L272,-10Z" fill="url(#${id}r)" stroke="${AK.ink}" stroke-width="2.2"/>
<circle cx="206" cy="${C+8}" r="186" fill="#0b1620" opacity=".25"/>
<circle cx="200" cy="${C}" r="184" fill="url(#${id}g)" stroke="${AK.ink}" stroke-width="3.5"/>
<circle cx="200" cy="${C}" r="176" fill="none" stroke="${AK.ink}" stroke-width="1"/>
${beads}
<circle cx="200" cy="${C}" r="158" fill="url(#${id}e)" stroke="${AK.ink}" stroke-width="3"/>
${guil}
${wreath(200,C,140)}
<circle cx="200" cy="${C}" r="88" fill="#0f2a3c" opacity=".6"/>
<text x="200" y="${C+26}" text-anchor="middle" font-family="Prata,serif" font-size="80" fill="#ffffff" stroke="${AK.ink}" stroke-width="6" paint-order="stroke">1000</text>
<text x="200" y="${C+26}" text-anchor="middle" font-family="Prata,serif" font-size="80" fill="none" stroke="#c9e47c" stroke-width="1">1000</text>
<text x="200" y="${C+56}" text-anchor="middle" font-family="Montserrat,Arial" font-size="12" font-weight="700" letter-spacing="6" fill="#c9e47c">БАЛЛОВ</text>
<g clip-path="url(#${id}c)"><g transform="rotate(20 200 ${C})"><rect class="sheen" x="-200" y="40" width="70" height="460" fill="#ffffff" opacity=".22"/></g></g>
${sparkK(110,170,1.1,0)}${sparkK(300,190,.9,.8)}${sparkK(270,380,.7,1.6)}${sparkK(60,330,.8,1.1)}${sparkK(345,80,.7,.4)}`)},
