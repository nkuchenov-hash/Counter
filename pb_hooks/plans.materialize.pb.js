// Atomic recurring occurrence creation. This route owns both the new child
// and the parent exception so neither can commit in isolation.
routerAdd("POST", "/api/plans/materialize", function(e) {
  const info = e.requestInfo();
  if (!info.auth || !info.auth.id) return e.json(401, {error:"sign_in_required"});
  const owner = String(info.auth.id);
  const body = info.body || {};
  const systemId = /^[a-zA-Z0-9]{15}$/;
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[45][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
  function validDay(day) {
    if (typeof day !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(day)) return false;
    const time = Date.parse(day + "T00:00:00Z");
    return Number.isFinite(time) && new Date(time).toISOString().slice(0,10) === day;
  }
  const fields = ["title", "category_id", "is_done", "checklist", "order",
    "start_time", "end_time", "notes_plain", "notes_delta", "initial_date_key",
    "is_postponed", "reminder_offset", "tags_link"];
  const allowed = new Set(["plan_id", "user_id", "parent_plan_id",
    "recurrence_instance_date_key", ...fields]);
  if (typeof body !== "object" || Array.isArray(body) ||
      Object.keys(body).some(k => !allowed.has(k)) || body.user_id !== owner ||
      !uuid.test(body.plan_id || "") || !systemId.test(body.parent_plan_id || "") ||
      !systemId.test(body.category_id || "") || !validDay(body.recurrence_instance_date_key) ||
      !validDay(body.initial_date_key) ||
      typeof body.title !== "string" || !body.title.trim() ||
      typeof body.is_done !== "boolean" || typeof body.is_postponed !== "boolean" ||
      !Number.isInteger(body.order) ||
      (body.tags_link != null && (!Array.isArray(body.tags_link) ||
        body.tags_link.some(id => typeof id !== "string" || !systemId.test(id))))) {
    return e.json(400, {error:"invalid_materialization"});
  }
  function timeValue(value) {
    if (value == null || value === "") return null;
    if (typeof value !== "string" || value.length > 45) return NaN;
    return Date.parse(value.replace(" ", "T"));
  }
  const start = timeValue(body.start_time), end = timeValue(body.end_time);
  if ((start !== null && !Number.isFinite(start)) ||
      (end !== null && (!Number.isFinite(end) || start === null || end < start))) {
    return e.json(400, {error:"invalid_occurrence_interval"});
  }
  const day = body.recurrence_instance_date_key;
  const parentId = body.parent_plan_id;
  let reply;
  try {
    e.app.runInTransaction(function(tx) {
      const parent = tx.findRecordById("plans", parentId);
      if (parent.getString("user_id") !== owner || !parent.getString("rrule").trim() ||
          parent.getBool("external_read_only")) throw new Error("invalid_series");
      let exceptions;
      const raw = parent.getString("exception_dates");
      try { exceptions = raw ? JSON.parse(raw) : []; }
      catch (_) { throw new Error("invalid_exceptions"); }
      if (exceptions === null) exceptions = [];
      if (!Array.isArray(exceptions)) throw new Error("invalid_exceptions");
      const byOccurrence = tx.findRecordsByFilter("plans",
        "user_id = {:owner} && parent_plan_id = {:parent} && recurrence_instance_date_key = {:day}",
        "", 2, 0, {owner, parent:parentId, day});
      const byId = tx.findRecordsByFilter("plans",
        "user_id = {:owner} && plan_id = {:plan}", "", 2, 0,
        {owner, plan:body.plan_id});
      if (byOccurrence.length > 1 || byId.length > 1) throw new Error("ambiguous_occurrence");
      const suppressed = exceptions.some(x => typeof x === "string" && x.slice(0,10) === day);
      if (byOccurrence.length === 1 || byId.length === 1) {
        // A retry can only acknowledge the same stable identity, not overwrite
        // changes made since the original commit or silently adopt legacy rows.
        if (byOccurrence.length !== 1 || byId.length !== 1 ||
            byOccurrence[0].id !== byId[0].id || !suppressed) {
          throw new Error("occurrence_conflict");
        }
        reply = {record:byOccurrence[0].publicExport(), parent:parent.publicExport(), replayed:true};
        return;
      }
      // An existing exception without a child could be an intentional delete.
      // Never recreate it on a stale client.
      if (suppressed) throw new Error("occurrence_already_skipped");
      const category = tx.findRecordById("categories", body.category_id);
      if (category.getString("user_id") !== owner) throw new Error("foreign_category");
      for (const id of (body.tags_link || [])) {
        const tag = tx.findRecordById("tags", id);
        if (tag.getString("user_id") !== owner) throw new Error("foreign_tag");
      }
      const child = new Record(tx.findCollectionByNameOrId("plans"));
      child.set("plan_id", body.plan_id);
      child.set("user_id", owner);
      child.set("parent_plan_id", parentId);
      child.set("recurrence_instance_date_key", day);
      for (const key of fields) {
        if (Object.prototype.hasOwnProperty.call(body, key)) child.set(key, body[key]);
      }
      tx.save(child);
      // Preserve every stored exception, including any historical formats.
      parent.set("exception_dates", [...exceptions, day]);
      tx.save(parent);
      reply = {record:child.publicExport(), parent:parent.publicExport(), replayed:false};
    });
  } catch (error) {
    const reason = String(error.message || error);
    const permitted = new Set(["invalid_series", "invalid_exceptions", "ambiguous_occurrence",
      "occurrence_conflict", "occurrence_already_skipped", "foreign_category", "foreign_tag"]);
    return e.json(409, {error:permitted.has(reason) ? reason : "materialization_transaction_failed"});
  }
  return e.json(200, reply);
});

// Skip a virtual occurrence or cancel a pending stable-id materialization.
// The server serializes both routes. A lost create response followed by Delete
// cannot resurrect the occurrence, regardless of which request arrives first.
routerAdd("POST", "/api/plans/skip-occurrence", function(e) {
  const info=e.requestInfo();
  if (!info.auth || !info.auth.id) return e.json(401,{error:"sign_in_required"});
  const owner=String(info.auth.id), body=info.body || {};
  const day=body.recurrence_instance_date_key, parentId=body.parent_plan_id;
  const stamp=typeof day==="string" && /^\d{4}-\d{2}-\d{2}$/.test(day)
    ? Date.parse(day+"T00:00:00Z") : NaN;
  if (Object.keys(body).some(k=>!["user_id","parent_plan_id","recurrence_instance_date_key","plan_id","cancel_materialization"].includes(k)) ||
      body.user_id!==owner || typeof body.cancel_materialization!=="boolean" || !/^[a-zA-Z0-9]{15}$/.test(parentId || "") ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[45][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(body.plan_id || "") ||
      !Number.isFinite(stamp) || new Date(stamp).toISOString().slice(0,10)!==day) {
    return e.json(400,{error:"invalid_occurrence_skip"});
  }
  let reply;
  try {
    e.app.runInTransaction(function(tx) {
      const parent=tx.findRecordById("plans",parentId);
      if (parent.getString("user_id")!==owner || !parent.getString("rrule").trim() ||
          parent.getBool("external_read_only")) throw new Error("invalid_series");
      const raw=parent.getString("exception_dates");
      let exceptions;
      try { exceptions=raw?JSON.parse(raw):[]; } catch (_) { throw new Error("invalid_exceptions"); }
      if (exceptions === null) exceptions = [];
      if (!Array.isArray(exceptions)) throw new Error("invalid_exceptions");
      const instances=tx.findRecordsByFilter("plans",
        "user_id = {:owner} && parent_plan_id = {:parent} && recurrence_instance_date_key = {:day}",
        "",2,0,{owner,parent:parentId,day});
      if (instances.length>1 || (instances.length===1 &&
          (instances[0].getString("plan_id")!==body.plan_id || !body.cancel_materialization))) throw new Error("occurrence_conflict");
      if (instances.length===1) tx.delete(instances[0]);
      if (!exceptions.some(x=>typeof x==="string" && x.slice(0,10)===day)) {
        parent.set("exception_dates",[...exceptions,day]);
        tx.save(parent);
      }
      reply={parent:parent.publicExport(),plan_id:body.plan_id,recurrence_instance_date_key:day};
    });
  } catch(error) {
    const reason=String(error.message||error);
    const permitted=new Set(["invalid_series","invalid_exceptions","occurrence_conflict"]);
    return e.json(409,{error:permitted.has(reason)?reason:"occurrence_skip_transaction_failed"});
  }
  return e.json(200,reply);
});
