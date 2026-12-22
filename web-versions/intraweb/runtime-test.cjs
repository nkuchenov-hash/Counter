const {chromium}=require(process.env.RUNNER_TEMP+'/iw-browser/node_modules/playwright');
const fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({headless:true});
 const page=await browser.newPage({viewport:{width:1200,height:900}});
 const errors=[],failed=[],external=[];
 await page.route('**/*',route=>{const url=new URL(route.request().url());if(url.protocol==='http:'&&url.hostname==='127.0.0.1'&&url.port==='8796')return route.continue();external.push(url.origin);return route.abort();});
 page.on('pageerror',e=>errors.push(e.message));
 page.on('response',r=>{if(r.status()>=400)failed.push(r.status()+' '+r.url())});
 page.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
 try {
  await page.goto('http://127.0.0.1:8796/index.html');
  await page.getByText('LIFE OS — IntraWeb 17 FE',{exact:true}).waitFor({timeout:20000});
  await page.getByText('Локальный черновик открыт',{exact:true}).waitFor({timeout:15000});
  const key='lifeos-iw17-prototype:intraweb';
  if(await page.evaluate(k=>localStorage.getItem(k),key)!==null)throw Error('Fresh browser already contains a saved draft');
  const edits=page.locator('input:not([type=hidden])');
  const values=['Проверка IW17','Новый заголовок','Новый текст','Новая задача'];
  for(let i=0;i<values.length;i++)await edits.nth(i).fill(values[i]);
  await page.getByText('Изменить отметку выполнения',{exact:true}).click();
  await page.getByText('Выполнено',{exact:true}).waitFor();
  await page.getByText('Сохранить',{exact:true}).click();
  await page.getByText('Сохранено на этом устройстве',{exact:true}).waitFor();
  const saved=await page.evaluate(k=>JSON.parse(localStorage.getItem(k)),key);
  if(saved.title!==values[0]||saved.document.blocks.some((b,i)=>b.text!==values[i+1])||!saved.document.blocks[2].checked)throw Error('First save did not persist every field');
  await page.reload();
  await page.getByText('Локальный черновик открыт',{exact:true}).waitFor();
  for(let i=0;i<values.length;i++)if(await edits.nth(i).inputValue()!==values[i])throw Error('Field not restored: '+i);
  await page.getByText('Выполнено',{exact:true}).waitFor();
  if(external.length)throw Error('External requests blocked: '+external.join(', '));
  if(failed.length)throw Error('HTTP failures: '+failed.join('; '));
  console.log('IW17_RUNTIME_OK',JSON.stringify({errors,failed}));
  if(errors.length)throw Error('Runtime errors: '+errors.join('; '));
 } finally{
  console.log('IW17_DIAGNOSTICS',JSON.stringify({errors,failed,body:(await page.locator('body').innerText()).slice(0,2000)}));
  await page.screenshot({path:'iw-runtime.png',fullPage:true}).catch(()=>{});
  await browser.close();
 }
})().catch(e=>{console.error(e);process.exit(1)});
