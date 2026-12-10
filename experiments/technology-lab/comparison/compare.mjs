import {chromium} from '@playwright/test';import {writeFileSync} from 'node:fs';import {execSync} from 'node:child_process';import assert from 'node:assert/strict';
const origin='http://127.0.0.1:4173',api='http://127.0.0.1:8090',record=api+'/api/collections/lab_state/records/labstate0000001';
const targets=[{tech:'vanilla',path:'vanilla.html'},{tech:'react',path:'react.html'},{tech:'vue',path:'vue.html'},{tech:'intraweb',path:'intraweb/Lab/index.html'},{tech:'intraweb-mega',path:'intraweb-mega/Lab/index.html'},{tech:'flutter',path:'flutter/'}];
const seed=()=>({title:'Тренировка в зале',body:'Сегодня увеличил рабочий вес.',category:'Спорт',planDone:false,startedAt:null,elapsed:0,version:0});
const reset=async()=>{const r=await fetch(record,{method:'PATCH',headers:{'Content-Type':'application/json'},body:JSON.stringify({state:seed()})});assert.equal(r.status,200)};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const text=(p,v)=>p.getByText(v,{exact:true});
function adapter(p,tech){
 const iw=tech.startsWith('intraweb'),fl=tech==='flutter';
 const loc=(plain,native)=>p.locator(iw?native:plain);
 const button=(label,plain,native)=>fl?p.getByRole('button',{name:label,exact:true}):loc(plain,native);
 const field=(label,plain,native)=>fl?p.getByRole('textbox',{name:label,exact:false}):loc(plain,native);
 return {
  ready:async()=>{if(fl){await p.locator('flutter-view').waitFor({state:'attached',timeout:15000});await p.getByRole('button',{name:'Сохранить',exact:true}).waitFor({timeout:45000});}else await p.locator('html[data-ready=true]').waitFor({state:'attached',timeout:30000})},
  title:()=>field('Название','#title','#TitleEdit'),body:()=>field('Текст','#body','#BodyEdit'),
  async setField(f,value){if(fl){await f.click();await p.keyboard.press('Control+A');for(const [i,line] of value.split('\n').entries()){if(i)await p.keyboard.press('Enter');await p.keyboard.insertText(line);}await p.keyboard.press('Tab');}else await f.fill(value);},
  async readField(f){if(!fl)return f.inputValue();await f.click();return p.evaluate(()=>{let e=document.activeElement;while(e?.shadowRoot?.activeElement)e=e.shadowRoot.activeElement;return typeof e?.value==='string'?e.value:null})},
  async persisted(){return p.evaluate(()=>{for(let i=0;i<localStorage.length;i++){const k=localStorage.key(i);if(/life-lab-(?:flutter|intraweb|vanilla|react|vue)$/.test(k)){try{let v=JSON.parse(localStorage.getItem(k));return typeof v==='string'?JSON.parse(v):v}catch{}}}return null})},
  toggle:done=>button(done?'Выполнено':'Выполнить','#plan','#PlanButton').click(),
  async assertToggle(done){if(fl)await p.getByRole('button',{name:done?'Выполнено':'Выполнить',exact:true}).waitFor();else assert.equal(await loc('#plan','#PlanButton').innerText(),done?'Выполнено':'Выполнить')},
  async typing(){const f=field('Текст','#body','#BodyEdit');await f.click();await p.keyboard.press('Control+A');const sample='A quick note for LIFE OS. '.repeat(5);const t=performance.now();await p.keyboard.type(sample);await p.waitForTimeout(100);const ms=performance.now()-t;return {typingMs:Math.round(ms-100),typingChars:sample.length,value:await this.readField(f),expected:sample}},
  async scrollFrames(){
   let list;
   if(fl){list=p.locator('flt-semantics[role="group"][style*="overflow-y: scroll"]').last();await p.mouse.move(640,650);await p.mouse.wheel(0,700);await p.waitForTimeout(350);}
   else{list=loc('.list','#Timeline');await list.evaluate(e=>e.scrollTop=0);await list.scrollIntoViewIfNeeded();}
   const box=await list.boundingBox();if(!box||box.height<20)throw Error('Timeline not visible');
   const y=Math.min(750,Math.max(30,box.y+Math.min(box.height/2,120)));const x=box.x+box.width/2;
   const before=await list.evaluate(e=>({top:e.scrollTop,text:e.textContent,labels:[...e.querySelectorAll('[aria-label]')].map(x=>x.getAttribute('aria-label')).join('|')}));
   await p.evaluate(()=>{window.labFrames=[];window.labFrameOn=true;let last=performance.now();const tick=t=>{if(!window.labFrameOn)return;window.labFrames.push(t-last);last=t;requestAnimationFrame(tick)};requestAnimationFrame(tick)});
   await p.mouse.move(x,y);const start=performance.now();for(let i=0;i<24;i++){await p.mouse.wheel(0,140);await p.waitForTimeout(30);}await p.waitForTimeout(200);
   const elapsedMs=performance.now()-start,frames=await p.evaluate(()=>{window.labFrameOn=false;return window.labFrames.slice(1)});
   const after=await list.evaluate(e=>({top:e.scrollTop,text:e.textContent,labels:[...e.querySelectorAll('[aria-label]')].map(x=>x.getAttribute('aria-label')).join('|')}));
   const moved=before.top!==after.top||before.text!==after.text||before.labels!==after.labels;
   const sorted=[...frames].sort((a,b)=>a-b);return {scrollMoved:moved,scrollMs:Math.round(elapsedMs),scrollFrames:frames.length,scrollP95Ms:sorted.length?Math.round(sorted[Math.floor((sorted.length-1)*.95)]*10)/10:null,scrollSlowFrames:frames.filter(x=>x>25).length};
  },
  async select(){if(iw)await p.locator('#CategoryEdit').selectOption({label:'Работа'});else if(fl){await p.getByRole('button',{name:/Категория/}).click();await p.getByRole('menuitem',{name:'Работа',exact:true}).click();}else await p.locator('#category').selectOption('Работа')},
  async verifyCategory(){if(iw)assert.equal(await p.locator('#CategoryEdit option:checked').innerText(),'Работа');else if(fl)await p.getByRole('button',{name:/Категория.*Работа/}).waitFor({state:'attached'});else assert.equal(await p.locator('#category').inputValue(),'Работа')},
  save:()=>button('Сохранить','#save','#SaveButton').click(),
  start:()=>button('Начать','#timer','#TimerButton').click(),
  stop:()=>button('Остановить','#timer','#TimerButton').click(),
  async clock(){if(fl){await p.locator('flt-semantics[aria-label]').filter({}).evaluateAll(es=>es.map(e=>e.getAttribute('aria-label'))).then(labels=>assert(labels.some(x=>/Таймер 00:00:0[1-9]/.test(x)),'Timer value: '+labels.join(';')));}else assert.notEqual(await loc('#clock','#ClockText').innerText(),'00:00:00')},
  plan:()=>button('Выполнить','#plan','#PlanButton').click(),
  async verifyPlan(){if(fl)await p.getByRole('button',{name:'Выполнено',exact:true}).waitFor();else assert.equal(await loc('#plan','#PlanButton').innerText(),'Выполнено')},
  async scroll(){if(fl){await p.getByRole('button',{name:'Выполнено',exact:true}).scrollIntoViewIfNeeded();await p.mouse.move(640,650);await p.mouse.wheel(0,600);}else{let list=loc('.list','#Timeline');await list.scrollIntoViewIfNeeded();await list.evaluate(e=>e.scrollTop=0);assert.equal(await (iw?p.locator('#Timeline .entry'):p.locator('.entry')).count(),100);}},
  async synced(){if(fl)await p.locator('flt-semantics[aria-label*="Синхронизировано"]').first().waitFor({timeout:15000,state:'attached'});else await p.waitForFunction(id=>document.querySelector(id)?.textContent==='Синхронизировано',iw?'#StatusText':'#status',{timeout:15000})}
 }
}
const results=Object.fromEntries(targets.map(t=>[t.tech,{tech:t.tech,runs:[],failures:[]}]));
// Alternate ordering to reduce warm-up/order bias; each sample uses a fresh browser.
for(let round=0;round<5;round++)for(let offset=0;offset<targets.length;offset++){
 const t=targets[(round+offset)%targets.length],r=results[t.tech];let browser,ctx,page,phase='launch',measurement=null;const diagnosticsLog={errors:[],network:[],console:[]};
 try{
  browser=await chromium.launch({headless:true});ctx=await browser.newContext({viewport:{width:1280,height:800},serviceWorkers:'block',locale:'en-US',timezoneId:'UTC'});page=await ctx.newPage();const locale=await page.evaluate(()=>({language:navigator.language,languages:navigator.languages,canonical:Intl.getCanonicalLocales(navigator.languages)}));console.log('BROWSER_LOCALE',t.tech,JSON.stringify(locale));page.setDefaultTimeout(8000);const errors=diagnosticsLog.errors,network=diagnosticsLog.network,consoleMessages=diagnosticsLog.console;page.on('console',m=>{if(['warning','error'].includes(m.type()))consoleMessages.push(m.text())});page.on('requestfailed',q=>network.push(q.url()+' '+q.failure()?.errorText));page.on('pageerror',e=>errors.push(e.message));page.on('response',x=>{if(x.status()>=400)network.push(x.status()+' '+x.url())});
  const cdp=await ctx.newCDPSession(page);await cdp.send('Performance.enable');await cdp.send('Network.enable');await cdp.send('Network.setCacheDisabled',{cacheDisabled:true});let wireBytes=0;cdp.on('Network.loadingFinished',e=>{wireBytes+=e.encodedDataLength});
  const rss=()=>{try{return Number(execSync("ps -eo comm=,rss= | awk '/chrome|chromium|headless_shell/{s+=$2} END{print s+0}'",{encoding:'utf8'}).trim())*1024}catch{return null}};
  const baselineRss=rss(),a=adapter(page,t.tech);phase='cold start';const begin=performance.now();await page.goto(origin+'/'+t.path,{waitUntil:'domcontentloaded'});await a.ready();const readyMs=performance.now()-begin;
  await sleep(250);
  if(t.tech==='intraweb-mega'){const loaded=await page.evaluate(()=>performance.getEntriesByType('resource').map(e=>e.name));assert(loaded.some(n=>n.includes('IntraWebMega.js')),'Mega not loaded');assert(!loaded.some(n=>n.includes('/Controls/Edit.js')),'Mega fallback to modular SDK');assert.deepEqual(network,[]);}
  const resources=await page.evaluate(()=>{const e=performance.getEntriesByType('resource');return {jsBytes:e.filter(x=>/\.(?:m?js)(?:\?|$)/.test(x.name)).reduce((n,x)=>n+x.decodedBodySize,0),wasmBytes:e.filter(x=>/\.wasm(?:\?|$)/.test(x.name)).reduce((n,x)=>n+x.decodedBodySize,0),resourceBytes:e.reduce((n,x)=>n+x.decodedBodySize,0),transferBytes:e.reduce((n,x)=>n+x.transferSize,0),resourceCount:e.length}});
  measurement={round:round+1,readyMs:Math.round(readyMs),...resources,wireBytes,startRssBytes:rss(),baselineRssBytes:baselineRss,localPersistence:false,pocketbaseSync:false};
  phase='local edit';await a.setField(a.title(),'Изменённая заметка');await a.setField(a.body(),'Первая строка\nВторая строка');await a.select();await a.save();await sleep(250);const persisted=await a.persisted();assert.equal(persisted?.title,'Изменённая заметка');assert.equal(persisted?.body,'Первая строка\nВторая строка');await page.reload();await a.ready();assert.equal(await a.readField(a.title()),'Изменённая заметка');assert.equal(await a.readField(a.body()),'Первая строка\nВторая строка');await a.verifyCategory();measurement.localPersistence=true;
  phase='timer';await a.start();await sleep(1250);await a.stop();await sleep(100);await a.clock();
  phase='plan and list';await a.plan();await a.verifyPlan();await a.scroll();
  phase='interaction latency';const beforePerf=(await cdp.send('Performance.getMetrics')).metrics;let t0=performance.now();for(let i=0;i<10;i++){await a.toggle(i%2===0);await a.assertToggle(i%2!==0);}measurement.toggle10Ms=Math.round(performance.now()-t0);
  const typed=await a.typing();assert.equal(typed.value,typed.expected);measurement.typingMs=typed.typingMs;measurement.typingChars=typed.typingChars;
  const scroll=await a.scrollFrames();Object.assign(measurement,scroll);assert.equal(scroll.scrollMoved,true,'Actual scroll movement required');
  const afterPerf=(await cdp.send('Performance.getMetrics')).metrics;const metric=(m,k)=>m.find(x=>x.name===k)?.value||0;measurement.interactionCpuMs=Math.round((metric(afterPerf,'TaskDuration')-metric(beforePerf,'TaskDuration'))*1000);
  phase='warm reload';await cdp.send('Network.setCacheDisabled',{cacheDisabled:false});await page.reload();await a.ready();t0=performance.now();await page.reload();await a.ready();measurement.warmReloadMs=Math.round(performance.now()-t0);
  const metrics=(await cdp.send('Performance.getMetrics')).metrics;measurement.heapBytes=metrics.find(x=>x.name==='JSHeapUsedSize')?.value??null;measurement.activeRssBytes=rss();
  phase='PocketBase sync';await reset();const target=origin+'/'+t.path+'?api='+encodeURIComponent(api);await page.goto(target);await a.ready();await a.synced();const title='Sync '+t.tech+' '+round;await a.setField(a.title(),title);const syncStart=performance.now();await a.save();await a.synced();measurement.syncMs=Math.round(performance.now()-syncStart);
  const other=await browser.newContext({viewport:{width:1280,height:800}});try{const p=await other.newPage();const b=adapter(p,t.tech);await p.goto(target);await b.ready();await b.synced();assert.equal(await b.readField(b.title()),title)}finally{await other.close()}
  measurement.pocketbaseSync=true;assert.deepEqual(errors,[]);assert.deepEqual(network,[]);r.runs.push(measurement);console.log('PASS',t.tech,round+1,JSON.stringify(measurement));
 }catch(e){let diagnostics={round:round+1,phase,error:String(e),measurement,...diagnosticsLog};if(page){try{diagnostics.dom=(await page.locator('body').innerText()).slice(0,1200);diagnostics.storage=await page.evaluate(()=>Object.fromEntries(Object.keys(localStorage).filter(k=>k.includes('life-lab')).map(k=>[k,localStorage.getItem(k)])));diagnostics.inputs=await page.locator('input,textarea,flt-semantics,[role="textbox"],[role="button"]').evaluateAll(es=>es.slice(0,70).map(e=>e.outerHTML.slice(0,700)));await page.screenshot({path:'dist/failure-'+t.tech+'-'+round+'.png'})}catch{}}r.failures.push(diagnostics);console.log('FAIL',t.tech,JSON.stringify(diagnostics))}
 finally{await browser?.close()}
}
const keys=['readyMs','jsBytes','wasmBytes','resourceBytes','transferBytes','resourceCount','wireBytes','heapBytes','startRssBytes','activeRssBytes','baselineRssBytes','syncMs','toggle10Ms','typingMs','typingChars','scrollP95Ms','scrollSlowFrames','interactionCpuMs','warmReloadMs'];
function median(arr){let a=arr.filter(x=>Number.isFinite(x)).sort((a,b)=>a-b);return a.length?a[Math.floor(a.length/2)]:null}
const final=Object.values(results).map(r=>({...r,passed:r.runs.length===5,medians:Object.fromEntries(keys.map(k=>[k,median(r.runs.map(x=>x[k]))]))}));
const report={scope:'Same Linux runner, Chromium, 1280x800, cold fresh browser per run, synthetic fixture, 100 displayed records; scripted input duration includes automation overhead; RAF intervals approximate browser frame cadence, not guaranteed displayed FPS; scrollMoved must be inspected; resource sizes uncompressed localhost; warm reload after enabling HTTP cache and priming; not native CPU/battery or long-term stability',browser:'Chromium '+(await chromium.launch().then(async b=>{const v=b.version();await b.close();return v})),results:final};writeFileSync('dist/comparison.json',JSON.stringify(report,null,2));console.log('COMPARISON',JSON.stringify(final.map(({tech,passed,medians,failures})=>({tech,passed,medians,failures:failures.map(x=>({phase:x.phase,error:x.error}))})),null,2));if(final.some(r=>!r.passed))process.exitCode=1;
