const test = require("node:test");
const assert = require("node:assert/strict");
const h = require("../pb_hooks/notes.lifecycle_helpers.js");

class Row {
  constructor(fields) { this.fields = {...fields}; this.id = fields.id; }
  getString(key) {
    const v = this.fields[key];
    return v == null ? "" : typeof v === "object" ? JSON.stringify(v) : String(v);
  }
  set(key, val) { this.fields[key] = val; }
}
const payload = {format:"lifeos_notes_blocks_v2",version:2,
  meta:{noteId:"original-note",createdAt:"2026-11-29T10:00:00Z"},
  blocks:[{id:"b",type:"paragraph",text:"Questions for doctor"}]};
function fixture(target = null) {
  const plan = new Row({id:"plan", user_id:"owner", category_id:"health",
    title:"Doctor", initial_date_key:"2026-12-07", notes_plain:"Questions for doctor",
    notes_delta:payload, checklist:[]});
  const record = new Row({id:"record", user_id:"owner", category_id:"health",
    title:"Doctor", end_time:"2026-12-07T10:00:00Z", source_plan_id:"plan",
    notes_delta:target, checklist:[]});
  const saves = [];
  const app = {
    runInTransaction: fn => fn(app),
    findRecordById: () => record,
    findRecordsByFilter: () => [plan],
    save: row => saves.push(row.id),
  };
  return {app, plan, record, saves};
}
test("handoff keeps original rich content and identity; retry is idempotent", () => {
  const x = fixture();
  h.transferToRecord(x.app, "record");
  assert.deepEqual(x.record.fields.notes_delta, payload);
  assert.equal(x.plan.fields.notes_delta, null);
  assert.deepEqual(x.saves, ["record", "plan"]);
  h.transferToRecord(x.app, "record");
  assert.equal(x.saves.length, 2);
});
test("existing record note and recurring template are never overwritten", () => {
  const x = fixture({...payload,meta:{noteId:"different"}});
  h.transferToRecord(x.app, "record");
  assert.equal(x.saves.length, 0);
  assert.equal(x.plan.fields.notes_plain,"Questions for doctor");
  const y = fixture();
  y.plan.fields.rrule = "FREQ=WEEKLY";
  h.transferToRecord(y.app, "record");
  assert.equal(y.saves.length, 0);
});
test("running or unlinked records cannot consume plan notes", () => {
  const x = fixture();
  x.record.fields.end_time = "";
  h.transferToRecord(x.app, "record");
  assert.equal(x.saves.length,0);
  x.record.fields.end_time = "2026-12-07";
  x.record.fields.source_plan_id = "";
  h.transferToRecord(x.app, "record");
  assert.equal(x.saves.length,0);
});
test("source deletion archives its complete document; standalone deletion is final", () => {
  const x = fixture();
  const notes = [];
  global.Record = class extends Row { constructor() {super({id:"archive"});} };
  const app = {
    runInTransaction: fn => fn(app),
    findRecordsByFilter: () => notes,
    findCollectionByNameOrId: () => ({}),
    save: note => notes.push(note),
  };
  h.archiveBeforeDelete(app,"plans",x.plan);
  assert.equal(notes.length,1);
  assert.deepEqual(notes[0].fields.notes_delta,payload);
  assert.equal(notes[0].fields.title,"Doctor");
  assert.equal(notes[0].fields.category_id,"health");
  h.archiveBeforeDelete(app,"plans",x.plan);
  assert.equal(notes.length,1);
  h.archiveBeforeDelete(app,"plans",notes[0]);
  assert.equal(notes.length,1);
});

test("only closing or newly linking a closed record triggers a handoff", () => {
  const before = new Row({end_time:"",source_plan_id:"plan"});
  const after = new Row({end_time:"2026-12-07",source_plan_id:"plan"});
  assert.equal(h.isClosingLinkedRecord(before,after),true);
  assert.equal(h.isClosingLinkedRecord(after,after),false);
  assert.equal(h.isClosingLinkedRecord(new Row({end_time:"2026-12-07"}),after),true);
});
