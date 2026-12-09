// Renderer comparison: no screen recording during the primary timing test; capture itself can
// change renderer performance. Identical scroll input, warmed single plan.
const {chromium}=require(process.env.RUNNER_TEMP+'/lab-browser/node_modules/playwright');
const fs=require('node:fs');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
function stats(t){
 const d=t.slice(1).map((v,i)=>v-t[i]).filter(x=>x>0).sort((a,b)=>a-b);
 return {samples:t.length,p50Ms:d[Math.floor(d.length*.5)]??null,p95Ms:d[Math.floor(d.length*.95)]??null,gapsOver33Ms:d.filter(x=>x>33.4).length};
}
(async()=>{
 const browser=await chromium.launch({headless:true});
 const results={revision:process.env.GITHUB_SHA,environment:'headless Chromium; browser callback cadence, not display FPS',scenarios:{}};
 try{
  const cdp=await browser.newBrowserCDPSession();
  try{const info=await cdp.send('SystemInfo.getInfo');results.gpu=info.gpu;}catch{}
  for(const [name,port,renderer] of [['html',8766,null],['canvaskit',8766,'canvaskit'],['skwasm-isolated',8766,'skwasm'],['skwasm-pages-like',8767,'skwasm'],['skwasm-pages-worker',8767,'skwasm']]){
   const page=await browser.newPage({viewport:{width:1280,height:1100},deviceScaleFactor:1});
   const requests=[],scroll=[],errors=[];
   const base='http://127.0.0.1:'+port+'/Counter/design-ideas/flutter-editor-lab-wasm/';
   page.on('request',r=>requests.push(r.url()));
   page.on('pageerror',e=>errors.push(e.message));
   page.on('console',m=>{const s=m.text();if(s.startsWith('LAB_SCROLL_METRICS ')){try{scroll.push(JSON.parse(s.slice(19)));}catch{}}});
   await page.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:'+port+'/')||/^(data:|blob:)/.test(r.request().url())?r.continue():r.abort());
   await page.goto(base+(renderer?'?perf=1&renderer='+renderer+(name==='skwasm-pages-like'?'&isolation=off':''):'reference/notes-editors.html'));
   if(name==='skwasm-pages-worker')await page.waitForFunction(()=>crossOriginIsolated,undefined,{timeout:30000});
   let point={x:640,y:690};
   if(!renderer){
    await page.locator('#view [data-view="plan"]').click();
    await page.locator('#mode [data-mode="existing"]').click();
    await page.evaluate(()=>document.fonts.ready);
    const b=await page.locator('.screen .scroll').boundingBox();
    if(b)point={x:b.x+b.width/2,y:b.y+b.height*.45};
   }else await page.locator('flutter-view').waitFor({timeout:60000});
   await sleep(1800);
   const environment=await page.evaluate(()=>({isolated:window.crossOriginIsolated,devicePixelRatio:window.devicePixelRatio,hardwareConcurrency:navigator.hardwareConcurrency,wasmGC:typeof WebAssembly==='object'}));
   if(name==='skwasm-pages-worker'&&!environment.isolated)throw Error('Scoped static-host isolation not active');
   if(name==='skwasm-pages-like'&&environment.isolated)throw Error('Invalid non-isolated control');
   if(renderer==='skwasm'&&!requests.some(u=>/skwasm[^/]*\.wasm/.test(u)))throw Error('Skwasm renderer not loaded: '+JSON.stringify(requests));
   if(renderer==='canvaskit'&&!requests.some(u=>/canvaskit[^/]*\.wasm/.test(u)))throw Error('CanvasKit renderer not loaded');
   await page.mouse.move(point.x,point.y);
   await page.mouse.wheel(0,160);
   await sleep(500);
   await page.mouse.wheel(0,-160);
   await sleep(600);
   scroll.length=0;
   const rounds=[];
   for(let round=0;round<3;round++){
    await page.evaluate(()=>{
     window.labRaf=[];window.labScroll=[];window.labActive=true;
     if(!window.labScrollInstalled){document.addEventListener('scroll',e=>{if(window.labActive&&e.target.matches?.('.screen .scroll'))window.labScroll.push([performance.now(),e.target.scrollTop]);},true);window.labScrollInstalled=true;}
     const frame=t=>{if(window.labActive){window.labRaf.push(t);requestAnimationFrame(frame);}};
     requestAnimationFrame(frame);
    });
    for(const delta of [80,-80]){
     for(let j=0;j<10;j++){await page.mouse.wheel(0,delta);await sleep(55);}
     await sleep(450);
    }
    const data=await page.evaluate(()=>{window.labActive=false;return {raf:window.labRaf,scroll:window.labScroll};});
    const bursts=renderer?scroll.splice(0):[data.scroll];
    rounds.push({raf:stats(data.raf),motion:bursts.map(b=>({timing:stats(b.map(v=>v[0])),travel:b.slice(1).reduce((a,v,i)=>a+Math.abs(v[1]-b[i][1]),0)}))});
    await sleep(200);
   }
   results.scenarios[name]={environment,rounds,rendererRequests:requests.filter(u=>/\.wasm(\?|$)|main\.dart\./.test(u)),errors};
   if(errors.length)throw Error(JSON.stringify(errors));
   fs.writeFileSync('renderer-comparison.json',JSON.stringify(results,null,2));
   console.log(name,JSON.stringify(results.scenarios[name]));
   await page.close();
  }
 }finally{await browser.close();fs.writeFileSync('renderer-comparison.json',JSON.stringify(results,null,2));}
})().catch(e=>{console.error(e);process.exit(1)});
