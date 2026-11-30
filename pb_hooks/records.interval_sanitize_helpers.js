/// <reference path="../pb_data/types.d.ts" />

// P0: generic integrity checks are read-only. Only the authenticated create
// request or an explicitly authorized sleep importer may change a predecessor.
function fieldStr(rec, field) {
    const v = rec.get(field);
    return v == null ? "" : String(v).trim();
}

function isPrimaryRecord(rec) {
    return fieldStr(rec, "parent_id").length === 0;
}

function parseTimeMs(rec, field) {
    const raw = fieldStr(rec, field);
    if (!raw) return null;
    const t = Date.parse(raw.replace(" ", "T"));
    if (!Number.isFinite(t)) throw new BadRequestError("Invalid timeline timestamp: " + field);
    return t;
}

function validateStartEndOrder(rec) {
    const start = parseTimeMs(rec, "start_time");
    const end = parseTimeMs(rec, "end_time");
    if (start === null || (end !== null && end < start)) {
        throw new BadRequestError("Invalid timeline interval");
    }
    const running = fieldStr(rec, "status") === "running";
    if (running !== (end === null)) {
        throw new BadRequestError("Timeline status/end mismatch");
    }
}

// Query only intervals potentially touching this subject; no all-history scan,
// no oldest-2000 blind spot. Stop as soon as ambiguity is established.
function overlappingPrimaries(app, subject) {
    const owner = fieldStr(subject, "user_id");
    if (!owner) throw new BadRequestError("Missing timeline owner");
    const start = parseTimeMs(subject, "start_time");
    const end = parseTimeMs(subject, "end_time");
    if (start === null) throw new BadRequestError("Missing timeline start");
    if (end === start) return []; // Empty half-open intervals are valid.
    const id = subject.id || fieldStr(subject, "id");
    // PocketBase date fields are stored with a space, not an ISO T. Its
    // filter binder serializes an empty string as JSON quotes, so use the
    // literal empty relation only for the root scope.
    const params = { uid: owner, begin: new Date(start).toISOString().replace('T', ' ') };
    const parentId = fieldStr(subject, "parent_id");
    let filter = "user_id = {:uid} && " + (parentId ? "parent_id = {:parent}" : "parent_id = ''") +
        " && (end_time = '' || end_time > {:begin})";
    if (parentId) params.parent = parentId;
    if (id) { filter += " && id != {:id}"; params.id = id; }
    if (end !== null) {
        filter += " && start_time < {:finish}";
        params.finish = new Date(end).toISOString().replace('T', ' ');
    }
    const out = [];
    const size = 32;
    for (let offset = 0; ; offset += size) {
        const rows = app.findRecordsByFilter("records", filter, "+start_time,+id", size, offset, params);
        for (const other of rows) {
            if (fieldStr(other, "parent_id") !== parentId || fieldStr(other, "user_id") !== owner ||
                (id && other.id === id)) continue;
            const os = parseTimeMs(other, "start_time");
            const oe = parseTimeMs(other, "end_time");
            if (os === null || (oe !== null && oe < os)) {
                throw new BadRequestError("Existing timeline conflict requires review");
            }
            if (oe === os || (end !== null && os >= end) || (oe !== null && oe <= start)) continue;
            out.push(other);
            if (out.length === 2) return out;
        }
        if (rows.length < size) return out;
    }
}

function assertNoOverlap(app, subject) {
    validateStartEndOrder(subject);
    const parentId = fieldStr(subject, "parent_id");
    if (parentId) {
        const parent = app.findRecordById("records", parentId);
        const start = parseTimeMs(subject, "start_time"), end = parseTimeMs(subject, "end_time");
        const ps = parseTimeMs(parent, "start_time"), pe = parseTimeMs(parent, "end_time");
        if (parent.id === subject.id || ps === null ||
            fieldStr(parent, "user_id") !== fieldStr(subject, "user_id") ||
            start < ps || (pe !== null && (end === null || end > pe))) {
            throw new BadRequestError("Child interval outside parent");
        }
        // Reject cycles in the record hierarchy. Follow ancestors only.
        let ancestor = parent;
        const seen = new Set([subject.id]);
        for (;;) {
            if (seen.has(ancestor.id)) throw new BadRequestError("Timeline hierarchy cycle");
            seen.add(ancestor.id);
            const next = fieldStr(ancestor, "parent_id");
            if (!next) break;
            ancestor = app.findRecordById("records", next);
        }
    }
    if (overlappingPrimaries(app, subject).length) {
        throw new BadRequestError("P0 timeline interval conflict; no history changed");
    }
}

