/// <reference path="../pb_data/types.d.ts" />
// Records receive the exact boundaries captured by the client. Never walk
// the account's history or infer a stop for another record on save.
onRecordCreateRequest((e) => {
    const h = require(`${__hooks}/records.interval_sanitize_helpers.js`);
    h.validateStartEndOrder(e.record);
    e.next();
}, "records");

onRecordUpdateRequest((e) => {
    const h = require(`${__hooks}/records.interval_sanitize_helpers.js`);
    h.validateStartEndOrder(e.record);
    e.next();
}, "records");
