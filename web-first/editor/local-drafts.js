// HTML-first migration: local draft persistence around the original approved UI.
// No work is scheduled by scroll events. Server synchronization is deliberately
// not connected until the structured document mapping is complete.
(() => {
  const DB = 'life-os-html-editor-lab-v1', store = 'workspace';
  const open = () => new Promise((resolve,reject) => {
    const req = indexedDB.open(DB,1);
    req.onupgradeneeded = () => req.result.createObjectStore(store);
    req.onsuccess = () => resolve(req.result); req.onerror = () => reject(req.error);
  });
  const read = db => new Promise((resolve,reject) => {
    const req=db.transaction(store,'readonly').objectStore(store).get('current');
    req.onsuccess=()=>resolve(req.result);req.onerror=()=>reject(req.error);
  });
  const write = (db,value) => new Promise((resolve,reject) => {
    const tx=db.transaction(store,'readwrite');
    tx.objectStore(store).put(value,'current');
    tx.oncomplete=resolve;tx.onerror=()=>reject(tx.error);tx.onabort=()=>reject(tx.error);
  });
  // Stored content originates from editing/paste. Do not revive executable
  // markup on reload. Preserve normal formatting and inline SVG drawings.
  function clean(html) {
    const t=document.createElement('template');t.innerHTML=String(html??'');
    const allowed=new Set('P DIV SPAN BR H1 H2 H3 H4 H5 H6 B STRONG I EM U S STRIKE MARK FONT A UL OL LI LABEL INPUT BLOCKQUOTE HR FIGURE FIGCAPTION IMG AUDIO SOURCE DETAILS SUMMARY SMALL TABLE THEAD TBODY TFOOT TR TD TH PRE CODE SVG G PATH LINE POLYLINE POLYGON RECT CIRCLE ELLIPSE TEXT TSPAN'.split(' '));
    for(const n of [...t.content.querySelectorAll('*')]){
      if(!allowed.has(n.tagName.toUpperCase())){n.remove();continue;}
      for(const a of [...n.attributes]){
        const name=a.name.toLowerCase(),v=a.value.trim();
        if(name.startsWith('on')||['srcdoc','id','name','form','formaction','action','xmlns:xlink','xlink:href'].includes(name)){n.removeAttribute(a.name);continue;}
        if(name==='href'&&!/^https?:\/\//i.test(v))n.removeAttribute(a.name);
        if(name==='src'&&!/^data:(image\/(png|jpeg|gif|webp|bmp)|audio\/[a-z0-9.+-]+);base64,/i.test(v))n.removeAttribute(a.name);
        if(name==='style'&&/url\s*\(|expression\s*\(|@import/i.test(v))n.removeAttribute(a.name);
      }
      if(n.tagName==='INPUT'&&n.type!=='checkbox')n.remove();
      if(n.tagName==='A'){n.rel='noopener noreferrer';}
      n.classList.remove('selected-block');
    }
    return t.innerHTML;
  }
  let db, timer, saving=false, queued=false, ready=false;
  const root=document.getElementById('stage');
  const flag=(status)=>{document.documentElement.dataset.localSave=status;};
  function snapshot(){
    for(const sc of root.querySelectorAll('.screen')){
      const key=sc.dataset.id,c=sc.querySelector('.content');
      if(c){
        c.querySelectorAll('input[type=checkbox]').forEach(x=>x.toggleAttribute('checked',x.checked));
        saved[key]=clean(c.innerHTML);
      }
      const title=sc.querySelector('[data-newtitle]');
      if(title)draftTitles[key]=title.value;
      const name=sc.querySelector('.entityname,.note-title[contenteditable]');
      if(name)entityNames[key]=name.textContent;
      const form=sc.querySelector('.hostform');
      if(form)draftFields[key]={values:[...form.querySelectorAll('input,select')].map(e=>e.value),
        tags:[...form.querySelectorAll('.tag:not([data-addtag])')].map(e=>({text:e.textContent,selected:e.classList.contains('sel')}))};
    }
    return {schema:1,state:{...state},saved:{...saved},draftFields:{...draftFields},draftTitles:{...draftTitles},created:{...created},names:{...entityNames}};
  }
  async function flush(){
    if(!ready)return;
    clearTimeout(timer);
    if(saving){queued=true;return;}
    saving=true;
    try{const value=snapshot();await write(db,value);flag('saved');}
    catch(e){flag('error');console.error('Local draft save failed',e);}
    finally{saving=false;if(queued){queued=false;schedule();}}
  }
  function schedule(){if(!ready)return;clearTimeout(timer);flag('pending');timer=setTimeout(flush,450);}
  function restore(value){
    if(value?.schema!==1)return;
    const validKeys=/^(note|record|plan)-ios-b1-(create|existing)$/;
    const copy=(target,source,transform=x=>x)=>{for(const [k,v] of Object.entries(source??{}))if(validKeys.test(k))target[k]=transform(v);};
    copy(saved,value.saved,clean);copy(draftFields,value.draftFields);
    copy(draftTitles,value.draftTitles);copy(created,value.created);copy(entityNames,value.names);
    if(['note','record','plan','all'].includes(value.state?.view))state.view=value.state.view;
    if(['create','existing'].includes(value.state?.mode))state.mode=value.state.mode;
    if(['mobile','wide'].includes(value.state?.device))state.device=value.state.device;
    state.dark=value.state?.dark===true;
    root.replaceChildren();render();setup();
    for(const group of ['view','mode','device'])document.querySelectorAll('#'+group+' button').forEach(b=>b.classList.toggle('on',b.dataset[group]===state[group]));
    for(const sc of root.querySelectorAll('.screen')){
      const title=sc.querySelector('.entityname,.note-title[contenteditable]');
      if(title&&entityNames[sc.dataset.id]!==undefined)title.textContent=entityNames[sc.dataset.id];
    }
  }
  async function init(){
    root.inert=true;flag('loading');
    try{db=await open();restore(await read(db));ready=true;flag('saved');}
    catch(e){flag('error');console.error('Local draft restore failed',e);}
    finally{root.inert=false;}
    document.addEventListener('input',e=>{if(e.target.closest?.('#stage'))schedule();});
    document.addEventListener('change',e=>{if(e.target.closest?.('#stage'))schedule();});
    document.addEventListener('click',e=>{if(e.target.closest?.('#lab .controls,#stage button'))schedule();});
    new MutationObserver(records=>{
      if(records.some(r=>r.target.nodeType===1&&(r.target.matches?.('.content,.note-title')||r.target.closest?.('.content,.note-title'))))schedule();
    }).observe(root,{subtree:true,childList:true,characterData:true});
    document.addEventListener('visibilitychange',()=>{if(document.hidden&&document.documentElement.dataset.localSave==='pending')void flush();});
  }
  void init();
})();
