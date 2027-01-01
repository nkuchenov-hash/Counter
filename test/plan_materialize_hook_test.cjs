'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const owner = 'testowner000001', other = 'testowner000002';
const parent = 'testseries00001', category = 'testcategory001', tag = 'testtag00000001';
const planId = 'c4a90000-d7c2-5211-9c31-a39311a8be1f';
const copy = x => JSON.parse(JSON.stringify(x));
let route, skipRoute, data, rejectParentSave = false, next = 0;
class MockRecord {
  constructor(collection, id = 'testchild' + String(++next).padStart(6,'0'), values = {}) {
    this.collection = collection;
    this.id = id;
    this.values = values;
  }
  getString(key) {
    const value = this.values[key];
    return typeof value === 'object' && value !== null ? JSON.stringify(value) : String(value ?? '');
  }
  getBool(key) { return this.values[key] === true; }
  set(key, value) { this.values[key] = value; }
  publicExport() { return {id:this.id, ...copy(this.values)}; }
}
vm.runInNewContext(fs.readFileSync('pb_hooks/plans.materialize.pb.js','utf8'), {
  routerAdd(method, path, f) {
    assert.equal(method,'POST');
    if (path === '/api/plans/materialize') route=f;
    else if (path === '/api/plans/skip-occurrence') skipRoute=f;
    else assert.fail(path);
  }, Record:MockRecord,
});
function reset() {
  data = {plans:{[parent]:{user_id:owner,plan_id:'series',rrule:'FREQ=DAILY',exception_dates:['2026-12-01']}},
    categories:{[category]:{user_id:owner}}, tags:{[tag]:{user_id:owner}}};
  rejectParentSave = false;
}
const app = {
  runInTransaction(callback) {
    const staged = copy(data);
    callback({
      findCollectionByNameOrId(name) { assert.equal(name,'plans'); return name; },
      findRecordById(name,id) {
        if (!staged[name]?.[id]) throw Error('missing');
        return new MockRecord(name,id,staged[name][id]);
      },
      findRecordsByFilter(name,filter,sort,limit,offset,params) {
        assert.equal(name,'plans'); assert.equal(limit,2);
        return Object.entries(staged.plans).filter(([,v]) =>
          v.user_id === params.owner && (params.plan !== undefined ? v.plan_id === params.plan :
            v.parent_plan_id === params.parent && v.recurrence_instance_date_key === params.day))
          .slice(0,limit).map(([id,v])=>new MockRecord(name,id,v));
      },
      delete(record) { delete staged[record.collection][record.id]; },
      save(record) {
        if (rejectParentSave && record.id === parent) throw Error('parent_save_failure');
        staged[record.collection][record.id] = copy(record.values);
      },
    });
    data=staged;
  },
};
const payload = {plan_id:planId,user_id:owner,parent_plan_id:parent,
  recurrence_instance_date_key:'2026-12-24',initial_date_key:'2026-12-24',
  category_id:category,title:'Edited occurrence',is_done:true,is_postponed:false,
  order:1,tags_link:[tag]};
function call(body=payload, auth=owner) {
  let response;
  route({requestInfo:()=>({auth:auth?{id:auth}:null,body}),app,
    json(status,body){response={status,body};return response;}});
  return response;
}
reset();
assert.equal(call(payload,null).status,401);
assert.equal(call({...payload,user_id:other},other).status,409);
assert.equal(call({...payload,recurrence_instance_date_key:'2026-02-31'}).status,400);
assert.equal(call({...payload,rrule:'FREQ=WEEKLY'}).status,400);
rejectParentSave=true;
assert.equal(call().status,409);
assert.equal(Object.keys(data.plans).length,1);
assert.deepEqual(data.plans[parent].exception_dates,['2026-12-01']);
rejectParentSave=false;
data.tags[tag].user_id=other;
assert.equal(call().body.error,'foreign_tag');
data.tags[tag].user_id=owner;
const made=call(); assert.equal(made.status,200);
assert.equal(made.body.record.plan_id,planId);
assert.deepEqual(data.plans[parent].exception_dates,['2026-12-01','2026-12-24']);
assert.equal(Object.keys(data.plans).length,2);
data.plans[made.body.record.id].title='Later edit';
const retry=call(); assert.equal(retry.status,200);
assert.equal(retry.body.record.title,'Later edit');
assert.equal(retry.body.replayed,true);
assert.equal(Object.keys(data.plans).length,2);
assert.equal(call({...payload,plan_id:'c4a90000-d7c2-5211-9c31-a39311a8be2f'}).status,409);
delete data.plans[made.body.record.id];
assert.equal(call().body.error,'occurrence_already_skipped');
assert.equal(Object.keys(data.plans).length,1);
reset();
data.plans[parent].exception_dates={invalid:true};
assert.equal(call().body.error,'invalid_exceptions');
assert.equal(Object.keys(data.plans).length,1);
function skip(cancel = false) {
  let response;
  skipRoute({requestInfo:()=>({auth:{id:owner},body:{user_id:owner,parent_plan_id:parent,
    recurrence_instance_date_key:payload.recurrence_instance_date_key,plan_id:planId,cancel_materialization:cancel}}),
    app,json(status,body){response={status,body};return response;}});
  return response;
}
reset();
assert.equal(skip().status,200);
assert.equal(call().body.error,'occurrence_already_skipped');
assert.equal(skip().status,200);
reset();
assert.equal(call().status,200);
assert.equal(skip().status,409);
assert.equal(skip(true).status,200);
assert.equal(Object.keys(data.plans).length,1);
assert.equal(call().body.error,'occurrence_already_skipped');
reset();
const legacy = call({...payload, plan_id:'c4a90000-d7c2-5211-9c31-a39311a8be2f'});
assert.equal(legacy.status,200);
assert.equal(skip().body.error,'occurrence_conflict');
assert.equal(Object.keys(data.plans).length,2);
console.log('Atomic recurring materialization: transaction rollback, exact replay, foreign relations and no resurrection passed.');
