/// <reference path="../pb_data/types.d.ts" />

// P0 — The server verifies accepted changes, never repairs history by scanning
// unrelated rows. All checks execute in the same transaction as the write.
// This also protects app.save() / saveNoValidate() model writes from providers.
onRecordCreateRequest((e) => {
    const h = require(`${__hooks}/records.interval_sanitize_helpers.js`);
    if (!e.auth ||
        h.fieldStr(e.record, "user_id") !== String(e.auth.id)) {
        e.next();
        return;
    }
    // An authenticated creation is an explicit new interval. Close only its
    // unique open predecessor at the supplied start; no general auto-repair.
    h.withRecordTransaction(e, tx => h.closeAuthorizedPredecessor(tx, e.record, false));
}, "records");

onRecordCreateExecute((e) => {
    const h = require(`${__hooks}/records.interval_sanitize_helpers.js`);
    h.withRecordTransaction(e, tx => h.assertNoOverlap(tx, e.record));
}, "records");

onRecordUpdateExecute((e) => {
    const h = require(`${__hooks}/records.interval_sanitize_helpers.js`);
    if (!h.temporalFieldsChanged(e.record)) {
        // Metadata saves must not overwrite a boundary modified concurrently.
        e.record.ignoreUnchangedFields(true);
        e.next();
        return;
    }
    h.withRecordTransaction(e, tx => {
        const current = tx.findRecordById("records", e.record.id);
        const old = e.record.original();
        for (const field of ["user_id", "parent_id", "status", "start_time", "end_time"]) {
            if (h.fieldStr(current, field) !== h.fieldStr(old, field)) {
                throw new BadRequestError("P0 stale timeline edit; refresh required");
            }
        }
        e.record.ignoreUnchangedFields(true);
        const beforeEnd = h.parseTimeMs(old, "end_time");
        const afterEnd = h.parseTimeMs(e.record, "end_time");
        if (afterEnd !== null && beforeEnd !== afterEnd) {
            h.closeOpenChildren(tx, e.record, afterEnd);
        }
        h.assertNoOverlap(tx, e.record);
    });
}, "records");
