/// <reference path="../pb_data/types.d.ts" />
// This HTML is only a crawler/JS-disabled read projection. The interactive
// editor is the canonical Flutter Notes surface, not a second editor.
const esc=s=>String(s).replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const app="https://nkuchenov-hash.github.io/Counter/";
// Match the canonical production origin used by shareNoteLink in pb_config.dart.
// Do not derive it from untrusted Host / forwarding headers or an edit fragment.
const publicOrigin="https://137-22-146-109.sslip.io";
function render(data,key) {
    const title=data.title||"Заметка LIFE OS";
    const checks=data.items.filter(x=>x.type==="checklist");
    const count=checks.filter(x=>x.checked).length;
    const desc=(checks.length?count+" из "+checks.length+" выполнено · ":"")+data.items.filter(x=>x.text.trim()).slice(0,8).map(x=>(x.type==="checklist"?(x.checked?"✓ ":"☐ "):"")+x.text).join(" · ");
    const preview=esc(desc.slice(0,400));
    const url=app+"shared-editor.html#shared-note="+key;
    const canonical=publicOrigin+"/api/lifeos/shared-note/"+key;
    const image=app+"icons/Icon-512.png";
    const rows=data.items.map(i=>{
        const text=esc(i.text);
        if(i.type==="heading"){const level=[1,2,3].indexOf(i.level)>=0?i.level:2;return "<h"+level+">"+text+"</h"+level+">";}
        if(i.type==="checklist")return '<p class="check"><span aria-hidden="true">'+(i.checked?"✓":"☐")+'</span><span'+(i.checked?' class="done"':'')+'>'+text+'</span></p>';
        if(i.type==="bulletedList")return "<p>• "+text+"</p>";
        if(i.type==="numberedList")return "<p>"+text+"</p>";
        if(i.type==="quote")return "<blockquote>"+text+"</blockquote>";
        if(i.type==="codeBlock")return "<pre>"+text+"</pre>";
        return "<p>"+text+"</p>";
    }).join("");
    return `<!doctype html><html lang="ru" prefix="og: https://ogp.me/ns#"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)} · LIFE OS</title><meta name="robots" content="noindex,nofollow"><link rel="canonical" href="${esc(canonical)}"><meta property="og:type" content="website"><meta property="og:url" content="${esc(canonical)}"><meta property="og:site_name" content="LIFE OS"><meta property="og:title" content="${esc(title)}"><meta property="og:description" content="${preview}"><meta name="description" content="${preview}"><meta property="og:image" content="${image}"><meta property="og:image:secure_url" content="${image}"><meta property="og:image:type" content="image/png"><meta property="og:image:width" content="512"><meta property="og:image:height" content="512"><meta property="og:image:alt" content="LIFE OS">
<style>:root{color-scheme:light dark}body{font:16px/1.5 system-ui,sans-serif;margin:0}main{max-width:680px;margin:auto;padding:20px}p{white-space:pre-wrap;overflow-wrap:anywhere;margin:6px 0}.check{display:flex;gap:12px}.done{text-decoration:line-through}a{display:inline-block;margin:12px 0}pre{white-space:pre-wrap}h1,h2,h3{line-height:1.2;overflow-wrap:anywhere}</style></head>
<body><main><h1>${esc(title)}</h1><p>${checks.length?esc(count+" из "+checks.length+" выполнено"):""}</p><a id="editor" href="${esc(url)}">Открыть в LIFE OS</a><section aria-label="Предпросмотр заметки">${rows}</section></main>
<script>(()=>{"use strict";const a=document.getElementById("editor");const edit=new URLSearchParams(location.hash.slice(1)).get("edit");if(/^[a-f0-9]{64}$/.test(edit||""))a.href+="&edit="+edit;fetch("${app}shared-editor-ready.json",{cache:"no-store",credentials:"omit",referrerPolicy:"no-referrer"}).then(r=>r.ok?r.json():null).then(m=>{if(m&&m.version===1)location.replace(a.href)}).catch(()=>{});})();</script></body></html>`;
}
// Deliberately static, cacheable, no JavaScript and no private data. Compare
// Telegram's behavior with a shared note while keeping the same HTTPS origin.
function previewControl(e) {
    const canonical=publicOrigin+"/api/lifeos/share-preview-check-20261225";
    const image=app+"icons/Icon-512.png";
    e.response.header().set("Cache-Control","public, max-age=120");
    e.response.header().set("Referrer-Policy","no-referrer");
    e.response.header().set("Content-Security-Policy","default-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'");
    return e.html(200,`<!doctype html><html lang="ru" prefix="og: https://ogp.me/ns#"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>LIFE OS — проверка карточки</title><link rel="canonical" href="${canonical}"><meta property="og:type" content="website"><meta property="og:url" content="${canonical}"><meta property="og:title" content="LIFE OS — проверка карточки"><meta property="og:description" content="Публичная тестовая страница без личных данных."><meta name="description" content="Публичная тестовая страница без личных данных."><meta property="og:site_name" content="LIFE OS"><meta property="og:image" content="${image}"><meta property="og:image:type" content="image/png"><meta property="og:image:width" content="512"><meta property="og:image:height" content="512"></head><body><h1>LIFE OS — проверка карточки</h1><p>Публичная тестовая страница без личных данных.</p></body></html>`);
}
module.exports={render,previewControl};
