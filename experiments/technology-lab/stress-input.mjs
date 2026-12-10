import {chromium} from '@playwright/test';
import {writeFileSync,mkdirSync} from 'node:fs';
import assert from 'node:assert/strict';
const targets=[['html','vanilla.html'],['react','react.html'],['vue','vue.html'],['intraweb','intraweb/Lab/index.html'],['intraweb-mega','intraweb-mega/Lab/index.html'],['react-dom-draft','react.html?draft=dom'],['vue-dom-draft','vue.html?draft=dom']];
const out='dist/input-stress';mkdirSync(out,{recursive:true});
const initial=('Длинная заметка LIFE OS. План на день, задачи и наблюдения.\n').repeat(350);
const sample='A quick note for LIFE OS. '.repeat(3).slice(0,60);
const metrics=['TaskDuration','ScriptDuration','LayoutDuration','RecalcStyleDuration','JSHeapUsedSize','Nodes'];
const pct=(xs,p)=>{const a=xs.filter(Number.isFinite).sort((a,b)=>a-b);return a.length?Math.round(a[Math.min(a.length-1,Math.ceil(p*a.length)-1)]*1000)/1000:null;};
const stats=xs=>({n:xs.filter(Number.isFinite).length,p50:pct(xs,.5),p95:pct(xs,.95),max:pct(xs,1)});
const results=[],failures=[];
const browser=await chromium.launch();
for(let round=0;round<3;round++)for(let offset=0;offset<targets.length;offset++)for(const rate of (round%2?[4,1]:[1,4])){
 const [name,path]=targets[(round+offset)%targets.length],iw=name.startsWith('intraweb');
 const context=await browser.newContext({viewport:{width:1280,height:800},serviceWorkers:'block'});
 const page=await context.newPage(),errors=[],network=[];
 page.on('pageerror',e=>errors.push(String(e)));page.on('response',x=>{if(x.status()>=400)network.push(x.status()+' '+x.url())});
 try{
  await page.goto('http://127.0.0.1:4173/'+path+(path.includes('?')?'&':'?')+'profile=1');
  await page.locator('html[data-ready=true]').waitFor({state:'attached',timeout:30000});
  if(name==='intraweb-mega')assert(await page.evaluate(()=>performance.getEntriesByType('resource').some(e=>e.name.includes('IntraWebMega.js'))&&!performance.getEntriesByType('resource').some(e=>e.name.includes('/Controls/Edit.js'))),'Mega fallback');
  const selector=iw?'#BodyEdit':'#body',field=page.locator(selector),timer=page.locator(iw?'#TimerButton':'#timer'),clock=page.locator(iw?'#ClockText':'#clock'),save=page.locator(iw?'#SaveButton':'#save');
  const cdp=await context.newCDPSession(page);await cdp.send('Performance.enable');await cdp.send('Emulation.setCPUThrottlingRate',{rate});
  const measure=async()=>Object.fromEntries((await cdp.send('Performance.getMetrics')).metrics.filter(m=>metrics.includes(m.name)).map(m=>[m.name,m.value]));
  await page.evaluate(sel=>{
   const field=document.querySelector(sel);
   const p=window.stressProbe={active:false,records:[],frames:[],events:[],tasks:[],mutations:0};let current=null;
   document.addEventListener('input',e=>{if(!p.active||e.target!==field)return;const t=performance.now(),record={age:t-e.timeStamp,bubble:null,raf:null,raf2:null,type:e.inputType};current=record;p.records.push(record);requestAnimationFrame(()=>{record.raf=performance.now()-t;requestAnimationFrame(()=>record.raf2=performance.now()-t)})},true);
   document.addEventListener('input',e=>{if(p.active&&e.target===field&&current)current.bubble=performance.now()-(e.timeStamp+current.age)},false);
   const frame=t=>{if(p.active)p.frames.push(t);requestAnimationFrame(frame)};requestAnimationFrame(frame);
   new MutationObserver(ms=>{if(p.active)p.mutations+=ms.length}).observe(document.body,{subtree:true,childList:true,attributes:true,characterData:true});
   try{new PerformanceObserver(l=>{if(p.active)p.events.push(...l.getEntries().map(e=>({name:e.name,interactionId:e.interactionId,duration:e.duration,inputDelay:e.processingStart-e.startTime,processing:e.processingEnd-e.processingStart,start:e.startTime}))) }).observe({type:'event',durationThreshold:16})}catch{}
   try{new PerformanceObserver(l=>{if(p.active)p.tasks.push(...l.getEntries().map(e=>e.duration))}).observe({type:'longtask'})}catch{}
  },selector);
  await field.fill(initial);await timer.click();await field.focus();await page.keyboard.press('Control+End');
  await page.waitForTimeout(300);
  const clockBefore=await clock.innerText(),before=await measure(),renders=await page.evaluate(()=>window.labRenderCount??null);
  await page.evaluate(()=>{const p=window.stressProbe;Object.assign(p,{active:true,records:[],frames:[],events:[],tasks:[],mutations:0})});
  const t=performance.now();await page.keyboard.type(sample,{delay:35});const wallMs=performance.now()-t;
  await page.waitForTimeout(150);
  const probe=await page.evaluate(()=>{const p=window.stressProbe;p.active=false;return {...p,renderCount:window.labRenderCount??null}});
  const after=await measure(),clockAfter=await clock.innerText();
  assert.notEqual(clockAfter,clockBefore,'Timer did not advance during typing');
  assert.equal(await field.inputValue(),initial+sample,'Text lost while timer running');
  assert.equal(probe.records.length,sample.length,'Unexpected input event count');
  await save.click();await page.waitForTimeout(100);
  const stored=await page.evaluate(()=>{const k=Object.keys(localStorage).find(k=>/life-lab-(vanilla|react|vue|intraweb)$/.test(k));return k?JSON.parse(localStorage.getItem(k)):null});
  assert.equal(stored?.body,initial+sample,'Saved text mismatch');
  await timer.click();
  const diff=Object.fromEntries(metrics.map(k=>[k,(after[k]-before[k])*(k.endsWith('Duration')?1000:1)]));
  const frameGaps=probe.frames.slice(1).map((v,i)=>v-probe.frames[i]);
  const interactions=new Map();for(const e of probe.events){if(e.interactionId>0)interactions.set(e.interactionId,Math.max(interactions.get(e.interactionId)||0,e.duration))}
  const result={name,round:round+1,rate,wallMs,initialChars:initial.length,typedChars:sample.length,clockBefore,clockAfter,handlerMs:stats(probe.records.map(x=>x.bubble)),eventAgeMs:stats(probe.records.map(x=>x.age)),nextRafMs:stats(probe.records.map(x=>x.raf)),secondRafMs:stats(probe.records.map(x=>x.raf2)),frameGapMs:stats(frameGaps),framesOver25:frameGaps.filter(x=>x>25).length,framesOver50:frameGaps.filter(x=>x>50).length,observedInteractionMs:stats([...interactions.values()]),longTasks:probe.tasks,mutations:probe.mutations,renderCount:renders===null?null:probe.renderCount-renders,metrics:diff,raw:probe};
  assert.deepEqual(errors,[]);assert.deepEqual(network,[]);
  results.push(result);const {raw,...compact}=result;console.log('STRESS',JSON.stringify(compact));
 }catch(e){const f={name,round:round+1,rate,error:String(e).slice(0,1800),errors,network};failures.push(f);console.log('STRESS_FAIL',JSON.stringify(f));await page.screenshot({path:out+'/failure-'+name+'-'+round+'-'+rate+'.png'}).catch(()=>{})}
 finally{await context.close()}
}
await browser.close();
const summary=[];for(const [name] of targets)for(const rate of [1,4]){const a=results.filter(r=>r.name===name&&r.rate===rate);summary.push({name,rate,passed:a.length,wallMs:stats(a.map(r=>r.wallMs)),handlerP95:stats(a.map(r=>r.handlerMs.p95)),eventAgeP95:stats(a.map(r=>r.eventAgeMs.p95)),nextRafP95:stats(a.map(r=>r.nextRafMs.p95)),frameGapP95:stats(a.map(r=>r.frameGapMs.p95)),framesOver25:stats(a.map(r=>r.framesOver25)),framesOver50:stats(a.map(r=>r.framesOver50)),observedInteractions:stats(a.map(r=>r.observedInteractionMs.n)),observedInteractionMax:stats(a.map(r=>r.observedInteractionMs.max)),scriptCpuMs:stats(a.map(r=>r.metrics.ScriptDuration)),renderCount:stats(a.map(r=>r.renderCount)),longTasks:a.reduce((n,r)=>n+r.longTasks.length,0)})}
writeFileSync(out+'/report.json',JSON.stringify({scope:'Three balanced rounds; 1x and CDP 4x CPU throttle; paced 60 ASCII characters at 35ms in long Cyrillic draft while timer advances; local isolated data. Wall time includes imposed key delay. RAF is a frame proxy, not display latency. Event Timing samples only browser-reported interactions above threshold, not overall INP. CPU throttle is not a real mobile device. No Flutter in DOM test.',summary,results,failures},null,2));
console.log('STRESS_SUMMARY',JSON.stringify(summary));if(failures.length||results.length!==42)process.exitCode=1;
