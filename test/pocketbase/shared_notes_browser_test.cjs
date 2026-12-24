const {chromium}=require('playwright');
const {readFileSync}=require('node:fs');
const {resolve}=require('node:path');
(async()=>{
 const [url,key]=process.argv.slice(2);
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN || 'google-chrome',headless:true,args:['--no-sandbox']});
 try{
   const origin='https://nkuchenov-hash.github.io/Counter/';
   const read=await browser.newPage({viewport:{width:360,height:800},javaScriptEnabled:false});
   await read.goto(url);
   if(await read.locator('meta[property="og:title"]').getAttribute('content')!=='Список продуктов')throw Error('Missing OG title');
   const canonical='https://137-22-146-109.sslip.io'+new URL(url).pathname;
   if(await read.locator('meta[property="og:url"]').getAttribute('content')!==canonical)throw Error('Missing read-only canonical OG URL');
   if(await read.locator('link[rel="canonical"]').getAttribute('href')!==canonical)throw Error('Missing canonical link');
   if(await read.locator('meta[property="og:type"]').getAttribute('content')!=='website')throw Error('Missing OG type');
   if(await read.locator('meta[property="og:image:type"]').getAttribute('content')!=='image/png')throw Error('Missing OG image MIME');
   if(!(await read.locator('meta[name="robots"]').getAttribute('content')).includes('noindex'))throw Error('Shared notes must remain excluded from indexing');
   if(!(await read.locator('meta[property="og:description"]').getAttribute('content')).includes('Молоко'))throw Error('Missing preview entries');
   if(!(await read.locator('meta[property="og:image"]').getAttribute('content')).endsWith('Icon-512.png'))throw Error('Missing OG image');
   if(!(await read.locator('a#editor').getAttribute('href')).startsWith(origin+'shared-editor.html#shared-note='))throw Error('Wrong canonical editor path');
   if(await read.locator('input,textarea,button').count())throw Error('Duplicate HTML editor controls');
   if(await read.evaluate(()=>document.documentElement.scrollWidth>innerWidth))throw Error('Mobile overflow');
   const a=await browser.newPage({viewport:{width:360,height:800}});
   const errors=[];a.on('pageerror',e=>errors.push(e.message));
   const release='c'.repeat(40);
   const guest=readFileSync(resolve(__dirname,'../../web/shared-editor.html'),'utf8');
   const requests=[];a.on('request',req=>requests.push(req.url()));
   // Verify the exact production redirect and credentials boundary without
   // making the actual public release or external crawler part of this test.
   await a.route(origin+'**',async route=>{
     const target=route.request().url();
     if(target.includes(key))throw Error('Edit capability in HTTP request');
     if(target.endsWith('shared-editor-ready.json'))await route.fulfill({status:200,contentType:'application/json',headers:{'Access-Control-Allow-Origin':'*'},body:'{"version":1}'});
     else if(target.endsWith('shared-editor.html'))await route.fulfill({status:200,contentType:'text/html',body:guest});
     else if(target.endsWith('lifeos-build.txt'))await route.fulfill({status:200,contentType:'text/plain',body:release+'\n'});
     else if(target.endsWith('flutter_bootstrap.js?v='+release))await route.fulfill({status:200,contentType:'application/javascript',body:'window.fixtureBootstrapLoaded=true'});
     else await route.abort();
   });
   await a.goto(url+'#edit='+key);
   await a.waitForURL(u=>u.origin==='https://nkuchenov-hash.github.io'&&u.hash.includes('edit='+key));
   if(!a.url().includes('#shared-note='))throw Error('Missing share navigation');
   await a.waitForFunction(()=>window.fixtureBootstrapLoaded===true);
   if(!requests.some(r=>r.endsWith('flutter_bootstrap.js?v='+release)))throw Error('Missing versioned guest bootstrap');
   if(requests.some(r=>r.includes(key)||r.includes('accounts.google.com')||r.includes('apis.google.com')))throw Error('Guest capability or OAuth leak');
   if(!a.url().includes('edit='+key))throw Error('Lost edit capability on bootstrap');
   if(errors.length)throw Error(errors.join('\n'));
   console.log('Browser: semantic and safe OG preview, no duplicate editor, canonical guest fragment navigation PASS');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1)});
