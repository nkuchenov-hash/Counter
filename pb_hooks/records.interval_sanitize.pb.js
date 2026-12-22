/// <reference path="../pb_data/types.d.ts" />
// Keep legacy REST starts and the versioned app endpoint on the same writer.
onRecordCreateRequest((e) => {
    e.record.set("__lifeosGateInfo", e.requestInfo());
    e.next();
}, "records");
onRecordCreateExecute((e) => {
    require(`${__hooks}/records.interval_sanitize_helpers.js`).create(e);
}, "records");
onRecordUpdateRequest((e) => {
    const info = e.requestInfo();
    e.record.set("__lifeosGateInfo", info);
    const body = info.body || {};
    e.record.set("__lifeosExplicitTimeEdit",
        Object.prototype.hasOwnProperty.call(body, "end_time") ||
        Object.prototype.hasOwnProperty.call(body, "start_time"));
    e.next();
}, "records");
onRecordUpdateExecute((e) => {
    require(`${__hooks}/records.interval_sanitize_helpers.js`).update(e);
}, "records");
routerAdd("POST", "/api/lifeos/record-handoff/start", (e) => {
    return require(`${__hooks}/records.interval_sanitize_helpers.js`).start(e);
}, $apis.requireAuth("profiles"));
routerAdd("POST", "/api/lifeos/record-handoff/stop", (e) => {
    return require(`${__hooks}/records.interval_sanitize_helpers.js`).stopOwned(e);
}, $apis.requireAuth("profiles"));
