/// <reference path="../pb_data/types.d.ts" />
// Authenticated installation binding. FCM receives a content-free wake hint,
// never a record, account identifier, auth token, or journal payload.
routerAdd("POST", "/api/lifeos/sync/push/register", (e) => {
  const b = e.requestInfo().body || {};
  const installation = String(b.installation || "");
  const token = String(b.token || "");
  if (!/^[a-f0-9-]{36}$/.test(installation) ||
      !/^[A-Za-z0-9_:.-]{20,4096}$/.test(token)) {
    return e.json(400, {error:"invalid_installation"});
  }
  try {
    e.app.db().newQuery("INSERT OR REPLACE INTO lifeos_sync_push_devices(installation,owner,token,last_seen) VALUES({:installation},{:owner},{:token},unixepoch())")
      .bind({installation,owner:String(e.auth.id),token}).execute();
    return e.json(200,{registered:true});
  } catch (_) {
    return e.json(503,{error:"push_registration_unavailable"});
  }
}, $apis.requireAuth("profiles"), $apis.skipSuccessActivityLog());

routerAdd("POST", "/api/lifeos/sync/push/unregister", (e) => {
  const installation = String((e.requestInfo().body || {}).installation || "");
  if (!/^[a-f0-9-]{36}$/.test(installation)) {
    return e.json(400,{error:"invalid_installation"});
  }
  try {
    e.app.db().newQuery("DELETE FROM lifeos_sync_push_devices WHERE installation={:installation} AND owner={:owner}")
      .bind({installation,owner:String(e.auth.id)}).execute();
    return e.json(200,{registered:false});
  } catch (_) {
    return e.json(503,{error:"push_registration_unavailable"});
  }
}, $apis.requireAuth("profiles"), $apis.skipSuccessActivityLog());
