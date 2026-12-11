const {chromium}=require(process.env.RUNNER_TEMP+'/vue-browser/node_modules/playwright');
(async()=>{
 const browser=await chromium.launch({headless:true});const page=await browser.newPage({viewport:{width:390,height:844}});const errors=[];page.on('pageerror',e=>errors.push(e.message));
 try{
 await page.goto('http://127.0.0.1:8797/');
 await page.getByRole('button',{name:'Создать'}).click();await page.getByRole('textbox',{name:'Название',exact:true}).fill('Проверка Vue');
 await page.getByRole('button',{name:'Чек-лист',exact:true}).click();
 await page.locator('textarea').fill('Новая задача');await page.getByRole('checkbox').check();
 await page.getByRole('button',{name:'Закрыть'}).click();
 await page.reload();await page.getByRole('button',{name:/Проверка Vue/}).click();
 if(await page.locator('textarea').inputValue()!=='Новая задача'||!await page.getByRole('checkbox').isChecked())throw Error('Reload lost text/check state');
 await page.screenshot({path:'vue-editor.png'});
 if(errors.length)throw Error(errors.join('; '));console.log('VUE_BROWSER_OK');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