function isSleep(rec) {
    const title = fieldStr(rec, "title").toLowerCase();
    return title === "sleep" || title === "сон" ||
        fieldStr(rec, "external_kind") === "sleep" || !!fieldStr(rec, "sleep_source");
}

// This may only run inside the SAME transaction as saving the newly authorized
// interval. Never use now(); never truncate multiple or later records.
function closeAuthorizedPredecessor(app, subject, allowClosed) {
    validateStartEndOrder(subject);
    const overlaps = overlappingPrimaries(app, subject);
    if (!overlaps.length) return;
    const prior = overlaps[0];
    const start = parseTimeMs(subject, "start_time");
    const priorStart = parseTimeMs(prior, "start_time");
    const priorEnd = parseTimeMs(prior, "end_time");
    if (overlaps.length !== 1 || priorStart === null || priorStart >= start ||
        (!allowClosed && priorEnd !== null) ||
        (allowClosed && isSleep(prior))) {
        throw new BadRequestError("P0 timeline conflict requires review");
    }
    closeOpenChildren(app, prior, start);
    prior.set("end_time", new Date(start).toISOString());
    prior.set("status", "stopped");
    app.save(prior);
}

// The same authorized stop also ends its open subordinate activities.
// No closed child is rewritten and no unrelated row is touched.
function closeOpenChildren(app, parent, boundary) {
    if (boundary === null) return;
    const owner = fieldStr(parent, "user_id");
    const id = parent.id;
    if (!id) return;
    const params = {owner, id, boundary: new Date(boundary).toISOString().replace('T', ' ')};
    const filter = "user_id = {:owner} && parent_id = {:id} && (end_time = '' || end_time > {:boundary})";
    const children = app.findRecordsByFilter("records", filter, "+start_time", 101, 0, params);
    if (children.length >= 101) throw new BadRequestError("Too many child conflicts");
    for (const child of children) {
        const childStart = parseTimeMs(child, "start_time");
        if (parseTimeMs(child, "end_time") !== null ||
            childStart === null || childStart > boundary) {
            throw new BadRequestError("Child conflicts with parent boundary");
        }
        closeOpenChildren(app, child, boundary);
        child.set("end_time", new Date(boundary).toISOString());
        child.set("status", "stopped");
        app.save(child);
    }
}

// Called explicitly by enabled/authorized provider runtimes, not by generic
// model hooks, startup, reconciliation, or ordinary metadata updates.
function saveAuthorizedSleepInterval(app, subject) {
    const source = fieldStr(subject, "external_source");
    if (["xiaomi", "google_fit", "google_health"].indexOf(source) < 0 ||
        fieldStr(subject, "external_kind") !== "sleep" ||
        fieldStr(subject, "sleep_source") !== source ||
        !fieldStr(subject, "external_id") || !isPrimaryRecord(subject) ||
        parseTimeMs(subject, "end_time") === null) {
        throw new BadRequestError("Missing authorized sleep event");
    }
    app.runInTransaction((tx) => {
        closeAuthorizedPredecessor(tx, subject, true);
        assertNoOverlap(tx, subject);
        tx.save(subject);
    });
}

function temporalFieldsChanged(rec) {
    const old = rec.original();
    return ["user_id", "parent_id", "status", "start_time", "end_time"]
        .some(field => fieldStr(old, field) !== fieldStr(rec, field));
}

function withRecordTransaction(e, work) {
    const originalApp = e.app;
    try {
        originalApp.runInTransaction(tx => {
            e.app = tx;
            work(tx);
            e.next();
        });
    } finally {
        e.app = originalApp;
    }
}

module.exports = {
    fieldStr, isPrimaryRecord, parseTimeMs, validateStartEndOrder,
    overlappingPrimaries, assertNoOverlap, closeAuthorizedPredecessor,
    saveAuthorizedSleepInterval, temporalFieldsChanged, withRecordTransaction, closeOpenChildren,
};
