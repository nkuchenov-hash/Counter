// Compare actual scroll updates and browser frame cadence, not idle FPS.
const { chromium } = require(process.env.RUNNER_TEMP + '/lab-browser/node_modules/playwright');
const fs = require('node:fs');
const crypto = require('node:crypto');
const base = 'http://127.0.0.1:8765/Counter/design-ideas/flutter-editor-lab/';
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
function summary(times) {
  const d = times.slice(1).map((t,i) => t-times[i]).filter(x=>x>0);
  const sorted = [...d].sort((a,b)=>a-b);
  return {samples:times.length, medianMs:sorted[Math.floor(sorted.length*.5)]??null,
    p95Ms:sorted[Math.min(sorted.length-1,Math.floor(sorted.length*.95))]??null,
    gapsOver33Ms:d.filter(x=>x>33.4).length};
}
(async()=>{
  const browser=await chromium.launch({headless:true});
  const result={revision:process.env.GITHUB_SHA, environment:'headless Chromium; not a native-device FPS certification', scenarios:{}};
  try {
    for(const kind of ['html','flutter']) {
      const page=await browser.newPage({viewport:{width:1280,height:1100},deviceScaleFactor:1});
      await page.route('**/*',r=>r.request().url().startsWith('http://127.0.0.1:8765/')||/^(data:|blob:)/.test(r.request().url())?r.continue():r.abort());
      const scroll=[];
      page.on('console',m=>{const s=m.text(); if(s.startsWith('LAB_SCROLL_METRICS ')) {
        try{scroll.push(JSON.parse(s.substring('LAB_SCROLL_METRICS '.length)));}catch(e){}
      }});
      await page.goto(base+(kind==='html'?'reference/notes-editors.html':'?perf=1'));
      let point={x:640,y:690};
      if(kind==='html'){
        await page.locator('#view [data-view="plan"]').click();
        await page.locator('#mode [data-mode="existing"]').click();
        const b=await page.locator('.screen .scroll').boundingBox();
        if(b)point={x:b.x+b.width/2,y:b.y+b.height*.45};
      }else await page.locator('flutter-view').waitFor({timeout:60000});
      await page.waitForTimeout(1500);
      await page.evaluate(()=>{
        window.labRaf=[];window.labScroll=[];
        document.addEventListener('scroll',e=>{
          if(e.target.matches?.('.screen .scroll'))window.labScroll.push([performance.now(),e.target.scrollTop]);
        },true);
        window.labMeasure=true;
        const frame=t=>{if(window.labMeasure){window.labRaf.push(t);requestAnimationFrame(frame);}};
        requestAnimationFrame(frame);
      });
      const cdp=await page.context().newCDPSession(page);
      const frames=[];let previous='';
      cdp.on('Page.screencastFrame',async e=>{
        const hash=crypto.createHash('sha1').update(e.data).digest('hex');
        if(hash!==previous){frames.push(e.metadata.timestamp*1000);previous=hash;}
        try{await cdp.send('Page.screencastFrameAck',{sessionId:e.sessionId});}catch{}
      });
      await cdp.send('Page.startScreencast',{format:'jpeg',quality:45,maxWidth:640,maxHeight:550,everyNthFrame:1});
      await page.mouse.move(point.x,point.y);
      for(const delta of [80,-80]){
        for(let j=0;j<10;j++){await page.mouse.wheel(0,delta);await wait(55);}
        await wait(450);
      }
      await cdp.send('Page.stopScreencast');
      const data=await page.evaluate(()=>{window.labMeasure=false;return {raf:window.labRaf,scroll:window.labScroll};});
      const bursts=kind==='html'?[data.scroll]:scroll;
      result.scenarios[kind]={input:point,browserRaf:summary(data.raf),changedScreencastFrames:summary(frames),scrollBursts:bursts.map(b=>({motion:summary(b.map(v=>v[0])),travel:b.slice(1).reduce((a,v,i)=>a+Math.abs(v[1]-b[i][1]),0)})),scrollSamples:bursts};
      await page.close();
    }
  }finally{await browser.close();fs.writeFileSync('lab-motion-benchmark.json',JSON.stringify(result,null,2));console.log(JSON.stringify(result.scenarios));}
})().catch(e=>{console.error(e);process.exit(1)});
