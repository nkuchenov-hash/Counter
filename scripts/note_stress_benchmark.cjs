const {chromium}=require(process.env.RUNNER_TEMP+'/lab-browser/node_modules/playwright');
const fs=require('node:fs');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const root='http://127.0.0.1:8766/Counter/design-ideas/flutter-editor-lab-wasm/';
const results={revision:process.env.GITHUB_SHA,environment:'headless Chromium; process CPU seconds per wall second, not device GPU power',scenarios:{}};
function summarize(t){
 const d=t.slice(1).map((v,i)=>v-t[i]).sort((a,b)=>a-b);
 return {samples:t.length,p95Ms:d[Math.floor(d.length*.95)]??null,maxMs:d.at(-1)??null,
   over50:d.filter(x=>x>50).length,over100:d.filter(x=>x>100).length,over250:d.filter(x=>x>250).length};
}
(async()=>{
 const browser=await chromium.launch({headless:true});
 const sys=await browser.newBrowserCDPSession();
 const cpu=async()=>Object.fromEntries((await sys.send('SystemInfo.getProcessInfo')).processInfo.map(p=>[p.id,{type:p.type,time:p.cpuTime}]));
 const delta=(a,b,wall)=>{const byType={};for(const [id,p] of Object.entries(b)){const diff=Math.max(0,p.time-(a[id]?.time??0));byType[p.type]=(byType[p.type]??0)+diff/wall;}return byType;};
 try{
 for(const [name,mode,html,smooth,renderer='skwasm',fixed=false] of [
   ['html-note','note',true,false],
   ['skwasm-note','note',false,false],
   ['skwasm-note-fixed','note',false,false,'skwasm',true],
   ['canvaskit-note','note',false,false,'canvaskit'],
   ['canvaskit-note-fixed','note',false,false,'canvaskit',true],
   ['skwasm-note-smooth','note',false,true],
   ['html-all','all',true,false],
   ['skwasm-all','all',false,false],
   ['skwasm-all-fixed','all',false,false,'skwasm',true],
   ['skwasm-all-smooth','all',false,true]]){
   const context=await browser.newContext({viewport:{width:1440,height:1000},deviceScaleFactor:1});
   const page=await context.newPage();
   const errors=[],bursts=[],crashes=[],gpuMessages=[];
   page.on('crash',()=>crashes.push('page crashed'));
   page.on('pageerror',e=>errors.push(e.message));
   page.on('console',m=>{if(/context lost|device lost|gpu process|webgl.*error/i.test(m.text()))gpuMessages.push(m.text());});
   page.on('console',m=>{const s=m.text();if(s.startsWith('LAB_SCROLL_METRICS ')){try{bursts.push(JSON.parse(s.slice(19)));}catch{}}});
   await page.route('**/*',r=>r.request().url().startsWith(root)||/^(data:|blob:)/.test(r.request().url())?r.continue():r.abort());
   await page.goto(root+(html?'reference/notes-editors.html':'?renderer='+renderer+'&perf='+mode+(smooth?'&wheel=smooth':'')+(fixed?'&header=fixed':'')));
   let point={x:mode==='all'?310:720,y:620};
   if(html){
     await page.locator('#view [data-view="'+mode+'"]').click();
     await page.locator('#mode [data-mode="existing"]').click();
     const b=await page.locator('.screen .scroll').first().boundingBox();
     if(!b)throw Error('Missing HTML note');
     point={x:b.x+b.width*.5,y:b.y+b.height*.5};
   }else{
     await page.locator('flutter-view').waitFor({timeout:60000});
     if(!await page.evaluate(()=>crossOriginIsolated))throw Error('Expected isolated Skwasm');
   }
   await sleep(1800);
   const idleStart=await cpu(), idleT=Date.now();
   await sleep(1500);
   const idleCPU=delta(idleStart,await cpu(),(Date.now()-idleT)/1000);
   await page.mouse.move(point.x,point.y);
   await page.evaluate(()=>{
     window.stress={frames:[],tasks:[],scroll:[]};
     window.stressOn=true;
     if(PerformanceObserver.supportedEntryTypes.includes('longtask')){
       const o=new PerformanceObserver(l=>window.stress.tasks.push(...l.getEntries().map(e=>({start:e.startTime,duration:e.duration}))));
       o.observe({type:'longtask'});window.stressObserver=o;
     }
     document.addEventListener('scroll',e=>{if(e.target.matches?.('.screen .scroll'))window.stress.scroll.push(e.target.scrollTop);},true);
     const f=t=>{if(window.stressOn){window.stress.frames.push(t);requestAnimationFrame(f);}};
     requestAnimationFrame(f);
   });
   // First cold scroll is measured separately; don't silently warm it away.
   const firstStart=await cpu(), firstT=Date.now();
   const firstBegin=await page.evaluate(()=>performance.now());
   await page.mouse.wheel(0,120);
   const firstDispatchMs=Date.now()-firstT;
   await sleep(900);
   const firstData=await page.evaluate(begin=>({
      frames:window.stress.frames.filter(t=>t>=begin),
      tasks:window.stress.tasks.filter(t=>t.start>=begin),
      scroll:window.stress.scroll.slice()
   }),firstBegin);
   const firstCPU=delta(firstStart,await cpu(),(Date.now()-firstT)/1000);
   const firstWheel={dispatchMs:firstDispatchMs,frames:summarize(firstData.frames),longTasks:firstData.tasks,
     cpu:firstCPU,scroll:html?firstData.scroll:bursts.map(b=>b.map(v=>v[1]))};
   await page.mouse.wheel(0,-120);
   await sleep(700);
   bursts.length=0;
   await page.evaluate(()=>{window.stress.frames=[];window.stress.tasks=[];window.stress.scroll=[];});
   const start=await cpu(), t=Date.now(), inputMs=[];
   for(let round=0;round<3;round++){
     for(const dir of [1,-1]){
       for(let j=0;j<20;j++){
         const a=Date.now();await page.mouse.wheel(0,120*dir);inputMs.push(Date.now()-a);await sleep(42);
       }
       await sleep(600);
     }
   }
   await sleep(500);
   const activeCPU=delta(start,await cpu(),(Date.now()-t)/1000);
   const data=await page.evaluate(()=>{window.stressOn=false;window.stressObserver?.disconnect();return window.stress;});
   const motion=html?{samples:data.scroll.length,travel:data.scroll.slice(1).reduce((a,v,i)=>a+Math.abs(v-data.scroll[i]),0)}:
     {samples:bursts.reduce((a,b)=>a+b.length,0),travel:bursts.reduce((a,b)=>a+b.slice(1).reduce((s,v,i)=>s+Math.abs(v[1]-b[i][1]),0),0)};
   const result={point,renderer:html?'dom':renderer,header:fixed?'fixed':'dynamic',firstWheel,crashes,gpuMessages,wheelPolicy:html?'browser':smooth?'animated':'direct',idleCPU,activeCPU,totalActiveCPU:Object.values(activeCPU).reduce((a,b)=>a+b,0),frames:summarize(data.frames),longTasks:data.tasks.map(t=>t.duration),maxInputDispatchMs:Math.max(...inputMs),motion,errors};
   results.scenarios[name]=result;
   fs.writeFileSync('note-stress.json',JSON.stringify(results,null,2));
   console.log('NOTE_STRESS',name,JSON.stringify(result));
   if(errors.length||crashes.length||motion.travel<500)throw Error('Invalid stress run '+name);
   await context.close();
 }
 }finally{await browser.close();fs.writeFileSync('note-stress.json',JSON.stringify(results,null,2));}
})().catch(e=>{console.error(e);process.exit(1)});
