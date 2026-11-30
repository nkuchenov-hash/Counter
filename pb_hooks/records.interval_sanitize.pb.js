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

// A Stop is not a historical edit. It must compare and close atomically,
// otherwise a delayed retry could overwrite a later factual sleep correction.
routerAdd("POST", "/api/records/stop", function(e) {
    if (!e.auth) return e.json(401, {error:"sign_in_required"});
    const h = require(__hooks + "/records.interval_sanitize_helpers.js");
    const owner = String(e.auth.id);
    const b = e.requestInfo().body || {};
    const id = String(b.id || "");
    const businessId = String(b.business_id || "");
    const end = Date.parse(String(b.effective_end || "").replace(" ", "T"));
    const expectedStart = b.expected_start ? Date.parse(String(b.expected_start).replace(" ", "T")) : null;
    if (!/^[a-z0-9]{15}$/.test(id) || !businessId || !Number.isFinite(end) ||
        (expectedStart !== null && !Number.isFinite(expectedStart))) {
        return e.json(400, {error:"invalid_stop"});
    }
    try {
        e.app.runInTransaction(tx => {
            const row = tx.findRecordById("records", id);
            if (h.fieldStr(row,"user_id") !== owner ||
                (h.fieldStr(row,"record_id") !== businessId && row.id !== businessId)) {
                throw new Error("not_owned");
            }
            const start = h.parseTimeMs(row,"start_time");
            const closed = h.parseTimeMs(row,"end_time");
            if (start === null || end < start || (expectedStart !== null && start !== expectedStart)) {
                throw new Error("stale_stop");
            }
            if (closed !== null) {
                if (closed === end) return; // lost acknowledgement, exact retry
                throw new Error("stale_stop");
            }
            if (h.fieldStr(row,"status") !== "running") throw new Error("stale_stop");
            row.set("end_time", new Date(end).toISOString());
            row.set("status","stopped");
            tx.save(row);
        });
        return e.json(200,{ok:true,id:id});
    } catch (error) {
        const reason = String(error && error.message || error);
        return e.json(reason === "not_owned" ? 404 : 409,{error:reason === "not_owned" ? "record_not_found" : "timeline_stop_conflict"});
    }
});
