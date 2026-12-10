import {chromium} from '@playwright/test';
import {writeFileSync,mkdirSync} from 'node:fs';
import assert from 'node:assert/strict';
const host='http://127.0.0.1:4173',out='dist/deep-input';
mkdirSync(out,{recursive:true});
const targets=[['html','vanilla.html'],['react','react.html'],['vue','vue.html'],['intraweb','intraweb/Lab/index.html'],['intraweb-mega','intraweb-mega/Lab/index.html'],['react-dom-draft','react.html?draft=dom'],['vue-dom-draft','vue.html?draft=dom']];
const metrics=['TaskDuration','ScriptDuration','LayoutDuration','RecalcStyleDuration','LayoutCount','RecalcStyleCount','JSHeapUsedSize','Nodes'];
const pct=(xs,p)=>{const a=xs.filter(Number.isFinite).sort((a,b)=>a-b);return a.length?Math.round(a[Math.min(a.length-1,Math.ceil(p*a.length)-1)]*1000)/1000:null;};
const stats=xs=>({n:xs.length,p50:pct(xs,.5),p95:pct(xs,.95),max:pct(xs,1)});
const results=[];const failures=[];const browser=await chromium.launch();
const sample='The quick brown fox jumps over the lazy dog. '.repeat(3).slice(0,130);
const longText=('Длинная заметка LIFE OS. План на день, задачи и наблюдения.\n').repeat(350);
const pasted=('Вставка текста из буфера обмена. LIFE OS.\n').repeat(250);
for(let round=0;round<3;round++)for(let offset=0;offset<targets.length;offset++){
 const [name,path]=targets[(round+offset)%targets.length];const iw=name.startsWith('intraweb');
 const context=await browser.newContext({viewport:{width:1280,height:800},permissions:['clipboard-read','clipboard-write'],serviceWorkers:'block'});
 const page=await context.newPage();const errors=[];const bad=[];page.on('pageerror',e=>errors.push(String(e)));page.on('response',r=>{if(r.status()>=400)bad.push(r.status()+' '+r.url())});let scenario='start';
 try{
 await page.goto(host+'/'+path+(path.includes('?')?'&':'?')+'profile=1');await page.locator('html[data-ready=true]').waitFor({state:'attached',timeout:20000});
 if(name==='intraweb-mega')assert(await page.evaluate(()=>performance.getEntriesByType('resource').some(e=>e.name.includes('IntraWebMega.js'))&&!performance.getEntriesByType('resource').some(e=>e.name.includes('/Controls/Edit.js'))),'Mega fallback');
 const field=page.locator(iw?'#BodyEdit':'#body'),timer=page.locator(iw?'#TimerButton':'#timer'),save=page.locator(iw?'#SaveButton':'#save');
 const cdp=await context.newCDPSession(page);await cdp.send('Performance.enable');
 const measure=async()=>Object.fromEntries((await cdp.send('Performance.getMetrics')).metrics.filter(m=>metrics.includes(m.name)).map(m=>[m.name,m.value]));
 // Native events only; capture-to-bubble estimates synchronous handling, next RAF is not screen presentation.
 await page.evaluate(sel=>{
  const field=document.querySelector(sel);
  window.inputProbe={active:false,records:[],eventTiming:[],longTasks:[],mutations:0};
  const p=window.inputProbe;let id=0;let current=null;
  document.addEventListener('input',e=>{if(!p.active||e.target!==field)return;const t=performance.now();current={id:++id,type:e.inputType,capture:t,eventAge:t-e.timeStamp,bubble:null,raf:null,raf2:null};const record=current;p.records.push(record);requestAnimationFrame(()=>{record.raf=performance.now()-t;requestAnimationFrame(()=>record.raf2=performance.now()-t);});},true);
  document.addEventListener('input',e=>{if(p.active&&e.target===field&&current)current.bubble=performance.now()-current.capture;},false);
  new MutationObserver(ms=>{if(p.active)p.mutations+=ms.length}).observe(document.body,{subtree:true,childList:true,attributes:true,characterData:true});
  try{new PerformanceObserver(l=>{if(p.active)p.eventTiming.push(...l.getEntries().map(e=>({name:e.name,duration:e.duration,inputDelay:e.processingStart-e.startTime,processing:e.processingEnd-e.processingStart,interactionId:e.interactionId})));}).observe({type:'event',durationThreshold:16,buffered:false})}catch{}
  try{new PerformanceObserver(l=>{if(p.active)p.longTasks.push(...l.getEntries().map(e=>e.duration));}).observe({type:'longtask'})}catch{}
 },iw?'#BodyEdit':'#body');
 for(const spec of [{id:'short-idle',initial:'',op:'type'},{id:'long-idle',initial:longText,op:'type'},{id:'long-timer',initial:longText,op:'type',timer:true},{id:'paste-long',initial:longText,op:'paste'},{id:'delete-selection',initial:longText,op:'delete'}]){
  scenario=spec.id;
  if(spec.timer){await timer.click();await page.waitForTimeout(300)}
  await field.fill(spec.initial);await field.focus();await page.keyboard.press('Control+End');
  if(spec.op==='paste')await page.evaluate(s=>navigator.clipboard.writeText(s),pasted);
  if(spec.op==='delete')await page.keyboard.press('Control+Shift+Home');
  await page.waitForTimeout(100);
  const before=await measure();const renders=await page.evaluate(()=>window.labRenderCount??null);
  await page.evaluate(()=>{const p=window.inputProbe;Object.assign(p,{active:true,records:[],eventTiming:[],longTasks:[],mutations:0})});
  const t=performance.now();
  if(spec.op==='type')await page.keyboard.type(sample);
  else if(spec.op==='paste')await page.keyboard.press('Control+V');
  else await page.keyboard.press('Backspace');
  const wallMs=performance.now()-t;
  await page.waitForTimeout(120);
  const data=await page.evaluate(()=>{const p=window.inputProbe;p.active=false;return {...p,renderCount:window.labRenderCount??null}});
  const after=await measure();
  const expected=spec.op==='type'?spec.initial+sample:spec.op==='paste'?spec.initial+pasted:'';
  assert.equal(await field.inputValue(),expected,'Text must match exactly');
  assert.equal(data.records.length,spec.op==='type'?sample.length:1,'Native input event count');
  await save.click();await page.waitForTimeout(100);
  const stored=await page.evaluate(()=>{const k=Object.keys(localStorage).find(k=>/life-lab-(vanilla|react|vue|intraweb)$/.test(k));return k?JSON.parse(localStorage.getItem(k)):null});
  assert.equal(stored?.body,expected,'Saved text must match');
  const diff=Object.fromEntries(metrics.map(k=>[k,(after[k]-before[k])*(k.endsWith('Duration')?1000:1)]));
  const result={name,round:round+1,scenario,wallMs,initialChars:spec.initial.length,finalChars:expected.length,events:data.records.length,syncHandlerMs:stats(data.records.map(x=>x.bubble)),eventAgeMs:stats(data.records.map(x=>x.eventAge)),nextRafMs:stats(data.records.map(x=>x.raf)),secondRafMs:stats(data.records.map(x=>x.raf2)),eventTiming:data.eventTiming,longTasks:data.longTasks,mutations:data.mutations,renderCount:renders===null?null:data.renderCount-renders,metrics:diff};
  results.push(result);console.log('DEEP',JSON.stringify(result));
  if(spec.timer)await timer.click();
 }
 assert.deepEqual(errors,[]);assert.deepEqual(bad,[]);
 }catch(e){const f={name,round:round+1,scenario,error:String(e).slice(0,1500),errors,bad};failures.push(f);console.log('DEEP_FAIL',JSON.stringify(f));await page.screenshot({path:out+'/failure-'+name+'-'+round+'.png'}).catch(()=>{})}
 finally{await context.close()}
}
await browser.close();
const summary=[];for(const [name] of targets)for(const scenario of ['short-idle','long-idle','long-timer','paste-long','delete-selection']){const a=results.filter(r=>r.name===name&&r.scenario===scenario);summary.push({name,scenario,passed:a.length,wallMs:stats(a.map(r=>r.wallMs)),handlerP95:stats(a.map(r=>r.syncHandlerMs.p95)),nextRafP95:stats(a.map(r=>r.nextRafMs.p95)),scriptCpuMs:stats(a.map(r=>r.metrics.ScriptDuration)),layoutCpuMs:stats(a.map(r=>r.metrics.LayoutDuration)),renderCount:stats(a.map(r=>r.renderCount)),longTasks:a.reduce((n,r)=>n+r.longTasks.length,0)});}
const report={scope:'3 balanced rounds, Chromium localhost, actual native input events, same 100 rendered timeline records; no Flutter in DOM-only instrumented comparison. Event capture/bubble and RAF are approximations, not measured display latency. Event Timing only reports events above browser threshold. CDP CPU includes 120ms post-input observation and background timer. A/B variants keep textarea draft in DOM until save; they are experimental, not claims about framework ceiling.',summary,results,failures};
writeFileSync(out+'/report.json',JSON.stringify(report,null,2));console.log('DEEP_SUMMARY',JSON.stringify(summary));if(failures.length)process.exitCode=1;
