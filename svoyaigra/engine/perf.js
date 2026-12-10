
/* ===================== ПРОИЗВОДИТЕЛЬНОСТЬ: лёгкие эффекты ===================== */
/* S.perf: "auto" (по умолчанию — замер плавности и автопереключение), "full", "lite" */
const PERF={motes0:typeof motes!=="undefined"?motes.slice():[],auto:false,checks:0};
function perfApply(){const lite=S.perf==="lite"||(S.perf!=="full"&&PERF.auto);$("stage").classList.toggle("lite",lite);
 if(typeof motes!=="undefined"){const n=lite?Math.min(40,PERF.motes0.length):PERF.motes0.length;motes.splice(0,motes.length,...PERF.motes0.slice(0,n))}}
function perfMeasure(ms){return new Promise(res=>{let n=0;const t0=performance.now();function f(t){n++;if(t-t0<ms)requestAnimationFrame(f);else res(n*1000/(t-t0))}requestAnimationFrame(f)})}
async function perfCheck(){if(S.perf!=="auto"||PERF.auto||document.hidden||PERF.checks>=4)return;PERF.checks++;const fps=await perfMeasure(2000);
 if(fps<42&&S.perf==="auto"&&!document.hidden){PERF.auto=true;perfApply();toast("Компьютер не успевает — включены лёгкие эффекты (Настройки → Эффекты)")}}
(function(){if(S.perf==null)S.perf="auto";perfApply();setTimeout(perfCheck,3500);
 // повторный замер на табло и при первом вопросе
 new MutationObserver(()=>{if($("board").classList.contains("active"))setTimeout(perfCheck,2500)}).observe($("board"),{attributes:true,attributeFilter:["class"]});
 new MutationObserver(()=>{if($("qlayer").classList.contains("open"))setTimeout(perfCheck,1800)}).observe($("qlayer"),{attributes:true,attributeFilter:["class"]});
 // табло и фон под открытым вопросом / котом / финалом — на паузу
 const ov=["qlayer","catlayer","finallayer"].map(id=>$(id)).filter(Boolean),upd=()=>$("stage").classList.toggle("ovl",ov.some(e=>e.classList.contains("open")));
 ov.forEach(e=>new MutationObserver(upd).observe(e,{attributes:true,attributeFilter:["class"]}));upd()})();
