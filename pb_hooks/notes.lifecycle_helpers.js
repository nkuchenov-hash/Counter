/// <reference path="../pb_data/types.d.ts" />

// Never delete a source document until a replacement is durable.
// The existing plans/records notes fields remain authoritative.
function readJson(row, key, fallback) {
  const raw = row.getString(key);
  if (!raw) return fallback;
  try { return JSON.parse(raw) ?? fallback; }
  catch (_) { throw new Error("notes_invalid_json_" + key); }
}

function readPayload(row, kind) {
  return {
    plain: row.getString(kind === "plans" ? "notes_plain" : "note"),
    delta: readJson(row, "notes_delta", null),
    checklist: readJson(row, "checklist", []),
  };
}

function hasContent(p) {
  if (p.plain.trim() || (Array.isArray(p.checklist) && p.checklist.length)) return true;
  if (!p.delta) return false;
  if (Array.isArray(p.delta)) return p.delta.some(b => b && String(b.insert ?? "").trim());
  if (Array.isArray(p.delta.ops)) return p.delta.ops.some(b => b && String(b.insert ?? "").trim());
  if (!Array.isArray(p.delta.blocks)) return true; // unknown format: preserve
  return p.delta.blocks.some(b => {
    if (!b) return false;
    const type = b.type;
    const textual = ["paragraph", "heading", "checklist", "bulleted_list",
      "numbered_list", "quote", "callout", "code", "collapsible"].includes(type);
    if (!textual) return true; // preserve media/unknown block formats
    return String(b.text ?? "").trim() ||
        (Array.isArray(b.runs) && b.runs.some(r => String(r.text ?? "").trim()));
  });
}

function isCanonical(delta) {
  return delta && ["lifeos_notes_blocks_v1", "lifeos_notes_blocks_v2"].includes(delta.format)
    && Array.isArray(delta.blocks);
}

function withIdentity(payload, kind, id) {
  if (!isCanonical(payload.delta)) return payload;
  const meta = payload.delta.meta || {};
  return { ...payload, delta: { ...payload.delta,
    meta: { ...meta, noteId: meta.noteId || kind + ":" + id } } };
}

function writePayload(row, kind, payload) {
  row.set(kind === "plans" ? "notes_plain" : "note", payload.plain);
  row.set("notes_delta", payload.delta);
  row.set("checklist", payload.checklist);
}

function isClosingLinkedRecord(before, after) {
  const link = after.getString("source_plan_id");
  return !!(after.getString("end_time") && link &&
    (!before.getString("end_time") || before.getString("source_plan_id") !== link));
}

function isScheduledPlan(plan) {
  return !!(plan.getString("start_time") || plan.getString("initial_date_key")
    || plan.getString("rrule"));
}

// A closed explicitly linked record represents the actual event. If the
// record already contains a distinct note, preserve both rather than silently
// overwrite it. Never consume a recurring series template.
function transferToRecord(app, recordId) {
  app.runInTransaction(tx => {
    const record = tx.findRecordById("records", recordId);
    if (!record.getString("end_time")) return;
    const planId = record.getString("source_plan_id");
    const owner = record.getString("user_id");
    if (!planId || !owner) return;
    const plans = tx.findRecordsByFilter("plans",
      "id = {:id} && user_id = {:owner}", "", 1, 0,
      {id: planId, owner: owner});
    const plan = plans[0];
    if (!plan || plan.getString("rrule") || !isScheduledPlan(plan)) return;
    const source = withIdentity(readPayload(plan, "plans"), "plans", plan.id);
    if (!hasContent(source)) return;
    const target = readPayload(record, "records");
    if (hasContent(target)) return;
    writePayload(record, "records", source);
    tx.save(record);
    writePayload(plan, "plans", {plain: "", delta: null, checklist: []});
    tx.save(plan);
  });
}

// Preserve a note as a standalone library row before the source is removed.
// A stable business id makes retry safe. Do not archive standalone deletions.
// The request hook must fail closed if this save fails.
function archiveBeforeDelete(app, kind, source) {
  if (kind === "plans" && !isScheduledPlan(source)) return;
  const payload = withIdentity(readPayload(source, kind), kind, source.id);
  if (!hasContent(payload)) return;
  const owner = source.getString("user_id");
  const category = source.getString("category_id");
  if (!owner || !category) throw new Error("notes_archive_missing_owner_or_category");
  const key = "note-archive:" + kind + ":" + source.id;
  app.runInTransaction(tx => {
    const existing = tx.findRecordsByFilter("plans",
      "user_id = {:owner} && plan_id = {:key}", "", 2, 0,
      {owner: owner, key: key});
    if (existing.length) {
      // If the original delete failed, the user may have edited the source or
      // the archive since then. Never overwrite either; block on divergence.
      const saved = readPayload(existing[0], "plans");
      if (JSON.stringify(saved) !== JSON.stringify(payload)) {
        throw new Error("notes_archive_conflict");
      }
      return;
    }
    const note = new Record(tx.findCollectionByNameOrId("plans"));
    note.set("plan_id", key);
    note.set("user_id", owner);
    note.set("category_id", category);
    note.set("title", source.getString("title") || "\u2060");
    note.set("is_done", false);
    note.set("order", 0);
    writePayload(note, "plans", payload);
    tx.save(note);
  });
}

module.exports = {readPayload, hasContent, withIdentity, isClosingLinkedRecord, transferToRecord, archiveBeforeDelete};
