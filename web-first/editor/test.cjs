const {chromium}=require(process.env.RUNNER_TEMP+'/html-first-browser/node_modules/playwright');
const fs=require('node:fs');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const browser=await chromium.launch({headless:true});
 const sys=await browser.newBrowserCDPSession();
 const cpu=async()=>Object.fromEntries((await sys.send('SystemInfo.getProcessInfo')).processInfo.map(p=>[p.id,p.cpuTime]));
 const base=process.env.TEST_BASE||'http://127.0.0.1:8782/';
 const results={revision:process.env.GITHUB_SHA,scenarios:{}};
 try{
 for(const [name,path] of [['reference','reference/notes-editors.html'],['html-first','']]){
  const context=await browser.newContext({viewport:{width:1440,height:1000}});
  const page=await context.newPage();const errors=[];
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto(base+path);
  await page.evaluate(()=>document.fonts.ready);
  const loaded=await page.evaluate(()=>[...document.fonts].some(f=>f.family==='Onest'&&f.status==='loaded'));
  if(!loaded)throw Error('Bundled Onest did not load: '+name);
  if(name==='html-first'){
    await page.locator('#device [data-device="wide"]').click();
    const boxes=await page.locator('.screen').evaluateAll(nodes=>nodes.map(e=>{const b=e.getBoundingClientRect();return {x:b.x,y:b.y,w:b.width,h:b.height,font:getComputedStyle(e.querySelector('.doc')).fontSize}}));
    if(boxes.length!==3||Math.max(...boxes.map(b=>b.y))-Math.min(...boxes.map(b=>b.y))>2||boxes.some(b=>b.w<340||b.w>760||b.x+b.w>1440))throw Error('Responsive desktop geometry: '+JSON.stringify(boxes));
    await page.locator('#view [data-view="note"]').click();
    const single=await page.locator('.screen').boundingBox();
    if(Math.abs(single.width-760)>2)throw Error('Single desktop width: '+single.width);
    await page.locator('#view [data-view="all"]').click();
    await page.locator('#device [data-device="mobile"]').click();
    results.geometry={desktop:boxes,singleDesktopWidth:single.width,fontLoaded:true};
  }

  if(name==='html-first')await page.locator('html[data-local-save="saved"]').waitFor();
  await page.locator('#view [data-view="note"]').click();
  await page.locator('#mode [data-mode="existing"]').click();
  if(name==='html-first')await page.locator('html[data-local-save="saved"]').waitFor();
  const scroll=page.locator('.screen .scroll');
  const content=page.locator('.screen .content');
  const b=await scroll.boundingBox();
  await page.mouse.move(b.x+b.width/2,b.y+b.height/2);
  await page.evaluate(()=>{window.frames=[];window.active=true;const tick=t=>{if(window.active){window.frames.push(t);requestAnimationFrame(tick);}};requestAnimationFrame(tick);});
  const a=await cpu(),start=Date.now();
  let travel=0,prior=await scroll.evaluate(e=>e.scrollTop);
  for(let i=0;i<3;i++)for(const dir of [1,-1]){
   for(let j=0;j<20;j++){await page.mouse.wheel(0,120*dir);await sleep(42);
    const y=await scroll.evaluate(e=>e.scrollTop);travel+=Math.abs(y-prior);prior=y;}
   await sleep(600);
  }
  const elapsed=(Date.now()-start)/1000,end=await cpu();
  const frames=await page.evaluate(()=>{window.active=false;return window.frames;});
  const gaps=frames.slice(1).map((v,i)=>v-frames[i]).sort((a,b)=>a-b);
  const totalCPU=Object.entries(end).reduce((s,[id,v])=>s+Math.max(0,v-(a[id]??0)),0)/elapsed;
  results.scenarios[name]={travel,totalCPU,p95:gaps[Math.floor(gaps.length*.95)],max:gaps.at(-1),over50:gaps.filter(x=>x>50).length,errors};
  if(travel<500||errors.length)throw Error('Invalid scroll: '+name);
  if(name==='html-first'){
    if(await page.locator('flutter-view').count())throw Error('Flutter renderer present');
    await content.locator('p').first().click();await page.keyboard.press('End');
    await page.keyboard.insertText(' LIFE OS локальный тест');
    await page.locator('html[data-local-save="saved"]').waitFor();
    await page.reload();await page.locator('html[data-local-save="saved"]').waitFor();
    if(!(await content.innerText()).includes('LIFE OS локальный тест'))throw Error('Draft not restored');
    const check=content.locator('input[type=checkbox]').first();const prior=await check.isChecked();
    await check.click();await page.locator('html[data-local-save="saved"]').waitFor();
    await page.reload();await page.locator('html[data-local-save="saved"]').waitFor();
    if(await check.isChecked()===prior)throw Error('Checkbox state not restored');
    results.localPersistence=true;
  }
  await context.close();
 }
 const r=results.scenarios.reference,n=results.scenarios['html-first'];
 // Explicit acceptance gate, with a small absolute allowance for CI noise.
 if(n.over50>r.over50+1||n.totalCPU>Math.max(r.totalCPU*2,.15)||n.p95>r.p95+4)throw Error('HTML-first performance regression');
 console.log('HTML_FIRST',JSON.stringify(results));
 }finally{await browser.close();fs.writeFileSync('html-first-results.json',JSON.stringify(results,null,2));}
})().catch(e=>{console.error(e);process.exit(1)});
