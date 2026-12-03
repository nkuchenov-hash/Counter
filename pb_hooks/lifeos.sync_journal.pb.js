/// <reference path="../pb_data/types.d.ts" />
// Authenticated metadata-only replay. Owner comes exclusively from profiles.
routerAdd("GET", "/api/lifeos/sync/delta", (e) => {
  const owner = String(e.auth.id);
  const query = e.requestInfo().query || {};
  const raw = query.after == null ? "" : String(query.after);
  if (raw !== "" && (!/^\d{1,15}$/.test(raw) || !Number.isSafeInteger(Number(raw)))) {
    return e.json(400, {error:"invalid_cursor"});
  }
  const after = raw === "" ? null : Number(raw);
  const epoch = String(query.epoch || "");
  try {
    const head = new DynamicModel({epoch:"", head:0, floor:0, triggers:0});
    e.app.db().newQuery("SELECT epoch, COALESCE((SELECT revision FROM lifeos_sync_clock WHERE owner={:owner}),0) AS head, COALESCE((SELECT MIN(revision) FROM lifeos_sync_events WHERE owner={:owner}),0) AS floor, (SELECT COUNT(*) FROM sqlite_master WHERE type='trigger' AND name GLOB 'lifeos_sync_*') AS triggers FROM lifeos_sync_meta WHERE id=1").bind({owner}).one(head);
    if (head.triggers !== 20) return e.json(503,{error:"journal_schema_unavailable"});
    e.response.header().set("Cache-Control", "no-store");
    if (after === null || epoch !== head.epoch || after > head.head ||
        (head.head > after && (head.floor === 0 || after < head.floor-1))) {
      return e.json(200,{epoch:head.epoch, head:head.head, reset:true, events:[]});
    }
    const rows = arrayOf(new DynamicModel({revision:0, latest:0, domain:"", recordId:"", action:""}));
    e.app.db().newQuery("SELECT j.revision, (SELECT MAX(n.revision) FROM lifeos_sync_events n WHERE n.owner=j.owner AND n.domain=j.domain AND n.record_id=j.record_id AND n.revision<={:head}) AS latest, j.domain, j.record_id AS recordId, j.action FROM lifeos_sync_events j WHERE j.owner={:owner} AND j.revision>{:after} AND j.revision<={:head} ORDER BY j.revision ASC LIMIT 128").bind({owner,after,head:head.head}).all(rows);
    if ((rows.length === 0 && after < head.head) ||
        (rows.length > 0 && rows[0].revision !== after+1)) {
      return e.json(200,{epoch:head.epoch,head:head.head,reset:true,events:[]});
    }
    return e.json(200,{epoch:head.epoch,head:head.head,reset:false,events:rows});
  } catch (error) {
    console.log("lifeos_sync_journal_unavailable");
    return e.json(503,{error:"journal_unavailable"});
  }
}, $apis.requireAuth("profiles"), $apis.skipSuccessActivityLog());
