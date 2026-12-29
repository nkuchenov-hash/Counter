/// <reference path="../pb_data/types.d.ts" />
// Sharing is opt-in for one note. No account data or relation is returned.
const plainTypes = ["paragraph","heading","checklist","bulletedList","numberedList","quote","codeBlock"];
const baseKey = "_lifeosSharedEditBase";
const clone = v => JSON.parse(JSON.stringify(v));
const canonical = v => v === null || typeof v !== "object" ? JSON.stringify(v) :
    Array.isArray(v) ? "["+v.map(canonical).join(",")+"]" :
    "{"+Object.keys(v).sort().map(k=>JSON.stringify(k)+":"+canonical(v[k])).join(",")+"}";
const same = (a,b) => canonical(a) === canonical(b);
const doc = r => { try {return JSON.parse(r.getString("notes_delta"));} catch (_) {return null;} };
const title = r => r.getString("title").replace(/\u2060/g,"");
const text = b => Array.isArray(b.runs) && b.runs.length ? b.runs.map(r=>String(r.text||"")).join("") : String(b.text||"");
function valid(d) {
    return d && d.format==="lifeos_notes_blocks_v2" && Array.isArray(d.blocks) &&
        d.blocks.length<=300 && JSON.stringify(d).length<=180000 &&
        d.blocks.every(b=>b && typeof b.id==="string" && b.id.length>0 && b.id.length<=160 &&
            plainTypes.indexOf(b.type)>=0 && text(b).length<=10000) &&
        new Set(d.blocks.map(b=>b.id)).size===d.blocks.length;
}
function requireValid(d) {
    if (!valid(d)) throw new BadRequestError("Only text and checklist notes can be shared");
}
function getRegistry(app, field, value) {
    if (field!=="note_id" && field!=="read_key") throw new Error("invalid key");
    const rows = arrayOf(new DynamicModel({note_id:"",owner_id:"",read_key:"",edit_key:"",active:0}));
    app.db().newQuery("SELECT note_id,owner_id,read_key,edit_key,active FROM lifeos_shared_notes WHERE "+field+"={:k} LIMIT 1").bind({k:value}).all(rows);
    return rows.length ? rows[0] : null;
}
function owned(e, app) {
    if (!e.auth) throw new UnauthorizedError();
    const id=e.request.pathValue("id");
    const r=app.findRecordById("plans",id);
    if (r.getString("user_id")!==e.auth.id || r.getString("start_time")) throw new NotFoundError();
    return r;
}
function publicNote(e,app) {
    const key=e.request.pathValue("key");
    if (!/^[a-f0-9]{64}$/.test(key)) throw new NotFoundError();
    const reg=getRegistry(app,"read_key",key);
    if (!reg || !reg.active) throw new NotFoundError("Link not available");
    const r=app.findRecordById("plans",reg.note_id);
    if (r.getString("user_id")!==reg.owner_id || r.getString("start_time")) throw new NotFoundError();
    requireValid(doc(r));
    return {r,reg};
}
function tokens(reg) {
    return reg && reg.active ? {active:true,readKey:reg.read_key,editKey:reg.edit_key} : {active:false};
}
function noCache(e) {
    e.response.header().set("Cache-Control","no-store, private");
    e.response.header().set("Referrer-Policy","no-referrer");
    e.response.header().set("X-Robots-Tag","noindex, nofollow, noarchive");
}
function status(e) {
    const r=owned(e,e.app); noCache(e);
    return e.json(200,tokens(getRegistry(e.app,"note_id",r.id)));
}
function manage(e) {
    const body=e.requestInfo().body||{};
    let response;
    e.app.runInTransaction(tx=>{
        const r=owned(e,tx), old=getRegistry(tx,"note_id",r.id);
        if (body.action==="revoke") {
            tx.db().newQuery("UPDATE lifeos_shared_notes SET active=0 WHERE note_id={:id} AND owner_id={:u}").bind({id:r.id,u:e.auth.id}).execute();
            response={active:false}; return;
        }
        if (body.action!=="enable") throw new BadRequestError();
        const d=doc(r); requireValid(d);
        // Link publication must reflect the actual persisted draft, not stale local data.
        if (body.title!==title(r) || !same(body.document,d)) throw new ApiError(409,"Wait for the note to synchronize before sharing");
        if (old && old.active) { response=tokens(old); return; }
        const key=()=>$security.randomStringWithAlphabet(64,"0123456789abcdef");
        const read=key(), edit=key();
        tx.db().newQuery("INSERT INTO lifeos_shared_notes(note_id,owner_id,read_key,edit_key,active) VALUES({:id},{:u},{:r},{:e},1) ON CONFLICT(note_id) DO UPDATE SET owner_id=excluded.owner_id,read_key=excluded.read_key,edit_key=excluded.edit_key,active=1")
            .bind({id:r.id,u:e.auth.id,r:read,e:edit}).execute();
        d.meta=Object.assign({},d.meta,{shared:true});
        project(r,d); r.set("__lifeosSharedGuestWrite",true); tx.save(r);
        response={active:true,readKey:read,editKey:edit};
    });
    noCache(e); return e.json(200,response);
}
function projection(r) {
    const d=doc(r);
    return {title:title(r),items:d.blocks.map(b=>Object.assign({id:b.id,type:b.type,text:text(b),checked:!!b.checked},b.type==="heading"?{level:headingLevel(b)}:{}))};
}
function read(e) { const n=publicNote(e,e.app); noCache(e); return e.json(200,projection(n.r)); }
// The guest Flutter editor receives the same typed blocks, never account
// metadata, relations, the owner pin, or a token from the registry.
const guestBlockFields=["id","type","text","runs","checked","level","indent","alignment","bold","italic","underline","color","codeLanguage"];
const guestMarkFields=["bold","italic","underline","strike","textColor","highlightColor","link","inlineCode"];
function guestBlock(b) {
    const out={};
    for(const k of guestBlockFields)if(b[k]!==undefined)out[k]=clone(b[k]);
    if(Array.isArray(out.runs))out.runs=out.runs.map(run=>{
        const clean={text:String(run.text||"")};
        if(run.marks&&typeof run.marks==="object"){
            const marks={};
            for(const k of guestMarkFields)if(run.marks[k]!==undefined)marks[k]=clone(run.marks[k]);
            if(Object.keys(marks).length)clean.marks=marks;
        }
        return clean;
    });
    out.text=text(b);
    if(b.type==="heading")out.level=headingLevel(b);
    if(b.type==="checklist")out.checked=!!b.checked;
    return out;
}
function guestDocument(d) {
    return {format:d.format,version:d.version,meta:{shared:true},blocks:d.blocks.map(guestBlock)};
}
function guestSnapshot(r) { return {title:title(r),document:guestDocument(doc(r))}; }
function validateGuestDocument(d) {
    requireValid(d);
    if(d.version!==2||!same(d,guestDocument(d)))throw new BadRequestError("Invalid shared editor document");
    for(const b of d.blocks) {
        if(typeof b.text!=="string" || (b.runs!==undefined&&!Array.isArray(b.runs)) ||
           (b.type==="heading"&&[1,2,3].indexOf(b.level)<0) ||
           (b.type==="checklist"&&typeof b.checked!=="boolean"))throw new BadRequestError("Invalid shared block");
        if(b.runs&&b.runs.length&&b.runs.map(r=>r.text).join("")!==b.text)throw new BadRequestError("Text and marks differ");
        for(const r of b.runs||[]) {
            if(typeof r.text!=="string" || (r.marks && Object.keys(r.marks).some(k=>
                ["bold","italic","underline","strike","inlineCode"].indexOf(k)>=0 ? typeof r.marks[k]!=="boolean" :
                typeof r.marks[k]!=="string" || r.marks[k].length>2048)))throw new BadRequestError("Invalid text marks");
        }
    }
}
function readDocument(e) {const n=publicNote(e,e.app);noCache(e);return e.json(200,guestSnapshot(n.r));}
function writeDocument(e) {
    const op=e.requestInfo().body||{};
    let response;
    e.app.runInTransaction(tx=>{
        const n=publicNote(e,tx);
        if(!/^[a-f0-9]{64}$/.test(op.editKey||"")||!$security.equal(op.editKey,n.reg.edit_key))throw new ForbiddenError("Read-only link");
        if(op.action==="access"){response=guestSnapshot(n.r);return;}
        if(op.action!=="save" || typeof op.title!=="string" || op.title.length>2000 ||
            typeof op.beforeTitle!=="string" || op.beforeTitle.length>2000)throw new BadRequestError("Invalid shared editor action");
        validateGuestDocument(op.before);validateGuestDocument(op.document);
        const current=doc(n.r), currentTitle=title(n.r);
        if(op.title!==op.beforeTitle&&currentTitle!==op.beforeTitle&&currentTitle!==op.title)throw new ApiError(409,"Concurrent note title edit");
        const nextTitle=op.title===op.beforeTitle?currentTitle:op.title.replace(/\u2060/g,"");
        // Preserve the owner's existing document metadata and all untouched
        // raw block fields. Merge by stable id using the owner merge rules.
        const projected=guestDocument(current);
        const mergedView=same(op.document,projected)?projected:merge(op.before,op.document,projected,[]);
        const rawById=Object.create(null),viewById=Object.create(null);
        for(const b of current.blocks)rawById[b.id]=b;
        for(const b of projected.blocks)viewById[b.id]=b;
        const merged=Object.assign({},current,{blocks:mergedView.blocks.map(b=>{
            const raw=rawById[b.id];
            if(!raw)return b;
            if(same(viewById[b.id],b))return raw;
            const keep=clone(raw);
            for(const k of guestBlockFields)delete keep[k];
            return Object.assign(keep,b);
        }),meta:Object.assign({},current.meta,{shared:true})});
        requireValid(merged);
        if(nextTitle!==currentTitle||!same(merged,current)){
            n.r.set("title",nextTitle||"\u2060");project(n.r,merged);
            n.r.set("__lifeosSharedGuestWrite",true);tx.save(n.r);
        }
        response=guestSnapshot(n.r);
    });
    noCache(e);return e.json(200,response);
}
function project(r,d) {
    r.set("notes_delta",d);
    r.set("notes_plain",[title(r)].concat(d.blocks.map(b=>text(b).trim())).filter(Boolean).join("\n"));
    r.set("checklist",d.blocks.filter(b=>b.type==="checklist").map(b=>({text:text(b),done:!!b.checked})));
}
// Structure changes use the exact ordered ID snapshot from the shared note.
// The transaction only moves existing block objects or creates typed blocks;
// untouched text, inline marks and checkbox states remain intact.
const blockId = v => typeof v==="string" && v.length>0 && v.length<=160;
const newId = v => typeof v==="string" && /^[a-zA-Z0-9_-]{16,80}$/.test(v);
const headingLevel = b => [1,2,3].indexOf(b.level)>=0 ? b.level : 2;
function makeBlock(id,type,value,level,checked) {
    if (!newId(id) || plainTypes.indexOf(type)<0 ||
        typeof value!=="string" || value.length>10000 ||
        (type==="heading" && ([1,2,3].indexOf(level)<0 || !value.trim())) ||
        (type!=="heading" && level!==undefined) ||
        (type==="checklist" && (!value.trim() || typeof checked!=="boolean")) ||
        (type!=="checklist" && checked!==undefined)) throw new BadRequestError("Invalid shared block");
    const b={id,type,text:value};
    if(value)b.runs=[{text:value}];
    if(type==="heading")b.level=level;
    if(type==="checklist")b.checked=checked;
    return b;
}
function structure(d,op) {
    const before=op.beforeOrder;
    if(!Array.isArray(before) || before.length>300 || !before.every(blockId) ||
        new Set(before).size!==before.length)throw new BadRequestError("Invalid block order");
    const current=d.blocks.map(b=>b.id), existing=Object.create(null), created=Object.create(null);
    for(const b of d.blocks)existing[b.id]=b;
    let desired=before.slice(), checklistIds=[];
    const create=b=>{
        if(before.indexOf(b.id)>=0 || created[b.id])throw new BadRequestError("Duplicate block id");
        created[b.id]=b;
    };
    const position=(order,anchor)=>{
        if(anchor===null)return order.length;
        const i=order.indexOf(anchor);
        if(i<0)throw new BadRequestError("Invalid insertion anchor");
        return i;
    };
    if(op.action==="insert") {
        const b=makeBlock(op.id,op.type,op.text,op.level,op.checked);create(b);
        desired.splice(position(desired,op.beforeId),0,b.id);
    } else if(op.action==="move") {
        if(before.indexOf(op.id)<0 || op.id===op.beforeId)throw new BadRequestError("Invalid moved block");
        desired=desired.filter(id=>id!==op.id);
        desired.splice(position(desired,op.beforeId),0,op.id);
    } else if(op.action==="group") {
        if(!Array.isArray(op.groups) || !op.groups.length || op.groups.length>40)throw new BadRequestError("Invalid groups");
        const assigned=Object.create(null), at=Object.create(null);
        for(const g of op.groups) {
            if(!g || !Array.isArray(g.itemIds) || !g.itemIds.length || g.itemIds.length>300 ||
                !g.itemIds.every(id=>blockId(id)&&before.indexOf(id)>=0&&!assigned[id]) ||
                new Set(g.itemIds).size!==g.itemIds.length)throw new BadRequestError("Group must contain distinct checklist ids");
            const heading=makeBlock(g.id,"heading",g.text,2);create(heading);
            const first=g.itemIds.reduce((a,b)=>before.indexOf(a)<before.indexOf(b)?a:b);
            for(const id of g.itemIds){assigned[id]=true;checklistIds.push(id);}
            // Keep each group's internal checklist order as originally stored.
            at[first]=[heading.id].concat(before.filter(id=>g.itemIds.indexOf(id)>=0));
        }
        desired=[];
        for(const id of before) {
            if(at[id])desired=desired.concat(at[id]);
            if(!assigned[id])desired.push(id);
        }
    } else throw new BadRequestError("Invalid shared structure operation");
    if(desired.length>300)throw new BadRequestError("Too many shared blocks");
    if(!checklistIds.every(id=>existing[id] && existing[id].type==="checklist"))throw new ApiError(409,"Checklist changed");
    // A replay of the exact requested structure is successful without another
    // write. A subsequent move, deletion, or change to the inserted heading
    // returns a conflict rather than silently resetting the new state.
    if(same(current,desired)) {
        for(const id of Object.keys(created)) {
            const b=existing[id], c=created[id];
            if(!b || b.type!==c.type || text(b)!==text(c) ||
                (c.type==="heading" && headingLevel(b)!==c.level))throw new ApiError(409,"Inserted block changed");
        }
        return false;
    }
    if(!same(current,before))throw new ApiError(409,"Block order changed");
    d.blocks=desired.map(id=>created[id]||existing[id]);
    return true;
}
// Guest operations are narrow and compare the touched field, not the entire
// note. Independent edits commute and a stale same-item edit is never hidden.
function mutate(d,op) {
    const b=d.blocks.find(b=>b.id===op.id);
    if (op.action==="add") {
        if (b) { if (b.type==="checklist" && text(b)===op.text) return; throw new ApiError(409,"Item changed"); }
        if (!/^[a-zA-Z0-9_-]{16,80}$/.test(op.id||"") || typeof op.text!=="string" || !op.text.trim() || op.text.length>10000) throw new BadRequestError();
        d.blocks.push({id:op.id,type:"checklist",text:op.text,runs:[{text:op.text}],checked:false}); return;
    }
    if (!b) throw new ApiError(409,"Item changed");
    if (op.action==="check" && b.type==="checklist" && typeof op.checked==="boolean" && typeof op.before==="boolean") {
        if (!!b.checked!==op.before && !!b.checked!==op.checked) throw new ApiError(409,"Item changed");
        b.checked=op.checked; return;
    }
    if (op.action==="text" && typeof op.text==="string" && op.text.length<=10000 && typeof op.before==="string") {
        if (text(b)!==op.before && text(b)!==op.text) throw new ApiError(409,"Item changed");
        if(text(b)!==op.text){b.text=op.text; b.runs=op.text?[{text:op.text}]:[];} return;
    }
    if (op.action==="delete") {
        if (text(b)!==op.before || !!b.checked!==op.beforeChecked) throw new ApiError(409,"Item changed");
        d.blocks=d.blocks.filter(x=>x.id!==op.id); return;
    }
    throw new BadRequestError("Invalid shared note operation");
}
function write(e) {
    const op=e.requestInfo().body||{};
    let response;
    e.app.runInTransaction(tx=>{
        const n=publicNote(e,tx);
        if (!/^[a-f0-9]{64}$/.test(op.editKey||"") || !$security.equal(op.editKey,n.reg.edit_key)) throw new ForbiddenError("Read-only link");
        const d=doc(n.r);
        if (["insert","move","group"].indexOf(op.action)>=0) {
            if(!structure(d,op)){response=projection(n.r);return;}
        } else mutate(d,op);
        requireValid(d);
        project(n.r,d);
        n.r.set("__lifeosSharedGuestWrite",true);
        tx.save(n.r);
        response=projection(n.r);
    });
    noCache(e); return e.json(200,response);
}
// Merge the owner's explicit edits against their known base. Guest changes to
// untouched blocks survive; concurrent edits to the same block fail closed.
function merge(base, next, current, alternatives) {
    const byId=d=>{const m=Object.create(null);for(const b of d.blocks)m[b.id]=b;return m;};
    const bm=byId(base), nm=byId(next), cm=byId(current), out=[];
    const prior=(alternatives||[]).map(byId);
    const ids=d=>d.blocks.map(b=>b.id);
    const orderChanged=!same(ids(base).filter(x=>nm[x]),ids(next).filter(x=>bm[x]));
    const curReordered=!same(ids(base).filter(x=>cm[x]),ids(current).filter(x=>bm[x]));
    const guestAdded=ids(current).some(id=>!bm[id]);
    if (orderChanged && (curReordered || guestAdded)) throw new ApiError(409,"Concurrent note reorder");
    let order;
    if(orderChanged)order=ids(next).concat(ids(current).filter(x=>!nm[x]));
    else {
        // Preserve the guest's grouped order when the owner edits a field or
        // inserts unrelated blocks from an older local snapshot. Anchor new
        // owner blocks before their next surviving block, or at the end.
        order=ids(current);
        const nextIds=ids(next);
        for(let i=0;i<nextIds.length;i++){
            const id=nextIds[i];
            if(order.indexOf(id)>=0)continue;
            const anchor=nextIds.slice(i+1).find(x=>order.indexOf(x)>=0);
            order.splice(anchor===undefined?order.length:order.indexOf(anchor),0,id);
        }
    }
    for (const id of order) {
        let b=bm[id];const n=nm[id],c=cm[id];
        // An earlier coalesced revision may already have reached the server.
        // Match that exact block without treating unrelated guest changes as
        // acknowledgement of a whole document.
        for(const candidate of prior)if(same(candidate[id],c))b=candidate[id];
        if (same(b,n)) { if(c)out.push(c); continue; }
        if (same(b,c) || same(n,c)) { if(n)out.push(n); continue; }
        if (b && c && n) {
            // Different fields of one checklist item (text and check) commute.
            const merged=clone(c);
            const fields=new Set(Object.keys(b).concat(Object.keys(n),Object.keys(c)));
            for(const k of fields) {
                let before=b[k];
                for(const candidate of prior) {
                    const value=candidate[id];
                    if(value && same(value[k],c[k]))before=value[k];
                }
                if(same(before,n[k]))continue;
                if(!same(before,c[k])&&!same(n[k],c[k]))throw new ApiError(409,"Concurrent note edit");
                if(n[k]===undefined)delete merged[k];else merged[k]=n[k];
            }
            out.push(merged); continue;
        }
        throw new ApiError(409,"Concurrent note edit");
    }
    return Object.assign({},current,{blocks:out,meta:Object.assign({},current.meta,next.meta,{shared:true})});
}
function ownerUpdate(e) {
    if (e.record.getRaw("__lifeosSharedGuestWrite")) {e.next();return;}
    const r=e.record,incoming=doc(r);
    const envelope=incoming && incoming[baseKey];
    if (envelope) {delete incoming[baseKey]; r.set("notes_delta",incoming);}
    // Keep every unshared edit on its current, unchanged path.
    const reg=getRegistry(e.app,"note_id",r.id);
    if (!reg) {e.next();return;}
    const app=e.app;
    try {
        app.runInTransaction(tx=>{
            e.app=tx;
            const latest=tx.findRecordById("plans",r.id), current=doc(latest);
            const original=r.original();
            const contentChanged=!same(incoming,doc(original))||title(r)!==title(original);
            if(!contentChanged){ // A category/date/pin-independent patch must not revert a newer guest edit.
                r.set("title",latest.getString("title")); project(r,current); e.next();return;
            }
            requireValid(current);
            if(!envelope || !valid(envelope.document)) throw new ApiError(409,"Reload shared note before editing");
            if(!reg.active && same(envelope.document,current) && title(latest)===envelope.title) {
                // A fresh owner edit after revocation restores unrestricted
                // private note editing, including rich attachments.
                incoming.meta=Object.assign({},incoming.meta);delete incoming.meta.shared;
                r.set("notes_delta",incoming);
                tx.db().newQuery("DELETE FROM lifeos_shared_notes WHERE note_id={:id}").bind({id:r.id}).execute();
                e.next();return;
            }
            requireValid(incoming);
            const alternatives=Array.isArray(envelope.alternatives)?envelope.alternatives.slice(-8).filter(a=>a&&valid(a.document)):[];
            let titleBase=envelope.title;
            for(const a of alternatives)if(a.title===title(latest))titleBase=a.title;
            if(title(r)!==titleBase && title(latest)!==titleBase && title(r)!==title(latest)) throw new ApiError(409,"Concurrent note title edit");
            if(title(r)===titleBase)r.set("title",latest.getString("title"));
            const merged=merge(envelope.document,incoming,current,alternatives.map(a=>a.document));requireValid(merged);project(r,merged);e.next();
        });
    } finally {e.app=app;}
}
function page(e) {
    const n=publicNote(e,e.app), data=projection(n.r);
    noCache(e);
    e.response.header().set("Content-Security-Policy","default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self' https://nkuchenov-hash.github.io; base-uri 'none'; frame-ancestors 'none'; form-action 'none'");
    return e.html(200,require(__hooks+"/shared_notes_page.js").render(data,e.request.pathValue("key")));
}
module.exports={status,manage,read,write,readDocument,writeDocument,page,ownerUpdate,merge,mutate,valid,projection};
