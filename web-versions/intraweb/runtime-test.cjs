const {chromium}=require(process.env.RUNNER_TEMP+'/iw-browser/node_modules/playwright');
const fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({headless:true});
 const page=await browser.newPage({viewport:{width:1200,height:900}});
 const errors=[],failed=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('response',r=>{if(r.status()>=400)failed.push(r.status()+' '+r.url())});
 page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
 try {
  await page.goto('http://127.0.0.1:8796/index.html');
  await page.getByText('LIFE OS — IntraWeb 17 FE',{exact:true}).waitFor({timeout:20000});
  await page.getByText('Локальный черновик открыт',{exact:true}).waitFor({timeout:15000});
  const edit=page.locator('input:not([type=hidden])').first();
  await edit.fill('Проверка IW17');
  await page.getByText('Сохранить',{exact:true}).click();
  await page.getByText('Сохранено на этом устройстве',{exact:true}).waitFor();
  await page.reload();
  await page.getByText('Локальный черновик открыт',{exact:true}).waitFor();
  if(await edit.inputValue()!=='Проверка IW17')throw Error('Title not restored');
  console.log('IW17_RUNTIME_OK',JSON.stringify({errors,failed}));
  if(errors.length)throw Error('Runtime errors: '+errors.join('; '));
 } finally{
  console.log('IW17_DIAGNOSTICS',JSON.stringify({errors,failed,body:(await page.locator('body').innerText()).slice(0,2000)}));
  await page.screenshot({path:'iw-runtime.png',fullPage:true}).catch(()=>{});
  await browser.close();
 }
})().catch(e=>{console.error(e);process.exit(1)});
