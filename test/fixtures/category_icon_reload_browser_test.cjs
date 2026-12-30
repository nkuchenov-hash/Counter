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
      const search=page.getByRole('textbox').last();
      // Tap Person, the first visible item in the default full catalog.
      // Russian/English search is covered by the separate Chrome widget
      // suite; do not make persistence depend on a browser automation
      // text-input focus reset. Flutter canvas virtual grid tiles do not
      // have reliable aria-role names, so use visible control geometry.
      const bounds=await search.boundingBox();
      assert.ok(bounds,'Search box must be laid out');
      const modalWidth=Math.min(710,viewport.width);
      const modalLeft=(viewport.width-modalWidth)/2;
      const modalRight=modalLeft+modalWidth;
      await page.mouse.click(modalLeft+44,bounds.y+bounds.height+35);
      // Current preview row: star then Outline/Fill. Use native accessible
      // buttons if available, otherwise hit the displayed control geometry.
      async function clickStar(remove) {
        const name=remove?/Remove from favorites/:/Add to favorites/;
        const star=page.getByRole('button',{name});
        if(await star.count()) await star.first().click();
        else {
          const b=await page.getByRole('textbox').last().boundingBox();
          assert.ok(b);
          await page.mouse.click(modalRight-187,b.y-70);
        }
      }
      async function waitFavorites(raw) {
        await page.waitForFunction(async expected=>new Promise(resolve=>{
          const request=indexedDB.open('lifeos_category_journal_v1',2);
          request.onsuccess=()=>{
            const db=request.result;
            const query=db.transaction('entry').objectStore('entry').index('record').get(['icon_preferences','legacy']);
            query.onsuccess=()=>{resolve(query.result?.value?.quick===expected);db.close();};
            query.onerror=()=>{resolve(false);db.close();};
          };request.onerror=()=>resolve(false);
        }),raw);
      }
      await clickStar(false);
      await page.waitForFunction(()=>window.__lifeosIconFixture.favorites.includes('person'));
      await waitFavorites('["person","dog"]');
      const fill=page.getByLabel('Fill',{exact:true});
      if(await fill.count()) await fill.first().click();
      else await page.mouse.click(modalRight-54,bounds.y-70);
      async function applyPicker() {
        const button=page.getByRole('button',{name:'Apply',exact:true});
        if(await button.count()) await button.first().click();
        else {
          const bottom=viewport.width<700?viewport.height:
              (viewport.height+Math.min(690,viewport.height-70))/2;
          await page.mouse.click(modalRight-64,bottom-33);
        }
      }
      await applyPicker();
      const save=page.getByRole('button',{name:'Save',exact:true});
      if(await save.count()) await save.first().click();
      else await page.mouse.click(viewport.width-60,viewport.height-33);
      await page.waitForFunction(()=>window.__lifeosIconFixture.saved===1 && window.__lifeosIconFixture.key==='person' && window.__lifeosIconFixture.filled===true);
      // Actual browser navigation, not a reconstruction inside the test isolate.
      await page.reload();
      await page.waitForFunction(()=>window.__lifeosIconFixture?.ready===true,{},{timeout:90000});
      const after=await page.evaluate(()=>window.__lifeosIconFixture);
      assert.equal(after.key,'person');
      assert.equal(after.filled,true);
      assert.deepEqual(after.favorites,['person','dog']);
      assert.equal(after.saved,0);
      if(process.env.LIFEOS_ICON_SCREENSHOTS) await page.screenshot({
        path:resolve(process.env.LIFEOS_ICON_SCREENSHOTS,'after-reload-'+viewport.width+'.png')
      });
      assert.equal(await page.evaluate(()=>localStorage.getItem('flutter.takto.category.icon_quick_collection.v1')),JSON.stringify('["dog"]'));
      await page.getByRole('button',{name:/Choose icon/}).click();
      await clickStar(true);
      await page.waitForFunction(()=>window.__lifeosIconFixture.favorites.length===1);
      await applyPicker();
      // Verify the exact committed IndexedDB favorite record before reload.
      await waitFavorites('["dog"]');
      await page.reload();
      await page.waitForFunction(()=>window.__lifeosIconFixture?.ready===true,{},{timeout:90000});
      assert.deepEqual(await page.evaluate(()=>window.__lifeosIconFixture.favorites),['dog']);
      assert.equal(await page.evaluate(()=>window.__lifeosIconFixture.key),'person');
      assert.deepEqual(errors,[]);
      console.log('Actual Chrome editor save, star add/remove and full page reload with localStorage quota: PASS '+viewport.width);
      } catch(error) {
        console.error('Fixture state:',await page.evaluate(()=>window.__lifeosIconFixture));
        console.error('Rendered accessible controls:',await page.locator('[aria-label]').evaluateAll(nodes=>nodes.map(n=>({label:n.getAttribute('aria-label'),role:n.getAttribute('role')})).slice(0,100)));
        if(process.env.LIFEOS_ICON_SCREENSHOTS) await page.screenshot({
          path:resolve(process.env.LIFEOS_ICON_SCREENSHOTS,'failure-'+viewport.width+'.png')
        });
        throw error;
      } finally {await ctx.close();}
    }
  }finally{await browser.close();server.close();}
})().catch(err=>{console.error(err);process.exit(1);});
