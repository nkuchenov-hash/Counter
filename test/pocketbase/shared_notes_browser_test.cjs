const {chromium}=require('playwright');
(async()=>{
 const [url,key]=process.argv.slice(2);
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN || 'google-chrome',headless:true,args:['--no-sandbox']});
 try{
 const a=await browser.newPage({viewport:{width:360,height:800}}), b=await browser.newPage({viewport:{width:1100,height:800}}), read=await browser.newPage();
 const errors=[]; for(const p of [a,b,read])p.on('pageerror',e=>errors.push(e.message));
 await Promise.all([a.goto(url+'#edit='+key),b.goto(url+'#edit='+key),read.goto(url)]);
 await a.getByRole('button',{name:'Добавить',exact:true}).waitFor();
 if(await read.getByRole('button',{name:'Добавить',exact:true}).isVisible())throw Error('View-only can edit');
 await a.getByRole('textbox',{name:'Новый пункт'}).fill('Хлеб');
 await a.getByRole('button',{name:'Добавить',exact:true}).click();
 await b.getByRole('checkbox',{name:'Хлеб'}).waitFor({timeout:8000});
 await b.getByRole('checkbox',{name:'Хлеб'}).check();
 await a.waitForFunction(()=>[...document.querySelectorAll('input[type=checkbox]')].some(x=>x.checked&&x.getAttribute('aria-label')==='Хлеб'));
 if(process.env.SHARED_NOTE_SCREENSHOT)await a.screenshot({path:process.env.SHARED_NOTE_SCREENSHOT});
 const row=a.locator('li').filter({hasText:'Хлеб'});
 await row.getByRole('button',{name:'Удалить пункт'}).click();
 await b.getByRole('checkbox',{name:'Хлеб'}).waitFor({state:'detached',timeout:8000});
 if(errors.length)throw Error(errors.join('\n'));
 if(await a.evaluate(()=>document.documentElement.scrollWidth>innerWidth))throw Error('Mobile overflow');
 console.log('Browser: mobile + desktop live add/check/delete; read-only no controls, no errors; responsive PASS');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1)});
