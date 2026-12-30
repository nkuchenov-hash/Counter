/// <reference path="../pb_data/types.d.ts" />
// Keep stable icon changes on the owner-verified CAS endpoint. Ordinary old
// client category PATCHes still write the same legacy fields as before.
onRecordCreateRequest(e => {
    const body = e.requestInfo().body || {};
    if (["icon_key", "icon_filled", "icon_revision", "icon_operation_id"]
        .some(k => Object.prototype.hasOwnProperty.call(body, k))) {
        throw new BadRequestError("Use the category icon endpoint");
    }
    e.next();
}, "categories");
onRecordUpdateRequest(e => {
    const body = e.requestInfo().body || {};
    if (["icon_key", "icon_filled", "icon_revision", "icon_operation_id"]
        .some(k => Object.prototype.hasOwnProperty.call(body, k))) {
        throw new BadRequestError("Use the category icon endpoint");
    }
    e.next();
}, "categories");

routerAdd("POST", "/api/lifeos/category-icon/{id}", e => {
    const info = e.requestInfo();
    const owner = String(info.auth.id);
    const id = e.request.pathValue("id");
    const body = info.body || {};
    const allowed = ["key", "filled", "baseRevision", "operationId", "ancestors", "legacy"];
    const op = value => typeof value === "string" &&
        /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(value);
    if (!/^[a-z0-9]{15}$/.test(id) || Object.keys(body).some(k => !allowed.includes(k)) ||
        typeof body.key !== "string" || !/^[A-Za-z0-9_-]{1,160}$/.test(body.key) ||
        typeof body.filled !== "boolean" || !Number.isSafeInteger(body.baseRevision) ||
        body.baseRevision < 0 || !op(body.operationId) ||
        typeof body.legacy !== "boolean" || !Array.isArray(body.ancestors) ||
        body.ancestors.length > 4096 || body.ancestors.some(value => !op(value))) {
        throw new BadRequestError("Invalid category icon mutation");
    }
    let reply;
    e.app.runInTransaction(tx => {
        let row;
        try { row = tx.findRecordById("categories", id); }
        catch (_) { throw new NotFoundError("Category not found"); }
        if (row.getString("user_id") !== owner || row.getBool("is_archived")) {
            throw new NotFoundError("Category not found");
        }
        const state = () => ({
            key: row.getString("icon_key"),
            filled: row.getBool("icon_filled"),
            revision: row.getInt("icon_revision"),
            operationId: row.getString("icon_operation_id")
        });
        const before = state();
        if (before.operationId === body.operationId) {
            // Retry after a lost response: exact operation is idempotent.
            const exact = before.key === body.key && before.filled === body.filled;
            reply = {...before, applied: exact, conflict: !exact};
            return;
        }
        // Unversioned old device preferences can only initialize an empty
        // remote slot. An explicit stale operation cannot replace an unrelated
        // newer remote choice. Its own in-flight ancestor may be superseded.
        const eligible = body.legacy
            ? before.revision === 0 && !before.key
            : before.revision === body.baseRevision ||
              (before.operationId && body.ancestors.includes(before.operationId));
        if (!eligible) {
            reply = {...before, applied: false, conflict: true};
            return;
        }
        row.set("icon_key", body.key);
        row.set("icon_filled", body.filled);
        row.set("icon_revision", before.revision + 1);
        row.set("icon_operation_id", body.operationId);
        tx.save(row);
        reply = {...state(), applied: true, conflict: false};
    });
    return e.json(200, reply);
}, $apis.requireAuth("profiles"));
