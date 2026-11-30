/// <reference path="../pb_data/types.d.ts" />

// Post-commit callbacks deliberately perform the handoff in a fresh transaction.
// On failure the plan note remains intact. Existing note documents are never
// overwritten. Notes-only edits must not trigger another handoff.
onRecordAfterCreateSuccess((e) => {
  const h = require(`${__hooks}/notes.lifecycle_helpers.js`);
  if (e.record.getString("end_time") && e.record.getString("source_plan_id")) {
    try { h.transferToRecord(e.app, e.record.id); }
    catch (err) { e.app.logger().error("notes.handoff", "error", String(err)); }
  }
  e.next();
}, "records");

onRecordUpdate((e) => {
  const h = require(`${__hooks}/notes.lifecycle_helpers.js`);
  const shouldMove = h.isClosingLinkedRecord(e.record.original(), e.record);
  e.next();
  if (shouldMove) {
    try { h.transferToRecord(e.app, e.record.id); }
    catch (err) { e.app.logger().error("notes.handoff", "error", String(err)); }
  }
}, "records");

// Only explicit authenticated API deletes: do not interfere with account
// cascade cleanup or server-managed import deduplication.
onRecordDeleteRequest((e) => {
  const h = require(`${__hooks}/notes.lifecycle_helpers.js`);
  if (e.auth && e.auth.id === e.record.getString("user_id")) {
    h.archiveBeforeDelete(e.app, "plans", e.record);
  }
  e.next();
}, "plans");

onRecordDeleteRequest((e) => {
  const h = require(`${__hooks}/notes.lifecycle_helpers.js`);
  if (e.auth && e.auth.id === e.record.getString("user_id")) {
    h.archiveBeforeDelete(e.app, "records", e.record);
  }
  e.next();
}, "records");
