const { chromium } = require('playwright');
const { readFile } = require('node:fs/promises');
const { createServer } = require('node:http');
const { resolve, extname, sep } = require('node:path');
const assert = require('node:assert/strict');

(async () => {
  const root = resolve(process.argv[2]);
  const html = '<!doctype html><html><head><base href="/"><meta name="viewport" content="width=device-width, initial-scale=1"></head><body><script src="/flutter_bootstrap.js" async></script></body></html>';
  const mime = { '.js':'application/javascript', '.json':'application/json',
    '.wasm':'application/wasm', '.css':'text/css', '.png':'image/png',
    '.ttf':'font/ttf','.otf':'font/otf','.woff2':'font/woff2' };
  const server = createServer(async (req,res) => {
    const path = new URL(req.url,'http://127.0.0.1').pathname;
    if(path === '/' || path === '/index.html'){
      res.writeHead(200,{'Content-Type':'text/html'}).end(html);return;
    }
    const local=resolve(root,'.'+path);
    if(!local.startsWith(root+sep)){res.writeHead(404).end();return;}
    try {const bytes=await readFile(local);
      res.writeHead(200,{'Content-Type':mime[extname(local)]||'application/octet-stream'}).end(bytes);
    } catch {res.writeHead(404).end();}
  });
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const origin='http://127.0.0.1:'+server.address().port;
  const browser=await chromium.launch({executablePath:process.env.CHROME_BIN || 'google-chrome',headless:true,args:['--no-sandbox']});
  try {
    for(const viewport of [{width:390,height:844},{width:1440,height:900}]){
      const ctx=await browser.newContext({viewport});
      const page=await ctx.newPage();
      const errors=[];page.on('pageerror',err=>errors.push(err.message));
      try {
      // No app network access: only the isolated static fixture on this origin.
      await page.route('**/*',route=>route.request().url().startsWith(origin+'/')?route.continue():route.abort());
      await page.addInitScript(()=>{
        if(sessionStorage.getItem('quota-seeded'))return;
        localStorage.setItem('flutter.takto.category.icon_quick_collection.v1',JSON.stringify('["dog"]'));
        for(const size of [262144,4096,128,1]){
          const chunk='x'.repeat(size);
          for(let index=0;index<20000;index++){
            try{localStorage.setItem('quota-'+size+'-'+index,chunk);}
            catch{break;}
          }
        }
        let blocked=false;
        try{localStorage.setItem('quota-probe','x'.repeat(100));}
        catch(error){blocked=error.name==='QuotaExceededError';}
        if(!blocked)throw new Error('Real localStorage quota was not reached');
        sessionStorage.setItem('quota-seeded','true');
      });
      await page.goto(origin+'/');
      await page.waitForFunction(()=>window.__lifeosIconFixture?.ready===true,{},{timeout:90000});
      assert.deepEqual(await page.evaluate(()=>window.__lifeosIconFixture.favorites),['dog']);
      const choose=page.getByRole('button',{name:/Choose icon/});
      await choose.click();
      await page.getByRole('textbox').last().fill('toilet');
      await page.getByRole('button',{name:/^Toilet$/i}).first().click();
      await page.getByRole('button',{name:/Add to favorites/}).click();
      await page.waitForFunction(()=>window.__lifeosIconFixture.favorites.includes('fluent__toilet'));
      await page.getByLabel('Fill',{exact:true}).click();
      await page.getByRole('button',{name:'Apply',exact:true}).click();
      await page.getByRole('button',{name:'Save',exact:true}).click();
      await page.waitForFunction(()=>window.__lifeosIconFixture.saved===1 && window.__lifeosIconFixture.key==='fluent__toilet' && window.__lifeosIconFixture.filled===true);
      // Actual browser navigation, not a reconstruction inside the test isolate.
      await page.reload();
      await page.waitForFunction(()=>window.__lifeosIconFixture?.ready===true,{},{timeout:90000});
      const after=await page.evaluate(()=>window.__lifeosIconFixture);
      assert.equal(after.key,'fluent__toilet');
      assert.equal(after.filled,true);
      assert.deepEqual(after.favorites,['fluent__toilet','dog']);
      assert.equal(after.saved,0);
      if(process.env.LIFEOS_ICON_SCREENSHOTS) await page.screenshot({
        path:resolve(process.env.LIFEOS_ICON_SCREENSHOTS,'after-reload-'+viewport.width+'.png')
      });
      assert.equal(await page.evaluate(()=>localStorage.getItem('flutter.takto.category.icon_quick_collection.v1')),JSON.stringify('["dog"]'));
      await page.getByRole('button',{name:/Choose icon/}).click();
      await page.getByRole('button',{name:/Remove from favorites/}).click();
      await page.waitForFunction(()=>window.__lifeosIconFixture.favorites.length===1);
      await page.getByRole('button',{name:'Apply',exact:true}).click();
      // Verify the exact committed IndexedDB favorite record before reload.
      await page.waitForFunction(async()=>new Promise(resolve=>{
        const request=indexedDB.open('lifeos_category_journal_v1',2);
        request.onsuccess=()=>{
          const db=request.result;
          const query=db.transaction('entry').objectStore('entry').index('record').get(['icon_preferences','legacy']);
          query.onsuccess=()=>{resolve(query.result?.value?.quick==='["dog"]');db.close();};
          query.onerror=()=>{resolve(false);db.close();};
        };request.onerror=()=>resolve(false);
      }));
      await page.reload();
      await page.waitForFunction(()=>window.__lifeosIconFixture?.ready===true,{},{timeout:90000});
      assert.deepEqual(await page.evaluate(()=>window.__lifeosIconFixture.favorites),['dog']);
      assert.equal(await page.evaluate(()=>window.__lifeosIconFixture.key),'fluent__toilet');
      assert.deepEqual(errors,[]);
      console.log('Actual Chrome editor save, star add/remove and full page reload with localStorage quota: PASS '+viewport.width);
      } catch(error) {
        console.error('Rendered accessible controls:',await page.locator('[aria-label]').evaluateAll(nodes=>nodes.map(n=>({label:n.getAttribute('aria-label'),role:n.getAttribute('role')})).slice(0,100)));
        if(process.env.LIFEOS_ICON_SCREENSHOTS) await page.screenshot({
          path:resolve(process.env.LIFEOS_ICON_SCREENSHOTS,'failure-'+viewport.width+'.png')
        });
        throw error;
      } finally {await ctx.close();}
    }
  }finally{await browser.close();server.close();}
})().catch(err=>{console.error(err);process.exit(1);});
