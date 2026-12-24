const {chromium}=require('playwright');
(async()=>{
 const [url,key]=process.argv.slice(2);
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN || 'google-chrome',headless:true,args:['--no-sandbox']});
 try{
   const origin='https://nkuchenov-hash.github.io/Counter/';
   const read=await browser.newPage({viewport:{width:360,height:800},javaScriptEnabled:false});
   await read.goto(url);
   if(await read.locator('meta[property="og:title"]').getAttribute('content')!=='Список продуктов')throw Error('Missing OG title');
   if(!(await read.locator('meta[property="og:description"]').getAttribute('content')).includes('Молоко'))throw Error('Missing preview entries');
   if(!(await read.locator('meta[property="og:image"]').getAttribute('content')).endsWith('Icon-512.png'))throw Error('Missing OG image');
   if(!(await read.locator('a#editor').getAttribute('href')).startsWith(origin+'shared-editor.html#shared-note='))throw Error('Wrong canonical editor path');
   if(await read.locator('input,textarea,button').count())throw Error('Duplicate HTML editor controls');
   if(await read.evaluate(()=>document.documentElement.scrollWidth>innerWidth))throw Error('Mobile overflow');
   const a=await browser.newPage({viewport:{width:360,height:800}});
   const errors=[];a.on('pageerror',e=>errors.push(e.message));
   // Verify the exact production redirect and credentials boundary without
   // making the actual public release or external crawler part of this test.
   await a.route(origin+'**',async route=>{
     const target=route.request().url();
     if(target.includes(key))throw Error('Edit capability in HTTP request');
     if(target.endsWith('shared-editor-ready.json'))await route.fulfill({status:200,contentType:'application/json',headers:{'Access-Control-Allow-Origin':'*'},body:'{"version":1}'});
     else await route.fulfill({status:200,contentType:'text/html',body:'<!doctype html><title>Canonical Flutter entry</title>'});
   });
   await a.goto(url+'#edit='+key);
   await a.waitForURL(u=>u.origin==='https://nkuchenov-hash.github.io'&&u.hash.includes('edit='+key));
   if(!a.url().includes('#shared-note='))throw Error('Missing share navigation');
   if(errors.length)throw Error(errors.join('\n'));
   console.log('Browser: semantic and safe OG preview, no duplicate editor, canonical guest fragment navigation PASS');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1)});
