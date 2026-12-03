/// <reference path="../pb_data/types.d.ts" />
// Authenticated installation binding. Each provider receives a content-free wake hint,
// never a record, account identifier, auth token, or journal payload.
routerAdd("POST", "/api/lifeos/sync/push/register", (e) => {
  const b = e.requestInfo().body || {};
  const installation = String(b.installation || "");
  const token = String(b.token || "");
  const provider = String(b.provider || "");
  if (!/^[a-f0-9-]{36}$/.test(installation) ||
      !["rustore","fcm"].includes(provider) ||
      !/^[A-Za-z0-9_:.=+\/-]{20,4096}$/.test(token)) {
    return e.json(400, {error:"invalid_installation"});
  }
  try {
    const owner = String(e.auth.id);
    // Rebinding one installation must revoke all old-account channels.
    e.app.runInTransaction((tx) => {
      tx.db().newQuery("DELETE FROM lifeos_sync_push_devices WHERE installation={:installation} AND owner!={:owner}").bind({installation,owner}).execute();
      tx.db().newQuery("INSERT OR REPLACE INTO lifeos_sync_push_devices(installation,provider,owner,token,last_seen) VALUES({:installation},{:provider},{:owner},{:token},unixepoch())")
        .bind({installation,provider,owner,token}).execute();
    });
    return e.json(200,{registered:true});
  } catch (_) {
    return e.json(503,{error:"push_registration_unavailable"});
  }
}, $apis.requireAuth("profiles"), $apis.skipSuccessActivityLog());

routerAdd("POST", "/api/lifeos/sync/push/unregister", (e) => {
  const body = e.requestInfo().body || {};
  const installation = String(body.installation || "");
  const provider = String(body.provider || "");
  if (provider && !["rustore","fcm"].includes(provider)) return e.json(400,{error:"invalid_provider"});
  if (!/^[a-f0-9-]{36}$/.test(installation)) {
    return e.json(400,{error:"invalid_installation"});
  }
  try {
    e.app.db().newQuery("DELETE FROM lifeos_sync_push_devices WHERE installation={:installation} AND owner={:owner} AND ({:provider}='' OR provider={:provider})")
      .bind({installation,owner:String(e.auth.id),provider}).execute();
    return e.json(200,{registered:false});
  } catch (_) {
    return e.json(503,{error:"push_registration_unavailable"});
  }
}, $apis.requireAuth("profiles"), $apis.skipSuccessActivityLog());
