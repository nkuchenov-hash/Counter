import {chromium} from '@playwright/test';import {mkdirSync,writeFileSync} from 'node:fs';import assert from 'node:assert/strict';
const dir='/tmp/parity';mkdirSync(dir,{recursive:true});const browser=await chromium.launch();
const candidates=[['html','http://127.0.0.1:4182/vanilla.html'],['react','http://127.0.0.1:4182/react.html'],['vue','http://127.0.0.1:4182/vue.html'],['intraweb','http://127.0.0.1:4181/Lab/index.html']];
const report=[];let failure=false;
for(const viewport of [{width:1280,height:800},{width:390,height:844}]){
 let reference=null;
 for(const [name,url] of candidates){const ctx=await browser.newContext({viewport});const p=await ctx.newPage();const iw=name==='intraweb';try{
 await p.goto(url);await p.locator('html[data-ready=true]').waitFor({state:'attached',timeout:20000});await p.evaluate(()=>document.fonts.ready);
 const selectors=iw?['#Lab','#HeaderRow','#NotePanel','#TitleEdit','#BodyEdit','#CategoryEdit','#SaveButton','#TimerPanel','#TimerButton','#PlanPanel','#PlanButton','#TimelinePanel','#Timeline','#Entry0','#EntryName0','#EntryTime0']:['main','header','.panel:nth-of-type(1)','#title','#body','#category','#save','.panel:nth-of-type(2)','#timer','.panel:nth-of-type(3)','#plan','.panel:nth-of-type(4)','.list','.entry:first-child','.entry:first-child span:first-child','.entry:first-child span:last-child'];
 const rects=await p.evaluate(selectors=>selectors.map(s=>{const e=document.querySelector(s);if(!e)throw Error('Missing '+s);const r=e.getBoundingClientRect(),c=getComputedStyle(e);return {x:r.x,y:r.y,w:r.width,h:r.height,font:c.fontFamily,size:c.fontSize,bg:c.backgroundColor,display:c.display,lineHeight:c.lineHeight,margin:c.margin,padding:c.padding,html:e.outerHTML.slice(0,350)}}),selectors);
 await p.screenshot({path:dir+'/'+name+'-'+viewport.width+'-initial.png',fullPage:true});
 const list=p.locator(iw?'#Timeline':'.list');await list.evaluate(e=>e.scrollTop=0);await list.scrollIntoViewIfNeeded();
 const before=await list.evaluate(e=>e.scrollTop);await list.hover();await p.mouse.wheel(0,600);await p.waitForTimeout(300);const after=await list.evaluate(e=>e.scrollTop);assert(after>before,'No real scroll movement');
 await p.screenshot({path:dir+'/'+name+'-'+viewport.width+'-scrolled.png'});
 if(!reference)reference=rects;
 const deviations=rects.map((r,i)=>({element:selectors[i],dx:r.x-reference[i].x,dy:r.y-reference[i].y,dw:r.w-reference[i].w,dh:r.h-reference[i].h,fontMatches:r.font===reference[i].font,sizeMatches:r.size===reference[i].size,actualFont:r.font,expectedFont:reference[i].font,actualSize:r.size,expectedSize:reference[i].size})).filter(x=>Math.max(...['dx','dy','dw','dh'].map(k=>Math.abs(x[k])))>2||!x.fontMatches||!x.sizeMatches);
 const passed=deviations.length===0;failure||=!passed;
 report.push({name,viewport,passed,scroll:{before,after},deviations,rects});
 }catch(e){failure=true;report.push({name,viewport,passed:false,error:String(e)});await p.screenshot({path:dir+'/'+name+'-'+viewport.width+'-error.png',fullPage:true}).catch(()=>{})}finally{await ctx.close()}}
}
await browser.close();writeFileSync(dir+'/report.json',JSON.stringify(report,null,2));console.log('PARITY',JSON.stringify(report.map(({rects,...r})=>r),null,2));console.log('RECTS',JSON.stringify(report.filter(x=>x.viewport.width===1280).map(x=>({name:x.name,rects:x.rects})),null,2));if(failure)process.exitCode=1;
