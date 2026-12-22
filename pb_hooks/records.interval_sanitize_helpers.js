/// <reference path="../pb_data/types.d.ts" />
const temporal = ["user_id","parent_id","record_id","start_time","end_time","status"];
const allowed = ["user_id","parent_id","record_id","start_time","end_time","status","title","category_id","category_link","type","checklist","tags","source_plan_id"];
const field = (r,k) => r.getString(k);
function conflict(reason) { throw new ApiError(409, reason); }
function forbidden() { throw new ForbiddenError("Not permitted for this account"); }
function validateStartEndOrder(r) {
    const begin = field(r,"start_time"), end = field(r,"end_time");
    if (begin && end && end < begin) throw new BadRequestError("end_time must be >= start_time");
}
function primary(r) { return !field(r,"parent_id") && !!field(r,"start_time") && !!field(r,"user_id"); }
function neighbor(tx, r, previous) {
    const cmp = previous ? "<" : ">", dir = previous ? " DESC" : " ASC";
    const row = new DynamicModel({id:""});
    // Tuple bounds seek directly within one owner's primary records, even for
    // old offline submissions. No count, list of history, or repair pass.
    tx.db().newQuery("SELECT COALESCE((SELECT id FROM records WHERE user_id={:u} AND parent_id='' AND (start_time,record_id,id) "+cmp+
        " ({:t},{:k},{:id}) AND start_time<>'' ORDER BY start_time"+dir+",record_id"+dir+",id"+dir+" LIMIT 1),'') AS id")
        .bind({u:field(r,"user_id"),t:field(r,"start_time"),k:field(r,"record_id"),id:r.id}).one(row);
    return row.id ? tx.findRecordById("records", row.id) : null;
}
function identity(tx, owner, key) {
    if (!key) return [];
    return tx.findRecordsByFilter("records", "user_id = {:u} && record_id = {:k}", "", 2, 0, {u:owner,k:key});
}
function remember(tx,r) {
    tx.db().newQuery("INSERT OR REPLACE INTO lifeos_handoff_auto_ends(id,user_id,start_time,end_time) VALUES({:id},{:u},{:s},{:e})")
        .bind({id:r.id,u:field(r,"user_id"),s:field(r,"start_time"),e:field(r,"end_time")}).execute();
}
function stop(r,time) { r.set("end_time",time);r.set("status","stopped"); }
function atomic(e, apply) {
    const app = e.app;
    try { app.runInTransaction(tx => { e.app=tx; apply(tx); }); }
    finally { e.app=app; }
}
function create(e) {
    const r=e.record;
    validateStartEndOrder(r);
    // All owned UUID captures share one identity check within the write
    // transaction. Plain completed/child POSTs cannot race past the client's
    // read-before-retry and insert two copies. No legacy rows are repaired.
    const owner=field(r,"user_id"), key=field(r,"record_id");
    const running=primary(r) && field(r,"status")==="running" && !field(r,"end_time");
    const access=r.getRaw("__lifeosGateInfo");
    if (!running && (!owner || !key) && !access) {e.next();return;}
    atomic(e,tx => {
        if (access && access.auth && !access.auth.isSuperuser()) {
            checkRecordRelations(tx,r,access,owner);
            if (field(r,"category_id") && field(r,"category_link") && field(r,"category_id")!==field(r,"category_link")) throw new BadRequestError("Different category links");
        }
        if (owner && key && identity(tx,owner,key).length) conflict("Existing activity identity");
        // Children, provider imports, and manually created completed intervals
        // do not synthesize automatic starts or change other boundaries.
        if (!running) {e.next();return;}
        const earlier=neighbor(tx,r,true), later=neighbor(tx,r,false), at=field(r,"start_time");
        if (earlier) {
            const end=field(earlier,"end_time");
            if (!end && field(earlier,"status")!=="running") conflict("Previous activity has no confirmed end");
            // The new activity owns its captured start, even if a previous
            // manual end would overlap. Touch only this indexed predecessor;
            // this is not a manual edit or a timeline repair pass.
            if (!end || end>at) {
                const access=r.getRaw("__lifeosGateInfo");
                if (access && !(access.auth && access.auth.isSuperuser())) {
                    // Evaluate the PATCH the service is about to perform,
                    // under the creating client's actual collection rules.
                    const oldBody=access.body, oldMethod=access.method;
                    try {
                        access.method="PATCH"; access.body={end_time:at,status:"stopped"};
                        checkAccess(tx,earlier,access,earlier.collection().updateRule);
                    } finally { access.body=oldBody; access.method=oldMethod; }
                }
                stop(earlier,at);
                tx.save(earlier);
                remember(tx,earlier);
            }
        }
        if (later) stop(r,field(later,"start_time"));
        e.next();
        if (later) remember(tx,r);
    });
}
function update(e) {
    const r=e.record;
    atomic(e,tx => {
        const input=r.original(), fresh=tx.findRecordById("records",r.id);
        const changed=temporal.filter(k=>field(r,k)!==field(input,k));
        // PocketBase writes a full model. Do not revive an auto-stopped row
        // when a stale metadata-only request loaded a previous copy.
        if (changed.length && temporal.some(k=>field(input,k)!==field(fresh,k))) conflict("Activity changed before this edit");
        for (const k of temporal) if (!changed.includes(k)) r.set(k,field(fresh,k));
        const access=r.getRaw("__lifeosGateInfo");
        if (access && access.auth && !access.auth.isSuperuser()) {
            // Native PATCH loads a full model before acquiring this write
            // transaction. Preserve newer fields that were not in its body.
            if (field(fresh,"user_id")!==access.auth.id) forbidden();
            if (changed.includes("record_id")) {
                if (field(fresh,"record_id")) conflict("Activity identity cannot change");
                if (identity(tx,field(r,"user_id"),field(r,"record_id")).length) conflict("Existing activity identity");
            }
            const body=access.body || {};
            const submitted=k=>[k,k+"+",k+"-","+"+k,"-"+k].some(name=>Object.prototype.hasOwnProperty.call(body,name));
            for (const k of ["title","type","category_id","category_link","source_plan_id","tags","tags_link","note","notes_delta","checklist","sleep_source","sleep_external_id","external_source","external_id","external_kind","external_updated_at"]) {
                if (!submitted(k) && r.collection().fields.getByName(k)) r.set(k,fresh.getRaw(k));
            }
            checkRecordRelations(tx,r,access,field(r,"user_id"),fresh);
            if (submitted("category_id") && submitted("category_link") && field(r,"category_id")!==field(r,"category_link")) throw new BadRequestError("Different category links");
        }
        validateStartEndOrder(r);
        const end=field(r,"end_time"), old=field(fresh,"end_time");
        if (r.getBool("__lifeosExplicitTimeEdit") && primary(r) && old && (!end || end>old) && !changed.includes("start_time")) {
            const next=neighbor(tx,r,false);
            if (next && (!end || end>field(next,"start_time"))) conflict("Stop would overlap the following activity");
        }
        e.next();
        if (r.getBool("__lifeosExplicitTimeEdit")) {
            tx.db().newQuery("DELETE FROM lifeos_handoff_auto_ends WHERE id={:id}").bind({id:r.id}).execute();
        }
    });
}
function checkAccess(tx, row, info, rule) {
    if (!tx.canAccessRecord(row, info, rule)) forbidden();
}
function checkRelated(tx, info, owner, name, id) {
    if (!id) return;
    if (typeof id!=="string") forbidden();
    const matches=tx.findRecordsByFilter(name,"id={:id} && user_id={:u}","",1,0,{id:id,u:owner});
    if (matches.length!==1) forbidden();
    checkAccess(tx,matches[0],info,matches[0].collection().viewRule);
}
// Native collection rules remain in force. A relation ID must not permit
// a REST caller to associate its owned record with another account's data.
function checkRecordRelations(tx,r,info,owner,original) {
    if (owner!==info.auth.id) forbidden();
    const checked={};
    for (const [k,name] of [["category_id","categories"],["category_link","categories"],
                           ["source_plan_id","plans"],["parent_id","records"]]) {
        const value=field(r,k), key=name+":"+value;
        if (value && !checked[key] && (!original || value!==field(original,k))) {
            checkRelated(tx,info,owner,name,value);checked[key]=true;
        }
    }
}
function start(e) {
    const info=e.requestInfo(), owner=info.auth.id, data=info.body || {}, body=data.record;
    if (!body || typeof body!=="object" || Array.isArray(body) ||
        Object.keys(data).some(k=>k!=="record" && k!=="predecessorId") ||
        Object.keys(body).some(k=>!allowed.includes(k))) throw new BadRequestError("Invalid activity payload");
    if (body.user_id!==owner) forbidden();
    if (body.parent_id || body.end_time || body.status!=="running" ||
        typeof body.record_id!=="string" || !body.record_id.trim() ||
        typeof body.start_time!=="string" || !body.start_time.trim()) throw new BadRequestError("Expected a primary activity start");
    if (body.category_id && body.category_link && body.category_id!==body.category_link) throw new BadRequestError("Different category links");
    let reply=null;
    e.app.runInTransaction(tx=>{
        const col=tx.findCollectionByNameOrId("records"), subject=new Record(col);
        // Only whitelisted client data enters the model. The hint is never
        // dereferenced: timeline position and all returned rows are owner-scoped.
        for (const k of Object.keys(body)) subject.set(k,body[k]);
        const at=field(subject,"start_time");
        if (!at) throw new BadRequestError("Invalid start time");
        const matches=identity(tx,owner,body.record_id);
        if (matches.length>1) conflict("Ambiguous activity identity");
        const replay=matches.length===1;
        let created;
        if (replay) {
            created=matches[0];
            // The owned, unique business identity proves this start was already
            // committed. A subsequent edit can legitimately move its start
            // while an older captured start remains in another device's journal.
            // Acknowledge the canonical row without relocating it or its neighbors.
            if (!primary(created)) conflict("Activity identity was manually changed");
        } else {
            info.body=body;
            subject.set("__lifeosGateInfo", info);
            tx.save(subject);
            created=subject;
            // Evaluate this collection's native create rule on the new record.
            // Failure rolls back both rows and the provenance journal.
            checkAccess(tx,created,info,col.createRule);
        }
        checkAccess(tx,created,info,col.viewRule);
        const earlier=neighbor(tx,created,true), following=neighbor(tx,created,false), updates=[];
        if (earlier && field(earlier,"end_time")===field(created,"start_time")) {
            checkAccess(tx,earlier,info,col.viewRule);
            updates.push(earlier.publicExport());
        }
        if (following) {
            checkAccess(tx,following,info,col.viewRule);
            updates.push(following.publicExport());
        }
        reply={record:created.publicExport(),updatedRecords:updates,replayed:replay};
    });
    return e.json(200,reply);
}
// A timer stop is not a manual interval edit. The historical, durable
// captured end may arrive after another device has already closed the row.
function stopOwned(e) {
    const info=e.requestInfo(), owner=info.auth.id, data=info.body || {};
    if (Object.keys(data).some(k=>!["recordId","businessId","endTime"].includes(k)) ||
        typeof data.recordId!=="string" || !data.recordId.trim() ||
        typeof data.businessId!=="string" || !data.businessId.trim() ||
        typeof data.endTime!=="string" || !data.endTime.trim()) throw new BadRequestError("Invalid stop payload");
    let reply=null;
    e.app.runInTransaction(tx=>{
        const col=tx.findCollectionByNameOrId("records");
        const matches=tx.findRecordsByFilter("records","id={:id} && user_id={:u}","",1,0,{id:data.recordId,u:owner});
        if (matches.length!==1) throw new NotFoundError("Activity not found");
        const row=matches[0];
        if (data.businessId!==field(row,"record_id") && data.businessId!==row.id) conflict("Activity identity changed");
        // Preserve the native owner-scoped view/update rule, even for an
        // idempotent no-op. No unrestricted server-side writes.
        checkAccess(tx,row,info,col.viewRule);
        const probe=new Record(col);
        probe.set("end_time",data.endTime);
        const end=field(probe,"end_time"), begin=field(row,"start_time"), prior=field(row,"end_time");
        if (!end || !begin) throw new BadRequestError("Invalid activity boundary");
        info.method="PATCH";
        info.body={user_id:owner,record_id:field(row,"record_id"),status:"stopped",end_time:end};
        checkAccess(tx,row,info,col.updateRule);

        let write=field(row,"status")==="running" && !prior;
        if (prior && end<prior) {
            const provenance=new DynamicModel({id:""});
            tx.db().newQuery("SELECT COALESCE((SELECT id FROM lifeos_handoff_auto_ends WHERE id={:id} AND user_id={:u} AND start_time={:s} AND end_time={:end}),'') AS id")
                .bind({id:row.id,u:owner,s:begin,end:prior}).one(provenance);
            // An earlier captured stop may shorten an automatic handoff, but
            // never overwrite a later manual edit or a prior explicit stop.
            write=!!provenance.id;
        }
        if (!prior && !write) conflict("Activity has no confirmed end");
        if (write) {
            if (end<begin) throw new BadRequestError("end_time must be >= start_time");
            if (primary(row)) {
                const following=neighbor(tx,row,false);
                if (following && end>field(following,"start_time")) conflict("Stop would overlap the following activity");
            }
            stop(row,end);
            row.set("__lifeosExplicitTimeEdit",true);
            tx.save(row);
        }
        checkAccess(tx,row,info,col.viewRule);
        reply={record:row.publicExport(),replayed:!write};
    });
    return e.json(200,reply);
}
module.exports={validateStartEndOrder,create,update,start,stopOwned};
