import {chromium} from '@playwright/test';import {writeFileSync,readdirSync,statSync} from 'node:fs';import {join} from 'node:path';import assert from 'node:assert/strict';
const origin='http://127.0.0.1:4173';const api='http://127.0.0.1:8090';const browser=await chromium.launch({headless:true});const results=[];
const bytes=p=>readdirSync(p).reduce((sum,n)=>{const t=join(p,n),s=statSync(t);return sum+(s.isDirectory()?bytes(t):s.size)},0);
for(const tech of ['vanilla','react','vue']){
 const runs=[];let error=null;
 for(let i=0;i<5;i++){const ctx=await browser.newContext({viewport:{width:1280,height:800}});const page=await ctx.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));const cdp=await ctx.newCDPSession(page);await cdp.send('Performance.enable');try{
 const begin=performance.now();await page.goto(origin+'/'+tech+'.html');await page.locator('html[data-ready=true]').waitFor();const readyMs=performance.now()-begin;
 const stats=await page.evaluate(()=>({jsBytes:performance.getEntriesByType('resource').filter(e=>e.name.endsWith('.js')).reduce((n,e)=>n+e.decodedBodySize,0),transferBytes:performance.getEntriesByType('resource').reduce((n,e)=>n+e.transferSize,0)}));
 await page.locator('#title').fill('Изменённая заметка');await page.locator('#body').fill('Тест редактора');await page.locator('#category').selectOption('Работа');await page.locator('#save').click();await page.reload();await page.locator('html[data-ready=true]').waitFor();assert.equal(await page.locator('#title').inputValue(),'Изменённая заметка');assert.equal(await page.locator('#body').inputValue(),'Тест редактора');assert.equal(await page.locator('#category').inputValue(),'Работа');
 await page.locator('#timer').click();await page.waitForTimeout(1100);await page.locator('#timer').click();assert.notEqual(await page.locator('#clock').textContent(),'00:00:00');await page.locator('#plan').click();assert.equal(await page.locator('#plan').textContent(),'Выполнено');assert.equal(await page.locator('.entry').count(),100);await page.locator('.list').evaluate(e=>e.scrollTop=e.scrollHeight);
 const memory=(await cdp.send('Performance.getMetrics')).metrics.find(m=>m.name==='JSHeapUsedSize')?.value??null;
 // Shared real PocketBase fixture, separate device context.
 await page.goto(origin+'/'+tech+'.html?api='+encodeURIComponent(api));await page.locator('html[data-ready=true]').waitFor();await page.locator('#title').fill('Sync '+tech+' '+i);await page.locator('#save').click();await page.waitForFunction(()=>document.querySelector('#status').textContent==='Синхронизировано');
 const other=await browser.newContext();try{const p=await other.newPage();await p.goto(origin+'/'+tech+'.html?api='+encodeURIComponent(api));await p.locator('html[data-ready=true]').waitFor();assert.equal(await p.locator('#title').inputValue(),'Sync '+tech+' '+i);}finally{await other.close();}
 assert.deepEqual(errors,[]);runs.push({readyMs:Math.round(readyMs),...stats,heapBytes:memory,localPersistence:true,pocketbaseSync:true});
 }catch(e){error=String(e);break;}finally{await ctx.close();}}
 const median=key=>runs.length?[...runs].map(r=>r[key]).sort((a,b)=>a-b)[Math.floor(runs.length/2)]:null;
 results.push({tech,passed:runs.length===5&&error===null,runs,medianReadyMs:median('readyMs'),medianJsBytes:median('jsBytes'),medianHeapBytes:median('heapBytes'),error});}
await browser.close();const report={scope:'Web only; synthetic data; 100 visible rows of 10000; not native comparison',totalWebBundleBytes:bytes('dist'),results};writeFileSync('dist/results.json',JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));if(results.some(r=>!r.passed))process.exitCode=1;
