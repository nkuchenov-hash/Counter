/// <reference path="../pb_data/types.d.ts" />

// One transaction owns the exact-time creation and the complete affected
// flexible cascade. Never accept a partially applied set or replay moves.
routerAdd("POST", "/api/plans/insert-explicit", function(e) {
  const info = e.requestInfo();
  if (!info.auth || !info.auth.id) return e.json(401, {error:"sign_in_required"});
  const owner = String(info.auth.id);
  const input = info.body || {};
  const plan = input.plan;
  const moves = input.moves;
  const fixedTags = input.fixed_tag_ids;
  const fields = new Set([
    "plan_id", "user_id", "category_id", "title", "is_done", "checklist",
    "order", "start_time", "end_time", "parent_plan_id", "notes_plain",
    "notes_delta", "initial_date_key", "is_postponed", "rrule",
    "exception_dates", "reminder_offset", "recurrence_instance_date_key",
    "tags_link", "is_time_fixed"
  ]);
  const pbId = x => typeof x === "string" && /^[A-Za-z0-9]{15}$/.test(x);
  const ms = x => typeof x === "string"
    ? Date.parse(x.replace(" ", "T")) : NaN;
  const valid = (a,b) => Number.isFinite(a) && Number.isFinite(b) && a < b;
  const overlap = (a,b) => a.start < b.end && b.start < a.end;
  if (!plan || typeof plan !== "object" || Array.isArray(plan) ||
      Object.keys(plan).some(x => !fields.has(x)) ||
      plan.user_id !== owner || !pbId(plan.category_id) ||
      typeof plan.title !== "string" || !plan.title.trim() ||
      typeof plan.plan_id !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(plan.plan_id) ||
      plan.is_time_fixed !== true ||
      !Array.isArray(moves) || moves.length > 100 ||
      !Array.isArray(fixedTags) || fixedTags.length > 100 ||
      fixedTags.some(x => !pbId(x))) {
    return e.json(400, {error:"invalid_explicit_insertion"});
  }
  const anchor = {start:ms(plan.start_time), end:ms(plan.end_time)};
  if (!valid(anchor.start,anchor.end) || anchor.end-anchor.start > 86400000) {
    return e.json(400, {error:"invalid_interval"});
  }
  const proposed = new Map();
  for (const raw of moves) {
    if (!raw || !pbId(raw.id) || proposed.has(raw.id)) {
      return e.json(400, {error:"invalid_move"});
    }
    const before = {start:ms(raw.before_start),end:ms(raw.before_end)};
    const after = {start:ms(raw.start_time),end:ms(raw.end_time)};
    if (!valid(before.start,before.end) || !valid(after.start,after.end) ||
        after.start <= before.start ||
        after.end-after.start !== before.end-before.start) {
      return e.json(400, {error:"invalid_move"});
    }
    proposed.set(raw.id, {id:raw.id,before,after,raw});
  }
  try {
    let result;
    e.app.runInTransaction(function(tx) {
      const byId = tx.findRecordsByFilter("plans",
        "user_id = {:owner} && plan_id = {:pid}", "", 2, 0,
        {owner:owner,pid:plan.plan_id});
      if (byId.length > 1) throw new Error("duplicate_business_id");
      if (byId.length === 1) {
        const old = byId[0];
        if (old.getString("title") !== plan.title ||
            old.getString("category_id") !== plan.category_id ||
            !old.getBool("is_time_fixed") ||
            ms(old.getString("start_time")) !== anchor.start ||
            ms(old.getString("end_time")) !== anchor.end) {
          throw new Error("changed_replay");
        }
        // Existence of the anchor proves the original transaction committed.
        // Never replay the old shifts after subsequent user edits.
        result = {ok:true,id:old.id,replay:true,moved_ids:Array.from(proposed.keys())};
        return;
      }

      const category = tx.findRecordById("categories",plan.category_id);
      if (category.getString("user_id") !== owner || category.getBool("is_archived")) {
        throw new Error("category_not_owned");
      }
      if (plan.parent_plan_id) {
        if (!pbId(plan.parent_plan_id) ||
            tx.findRecordById("plans",plan.parent_plan_id).getString("user_id") !== owner) {
          throw new Error("parent_not_owned");
        }
      }
      const tagIds = plan.tags_link || [];
      if (!Array.isArray(tagIds) || tagIds.some(x => !pbId(x) ||
          tx.findRecordById("tags",x).getString("user_id") !== owner)) {
        throw new Error("tag_not_owned");
      }
      const fixedSet = new Set(fixedTags);
      const targets = [anchor];
      const patches = [];
      for (const item of proposed.values()) {
        const row = tx.findRecordById("plans",item.id);
        if (row.getString("user_id") !== owner) throw new Error("plan_not_owned");
        if (row.getBool("is_time_fixed") || row.getBool("is_done") ||
            row.getString("rrule") || row.getString("recurrence_instance_date_key") ||
            row.getStringSlice("tags_link").some(x => fixedSet.has(x))) {
          throw new Error("fixed_plan_conflict");
        }
        if (ms(row.getString("start_time")) !== item.before.start ||
            ms(row.getString("end_time")) !== item.before.end) {
          throw new Error("schedule_changed");
        }
        if (targets.some(t => overlap(t,item.after))) {
          throw new Error("proposed_overlap");
        }
        targets.push(item.after);
        patches.push({row,item});
      }
      const earliest = Math.min(...targets.map(t => t.start));
      const latest = Math.max(...targets.map(t => t.end));
      // Include rows with inferred duration and a possible prior-day start.
      const rows = tx.findRecordsByFilter("plans",
        'user_id = {:owner} && start_time != "" && start_time < {:latest} && (end_time > {:earliest} || (end_time = "" && start_time >= {:lookback}))',
        "",501,0,{owner:owner,latest:new Date(latest).toISOString(),
          earliest:new Date(earliest).toISOString(),
          lookback:new Date(earliest-86400000).toISOString()});
      if (rows.length >= 501) throw new Error("too_many_plans");
      for (const row of rows) {
        if (proposed.has(row.id)) continue;
        const start = ms(row.getString("start_time"));
        let end = ms(row.getString("end_time"));
        if (!Number.isFinite(end)) {
          let duration = 30;
          for (const id of row.getStringSlice("tags_link")) {
            const tag = tx.findRecordById("tags",id);
            const value = Number(tag.getFloat("default_plan_duration_minutes"));
            if (Number.isFinite(value) && value >= 1) {
              duration = Math.min(1440,Math.floor(value)); break;
            }
          }
          end = start+duration*60000;
        }
        if (!valid(start,end)) throw new Error("invalid_existing_interval");
        if (targets.some(t => overlap(t,{start,end}))) {
          throw new Error("schedule_changed");
        }
      }
      // Only after every validation succeeds may the owned rows be changed.
      for (const patch of patches) {
        patch.row.set("start_time",patch.item.raw.start_time);
        patch.row.set("end_time",patch.item.raw.end_time);
        tx.save(patch.row);
      }
      const created = new Record(tx.findCollectionByNameOrId("plans"));
      for (const key of Object.keys(plan)) {
        if (key !== "user_id") created.set(key,plan[key]);
      }
      created.set("user_id",owner);
      tx.save(created);
      result = {ok:true,id:created.id,replay:false,moved_ids:Array.from(proposed.keys())};
    });
    return e.json(200,result);
  } catch (err) {
    const reason = String(err && err.message || err);
    const safe = new Set(["duplicate_business_id","changed_replay","category_not_owned",
      "parent_not_owned","tag_not_owned","plan_not_owned","fixed_plan_conflict",
      "schedule_changed","proposed_overlap","too_many_plans","invalid_existing_interval"]);
    return e.json(409,{ok:false,error:safe.has(reason)?reason:"insertion_transaction_failed"});
  }
});
