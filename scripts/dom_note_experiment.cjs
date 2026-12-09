const {chromium}=require(process.env.RUNNER_TEMP+'/lab-browser/node_modules/playwright');
const fs=require('node:fs');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
(async()=>{
 const browser=await chromium.launch({headless:true});
 const sys=await browser.newBrowserCDPSession();
 const cpu=async()=>Object.fromEntries((await sys.send('SystemInfo.getProcessInfo')).processInfo.map(p=>[p.id,{type:p.type,time:p.cpuTime}]));
 const results={revision:process.env.GITHUB_SHA,scenarios:{}};
 try{
 for(const mode of ['note','all']){
  const page=await browser.newPage({viewport:{width:1440,height:1000}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto('http://127.0.0.1:8766/Counter/design-ideas/flutter-editor-lab-wasm/?renderer=skwasm&dom=1&perf='+mode);
  const note=page.locator('#life-os-dom-note');
  await note.waitFor({timeout:60000});
  const field=note.locator('[data-edit-block]').first();
  const id=await field.getAttribute('data-edit-block');
  await field.fill('Проверка общей модели LIFE OS');
  await page.locator('#life-os-dom-note[data-model-last-text="Проверка общей модели LIFE OS"]').waitFor({timeout:10000});
  if(await note.getAttribute('data-model-last-block')!==id)throw Error('Model block ID mismatch');
  await field.blur();
  const b=await note.boundingBox();
  await page.mouse.move(b.x+b.width*.5,b.y+b.height*.55);
  const initial=await note.evaluate(e=>e.scrollTop);
  const a=await cpu(),t=Date.now();
  await page.mouse.wheel(0,120);await sleep(250);
  const firstScroll=await note.evaluate(e=>e.scrollTop);
  let travel=Math.abs(firstScroll-initial),prior=firstScroll;
  for(let i=0;i<3;i++)for(const dir of [1,-1]){
   for(let j=0;j<20;j++){await page.mouse.wheel(0,120*dir);await sleep(42);
     const y=await note.evaluate(e=>e.scrollTop);travel+=Math.abs(y-prior);prior=y;}
   await sleep(600);
  }
  const elapsed=(Date.now()-t)/1000, end=await cpu(), activeCPU={};
  for(const [id,p] of Object.entries(end))activeCPU[p.type]=(activeCPU[p.type]??0)+Math.max(0,p.time-(a[id]?.time??0))/elapsed;
  results.scenarios[mode]={modelRoundTrip:true,firstScroll,initial,travel,activeCPU,totalActiveCPU:Object.values(activeCPU).reduce((a,b)=>a+b,0),errors};
  console.log('DOM_EXPERIMENT',mode,JSON.stringify(results.scenarios[mode]));
  if(errors.length||firstScroll===initial||travel<500)throw Error('DOM test failed '+mode);
  await page.close();
 }
 }finally{await browser.close();fs.writeFileSync('dom-note-experiment.json',JSON.stringify(results,null,2));}
})().catch(e=>{console.error(e);process.exit(1)});
