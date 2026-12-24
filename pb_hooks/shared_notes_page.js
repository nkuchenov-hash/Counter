/// <reference path="../pb_data/types.d.ts" />
const esc=s=>String(s).replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
function render(data) {
    const title=data.title||"Заметка LIFE OS";
    const checks=data.items.filter(x=>x.type==="checklist");
    const count=checks.filter(x=>x.checked).length;
    const desc=(checks.length?count+" из "+checks.length+" выполнено · ":"")+data.items.filter(x=>x.text.trim()).slice(0,5).map(x=>(x.type==="checklist"?(x.checked?"✓ ":"☐ "):"")+x.text).join(" · ");
    return `<!doctype html><html lang="ru"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)} · LIFE OS</title><meta name="robots" content="noindex,nofollow"><meta property="og:type" content="website"><meta property="og:site_name" content="LIFE OS"><meta property="og:title" content="${esc(title)}"><meta property="og:description" content="${esc(desc.slice(0,400))}"><meta name="description" content="${esc(desc.slice(0,400))}">
<style>
:root{color-scheme:light dark;--bg:#f4f4f5;--paper:#fff;--fg:#202124;--muted:#65676a;--line:#e4e4e7;--accent:#3070ca}@media(prefers-color-scheme:dark){:root{--bg:#141416;--paper:#202024;--fg:#f0f0f0;--muted:#aaa;--line:#38383d;--accent:#83b8ff}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.5 system-ui,sans-serif}main{max-width:680px;margin:0 auto;padding:24px 18px 48px}header{font-weight:700;letter-spacing:.13em;font-size:12px;color:var(--muted);margin-bottom:20px}section{background:var(--paper);border:1px solid var(--line);border-radius:20px;padding:24px}h1{font-size:clamp(24px,6vw,36px);line-height:1.15;overflow-wrap:anywhere;margin:0 0 8px}#count,#message{font-size:13px;color:var(--muted)}#message{min-height:22px;margin-top:12px}ul{margin:16px 0;padding:0;list-style:none}li{display:flex;align-items:flex-start;gap:12px;padding:12px 0;border-bottom:1px solid var(--line)}li:last-child{border-bottom:0}input[type=checkbox]{width:22px;height:22px;margin:2px 0;accent-color:var(--accent);flex:none}span.item{flex:1;white-space:pre-wrap;overflow-wrap:anywhere;min-width:0}textarea{flex:1;border:1px solid var(--line);border-radius:10px;background:var(--paper);color:var(--fg);font:inherit;padding:8px;resize:vertical;min-width:0}button{font:inherit;cursor:pointer;border:0;border-radius:12px;padding:8px 12px;color:var(--fg);background:var(--bg);min-height:40px}button.primary{color:white;background:#2c66bc;font-weight:600}button:disabled{opacity:.5;cursor:default}#add{display:flex;gap:8px;align-items:flex-start}#add[hidden]{display:none}#new{width:100%;min-height:44px}footer{margin-top:20px;text-align:center;color:var(--muted);font-size:12px}.done .item{text-decoration:line-through;color:var(--muted)}[hidden]{display:none!important}
</style></head><body><main><header>LIFE OS · ОБЩАЯ ЗАМЕТКА</header><section><h1 id="title">${esc(title)}</h1><div id="count">${checks.length?esc(count+" из "+checks.length+" выполнено"):""}</div><ul id="items">${data.items.map(i=>'<li><span class="item">'+esc((i.type==="checklist"?(i.checked?"✓ ":"☐ "):"")+i.text)+'</span></li>').join("")}</ul><form id="add" hidden><textarea rows="1" id="new" maxlength="10000" placeholder="Добавить пункт" aria-label="Новый пункт"></textarea><button class="primary" type="submit">Добавить</button></form><div id="message" role="status">Загрузка…</div></section><footer>По ссылке открывается только эта заметка</footer></main>
<script>
(()=>{"use strict";
const editKey=new URLSearchParams(location.hash.slice(1)).get("edit")||"";
const edit=/^[a-f0-9]{64}$/.test(editKey), api=location.pathname.replace(/\\/$/,"")+"/data";
let busy=false, state=null, editingId=null, lastError=false, refreshBusy=false, addDraft=null;
const el=id=>document.getElementById(id);
function status(s){el("message").textContent=s;}
function view(d){
 state=d;el("title").textContent=d.title||"Заметка LIFE OS";
 const checks=d.items.filter(i=>i.type==="checklist");el("count").textContent=checks.length?checks.filter(i=>i.checked).length+" из "+checks.length+" выполнено":"";
 const list=el("items"); list.replaceChildren();
 for(const item of d.items){
 const row=document.createElement("li"); row.className=item.checked?"done":"";
 if(item.type==="checklist"){const check=document.createElement("input");check.type="checkbox";check.checked=item.checked;check.disabled=!edit;check.setAttribute("aria-label",item.text||"Пункт");check.onchange=()=>{check.disabled=true;const wanted=check.checked;send({action:"check",id:item.id,checked:wanted,before:item.checked},()=>{check.checked=item.checked;check.disabled=false;});};row.append(check);}
 const label=document.createElement("span");label.className="item";label.textContent=item.text;row.append(label);
 if(edit){const change=document.createElement("button");change.type="button";change.textContent="✎";change.setAttribute("aria-label","Редактировать пункт");change.onclick=()=>{if(busy||editingId)return;editingId=item.id;const input=document.createElement("textarea");input.value=item.text;input.maxLength=10000;input.rows=2;const save=document.createElement("button");save.textContent="✓";save.setAttribute("aria-label","Сохранить");const cancel=document.createElement("button");cancel.textContent="×";cancel.setAttribute("aria-label","Отмена");label.replaceWith(input);change.replaceWith(save,cancel);input.focus();save.onclick=()=>{save.disabled=true;send({action:"text",id:item.id,before:item.text,text:input.value},()=>{save.disabled=false;});};cancel.onclick=()=>{editingId=null;view(state);refresh();};};row.append(change);
 const del=document.createElement("button");del.textContent="×";del.type="button";del.setAttribute("aria-label","Удалить пункт");del.onclick=()=>{if(editingId)return;send({action:"delete",id:item.id,before:item.text,beforeChecked:item.checked});};row.append(del);}
 list.append(row);}
}
async function refresh(){if(busy||editingId||refreshBusy)return;refreshBusy=true;try{const r=await fetch(api,{cache:"no-store"});if(!r.ok)throw Error(r.status===404?"Ссылка больше недоступна":"Не удалось обновить");const data=await r.json();if(!busy&&!editingId){if(JSON.stringify(data)!==JSON.stringify(state))view(data);if(!lastError)status(edit?"Можно редактировать":"Только просмотр");el("add").hidden=!edit;}}catch(e){if(!busy){status(e.message);if(!state||e.message==="Ссылка больше недоступна"){el("items").replaceChildren();el("title").textContent="Заметка недоступна";el("count").textContent="";el("add").hidden=true;}}}finally{refreshBusy=false;}}
async function send(op,fail){if(busy){fail?.();return false;}busy=true;lastError=false;status("Сохранение…");try{const r=await fetch(api,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({...op,editKey})});if(!r.ok)throw Error(r.status===409?"Пункт уже изменён другим участником. Обновите список перед повтором.":r.status===403?"Нет права редактировать":"Нет связи или ссылка недоступна. Изменения не сохранены.");const data=await r.json();editingId=null;view(data);status("Сохранено");return true;}catch(e){lastError=true;status(e.message);fail?.();return false;}finally{busy=false;}}
el("add").onsubmit=async e=>{e.preventDefault();const input=el("new"),value=input.value.trim();if(!value||editingId)return;if(!addDraft||addDraft.text!==value)addDraft={id:crypto.randomUUID(),text:value};if(await send({action:"add",...addDraft})){addDraft=null;if(input.value.trim()===value)input.value="";}};
document.addEventListener("visibilitychange",()=>{if(!document.hidden)refresh();});setInterval(()=>{if(!document.hidden)refresh();},2000);refresh();
})();
</script></body></html>`;
}
module.exports={render};
