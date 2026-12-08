import {chromium} from '@playwright/test';import {writeFileSync} from 'node:fs';import {execSync} from 'node:child_process';import assert from 'node:assert/strict';
const origin='http://127.0.0.1:4173',api='http://127.0.0.1:8090',record=api+'/api/collections/lab_state/records/labstate0000001';
const targets=[{tech:'vanilla',path:'vanilla.html'},{tech:'react',path:'react.html'},{tech:'vue',path:'vue.html'},{tech:'intraweb',path:'intraweb/Lab/index.html'},{tech:'flutter',path:'flutter/'}];
const seed=()=>({title:'Тренировка в зале',body:'Сегодня увеличил рабочий вес.',category:'Спорт',planDone:false,startedAt:null,elapsed:0,version:0});
const reset=async()=>{const r=await fetch(record,{method:'PATCH',headers:{'Content-Type':'application/json'},body:JSON.stringify({state:seed()})});assert.equal(r.status,200)};
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const text=(p,v)=>p.getByText(v,{exact:true});
function adapter(p,tech){
 const iw=tech==='intraweb',fl=tech==='flutter';
 const loc=(plain,native)=>p.locator(iw?native:plain);
 const button=(label,plain,native)=>fl?p.getByRole('button',{name:label,exact:true}):loc(plain,native);
 const field=(label,plain,native)=>fl?p.getByRole('textbox',{name:label,exact:false}):loc(plain,native);
 return {
  ready:async()=>{if(fl){await p.locator('flutter-view').waitFor({state:'attached',timeout:45000});await p.getByRole('button',{name:'Сохранить',exact:true}).waitFor({timeout:45000});}else await p.locator('html[data-ready=true]').waitFor({state:'attached',timeout:30000})},
  title:()=>field('Название','#title','#TitleEdit'),body:()=>field('Текст','#body','#BodyEdit'),
  async select(){if(iw)await p.locator('#WorkButton').click();else if(fl){await p.getByRole('button',{name:/Категория/}).click();await p.getByRole('menuitem',{name:'Работа',exact:true}).click();}else await p.locator('#category').selectOption('Работа')},
  async verifyCategory(){if(iw)assert.equal(await p.locator('#CategoryText').innerText(),'Работа');else if(fl)await p.getByRole('button',{name:/Категория.*Работа/}).waitFor({state:'attached'});else assert.equal(await p.locator('#category').inputValue(),'Работа')},
  save:()=>button('Сохранить','#save','#SaveButton').click(),
  start:()=>button('Начать','#timer','#TimerButton').click(),
  stop:()=>button('Остановить','#timer','#TimerButton').click(),
  async clock(){if(fl){await p.locator('flt-semantics[aria-label]').filter({}).evaluateAll(es=>es.map(e=>e.getAttribute('aria-label'))).then(labels=>assert(labels.some(x=>/Таймер 00:00:0[1-9]/.test(x)),'Timer value: '+labels.join(';')));}else assert.notEqual(await loc('#clock','#ClockText').innerText(),'00:00:00')},
  plan:()=>button('Выполнить','#plan','#PlanButton').click(),
  async verifyPlan(){if(fl)await p.getByRole('button',{name:'Выполнено',exact:true}).waitFor();else assert.equal(await loc('#plan','#PlanButton').innerText(),'Выполнено')},
  async scroll(){if(fl){await p.getByRole('button',{name:'Выполнено',exact:true}).scrollIntoViewIfNeeded();await p.mouse.move(640,650);await p.mouse.wheel(0,600);}else{let list=loc('.list','#Timeline');await list.scrollIntoViewIfNeeded();await list.evaluate(e=>e.scrollTop=e.scrollHeight);assert.equal(await (iw?p.locator('#Timeline [data-iw^="Text"]'):p.locator('.entry')).count(),100);}},
  async synced(){if(fl)await p.locator('flt-semantics[aria-label*="Синхронизировано"]').first().waitFor({timeout:15000,state:'attached'});else await p.waitForFunction(id=>document.querySelector(id)?.textContent==='Синхронизировано',iw?'#StatusText':'#status',{timeout:15000})}
 }
}
const results=Object.fromEntries(targets.map(t=>[t.tech,{tech:t.tech,runs:[],failures:[]}]));
// Alternate ordering to reduce warm-up/order bias; each sample uses a fresh browser.
for(let round=0;round<5;round++)for(let offset=0;offset<5;offset++){
 const t=targets[(round+offset)%5],r=results[t.tech];let browser,ctx,page,phase='launch',measurement=null;
 try{
  browser=await chromium.launch({headless:true});ctx=await browser.newContext({viewport:{width:1280,height:800},serviceWorkers:'block'});page=await ctx.newPage();page.setDefaultTimeout(8000);const errors=[];const network=[];page.on('pageerror',e=>errors.push(e.message));page.on('response',x=>{if(x.status()>=400)network.push(x.status()+' '+x.url())});
  const cdp=await ctx.newCDPSession(page);await cdp.send('Performance.enable');await cdp.send('Network.enable');await cdp.send('Network.setCacheDisabled',{cacheDisabled:true});let wireBytes=0;cdp.on('Network.loadingFinished',e=>{wireBytes+=e.encodedDataLength});
  const rss=()=>{try{return Number(execSync("ps -eo comm=,rss= | awk '/chrome|chromium|headless_shell/{s+=$2} END{print s+0}'",{encoding:'utf8'}).trim())*1024}catch{return null}};
  const baselineRss=rss(),a=adapter(page,t.tech);phase='cold start';const begin=performance.now();await page.goto(origin+'/'+t.path,{waitUntil:'domcontentloaded'});await a.ready();const readyMs=performance.now()-begin;
  await sleep(250);
  const resources=await page.evaluate(()=>{const e=performance.getEntriesByType('resource');return {jsBytes:e.filter(x=>/\.(?:m?js)(?:\?|$)/.test(x.name)).reduce((n,x)=>n+x.decodedBodySize,0),wasmBytes:e.filter(x=>/\.wasm(?:\?|$)/.test(x.name)).reduce((n,x)=>n+x.decodedBodySize,0),resourceBytes:e.reduce((n,x)=>n+x.decodedBodySize,0),transferBytes:e.reduce((n,x)=>n+x.transferSize,0),resourceCount:e.length}});
  measurement={round:round+1,readyMs:Math.round(readyMs),...resources,wireBytes,startRssBytes:rss(),baselineRssBytes:baselineRss,localPersistence:false,pocketbaseSync:false};
  phase='local edit';await a.title().fill('Изменённая заметка');await a.body().fill('Первая строка\nВторая строка');await a.select();await a.save();await sleep(250);await page.reload();await a.ready();assert.equal(await a.title().inputValue(),'Изменённая заметка');assert.equal(await a.body().inputValue(),'Первая строка\nВторая строка');await a.verifyCategory();measurement.localPersistence=true;
  phase='timer';await a.start();await sleep(1250);await a.stop();await sleep(100);await a.clock();
  phase='plan and list';await a.plan();await a.verifyPlan();await a.scroll();
  const metrics=(await cdp.send('Performance.getMetrics')).metrics;measurement.heapBytes=metrics.find(x=>x.name==='JSHeapUsedSize')?.value??null;measurement.activeRssBytes=rss();
  phase='PocketBase sync';await reset();const target=origin+'/'+t.path+'?api='+encodeURIComponent(api);await page.goto(target);await a.ready();await a.synced();const title='Sync '+t.tech+' '+round;await a.title().fill(title);const syncStart=performance.now();await a.save();await a.synced();measurement.syncMs=Math.round(performance.now()-syncStart);
  const other=await browser.newContext({viewport:{width:1280,height:800}});try{const p=await other.newPage();const b=adapter(p,t.tech);await p.goto(target);await b.ready();await b.synced();assert.equal(await b.title().inputValue(),title)}finally{await other.close()}
  measurement.pocketbaseSync=true;assert.deepEqual(errors,[]);assert.deepEqual(network,[]);r.runs.push(measurement);console.log('PASS',t.tech,round+1,JSON.stringify(measurement));
 }catch(e){let diagnostics={round:round+1,phase,error:String(e),measurement};if(page){try{diagnostics.dom=(await page.locator('body').innerText()).slice(0,1200);diagnostics.inputs=await page.locator('input,textarea,flt-semantics,[role="textbox"],[role="button"]').evaluateAll(es=>es.slice(0,70).map(e=>e.outerHTML.slice(0,700)));await page.screenshot({path:'dist/failure-'+t.tech+'-'+round+'.png'})}catch{}}r.failures.push(diagnostics);console.log('FAIL',t.tech,JSON.stringify(diagnostics))}
 finally{await browser?.close()}
}
const keys=['readyMs','jsBytes','wasmBytes','resourceBytes','transferBytes','resourceCount','wireBytes','heapBytes','startRssBytes','activeRssBytes','baselineRssBytes','syncMs'];
function median(arr){let a=arr.filter(x=>Number.isFinite(x)).sort((a,b)=>a-b);return a.length?a[Math.floor(a.length/2)]:null}
const final=Object.values(results).map(r=>({...r,passed:r.runs.length===5,medians:Object.fromEntries(keys.map(k=>[k,median(r.runs.map(x=>x[k]))]))}));
const report={scope:'Same Linux runner, Chromium, 1280x800, cold fresh browser per run, synthetic fixture, 100 displayed records, web only; RSS includes all Chromium processes; not native CPU/battery or long-term stability',browser:'Chromium '+(await chromium.launch().then(async b=>{const v=b.version();await b.close();return v})),results:final};writeFileSync('dist/comparison.json',JSON.stringify(report,null,2));console.log('COMPARISON',JSON.stringify(final.map(({tech,passed,medians,failures})=>({tech,passed,medians,failures:failures.map(x=>({phase:x.phase,error:x.error}))})),null,2));if(final.some(r=>!r.passed))process.exitCode=1;
