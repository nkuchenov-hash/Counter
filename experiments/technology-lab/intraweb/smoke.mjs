import {chromium} from 'playwright';import {writeFileSync} from 'node:fs';import assert from 'node:assert/strict';
const url=process.env.IW_LAB_URL||'http://127.0.0.1:4180/Lab/index.html';const remote=process.env.IW_TEST_POCKETBASE==='1';
const browser=await chromium.launch();const errors=[],requests=[],consoleMessages=[],paths=new Set();const ctx=await browser.newContext({viewport:{width:1280,height:800}});const page=await ctx.newPage();
function observe(p){p.on('pageerror',e=>errors.push(e.message));p.on('console',m=>{if(['error','warning'].includes(m.type()))consoleMessages.push(m.text())});p.on('response',r=>{if(r.status()>=400)requests.push(r.status()+' '+r.url());else if(new URL(r.url()).origin===new URL(url).origin)paths.add(new URL(r.url()).pathname)});p.on('requestfailed',r=>requests.push(r.url()+' '+r.failure()?.errorText))}
observe(page);let result={tech:'IntraWeb 17 FE',scope:'real SDK; local persistence, timer, category, plan, timeline, PocketBase',passed:false};
const ready=async p=>{await p.locator('html[data-ready=true]').waitFor({timeout:15000,state:'attached'});await p.locator('#TitleEdit').waitFor()};
const click=async(p,id)=>p.locator('#'+id).click();
try{
 await page.goto(url);await ready(page);await page.locator('#TitleEdit').fill('Проверка IW17');await page.locator('#BodyEdit').fill('Первая строка\nВторая строка');await page.locator('#CategoryEdit').selectOption({label:'Работа'});await click(page,'SaveButton');
 await page.reload();await ready(page);assert.equal(await page.locator('#TitleEdit').inputValue(),'Проверка IW17');assert.equal(await page.locator('#BodyEdit').inputValue(),'Первая строка\nВторая строка');assert.equal(await page.locator('#CategoryEdit option:checked').innerText(),'Работа');
 await click(page,'TimerButton');await page.waitForTimeout(1250);await click(page,'TimerButton');assert.notEqual(await page.locator('#ClockText').innerText(),'00:00:00');
 await click(page,'PlanButton');assert.equal(await page.locator('#PlanButton').innerText(),'Выполнено');
 assert.equal(await page.locator('#Timeline .entry').count(),100);
 if(remote){const target=url+'?api='+encodeURIComponent('http://127.0.0.1:8090');await page.goto(target);await ready(page);await page.locator('#TitleEdit').fill('IW17 PocketBase');await click(page,'SaveButton');await page.waitForFunction(()=>document.querySelector('#StatusText').innerText==='Синхронизировано');
  const other=await browser.newContext();try{const p=await other.newPage();observe(p);await p.goto(target);await ready(p);assert.equal(await p.locator('#TitleEdit').inputValue(),'IW17 PocketBase');}finally{await other.close();}}
 assert.deepEqual(errors,[]);assert.deepEqual(requests,[]);result.passed=true;
}catch(e){result.error=String(e);process.exitCode=1;}finally{result.errors=errors;result.console=consoleMessages;result.failedRequests=requests;result.body=(await page.locator('body').innerText()).slice(0,2000);await page.screenshot({path:'/tmp/iw17-screenshot.png',fullPage:true});await browser.close();console.log(JSON.stringify(result,null,2));writeFileSync('/tmp/iw17-smoke.json',JSON.stringify(result,null,2));writeFileSync('/tmp/iw17-loaded-paths.json',JSON.stringify([...paths]));}
