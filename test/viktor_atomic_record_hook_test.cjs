'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

let handler;
vm.runInNewContext(fs.readFileSync('pb_hooks/viktor.record_resize.pb.js', 'utf8'),
  {routerAdd(method, route, fn) {
    assert.equal(method, 'POST');
    assert.equal(route, '/api/viktor/records/resize-adjacent');
    handler = fn;
  }, Date, Set, Object, Array, Number, String, RegExp, Math}, {timeout: 3000});
assert.equal(typeof handler, 'function');

const owner = 'aaaaabbbbbccccc';
const stranger = 'bbbbbaaaaaccccc';
const firstId = 'firstrecord0001';
const secondId = 'secondrecord001';
const obstacleId = 'otherrecord0001';
const revision = '2026-11-13T17:30:00.000Z';
const start = '2026-11-13T13:00:00.000Z';
const oldBoundary = '2026-11-13T14:00:00.000Z';
const finish = '2026-11-13T16:00:00.000Z';
const newBoundary = '2026-11-13T13:30:00.000Z';

const clone = data => JSON.parse(JSON.stringify(data));
let rows;
let rejectedSave = '';
function reset() {
  rows = {
    [firstId]: {user_id:owner, title:'Обед', parent_id:'',
      updated:revision,status:'stopped',start_time:start,
      end_time:oldBoundary},
    [secondId]: {user_id:owner, title:'Этника сайт', parent_id:'',
      updated:revision,status:'stopped',start_time:oldBoundary,
      end_time:finish},
  };
  rejectedSave = '';
}
reset();
function model(id, obj) {
  return {id, getString(k) {return String(obj[k] ?? '');},
    set(k,v) {obj[k] = v;}};
}
const app = {
  runInTransaction(callback) {
    const staged = clone(rows);
    callback({
      findRecordById(table,id) {
        assert.equal(table,'records');
        if (!staged[id]) throw new Error('missing_record');
        return model(id,staged[id]);
      },
      findRecordsByFilter(table,filter,sort,limit,offset,params) {
        assert.equal(table,'records');
        return Object.entries(staged).filter(([,row]) => {
          if (row.user_id !== owner) return false;
          const t = Date.parse(row.start_time);
          if (filter.includes('start_time >')) {
            return t > Date.parse(params.first) &&
              t < Date.parse(params.second);
          }
          const end = row.end_time ? Date.parse(row.end_time)
              : Number.POSITIVE_INFINITY;
          return t < Date.parse(params.finish) &&
            end > Date.parse(params.begin);
        }).map(([id,obj])=>model(id,obj));
      },
      save(record) {
        if (record.id === rejectedSave) throw Error('simulated_save_failure');
      },
    });
    rows = staged;
  },
};
function request() {
  return {
    request_id:'viktor_20261113_abcdef012345',
    first:{id:firstId,expected_title:'Обед',expected_status:'stopped',
      expected_updated:revision,expected_start:start,
      expected_end:oldBoundary,new_end:newBoundary},
    second:{id:secondId,expected_title:'Этника сайт',
      expected_status:'stopped',expected_updated:revision,
      expected_start:oldBoundary,expected_end:finish,
      new_start:newBoundary},
  };
}
function call(payload=request(), user=owner) {
  let answer;
  handler({
    requestInfo() {return {auth:user ? {id:user} : null,body:payload};},
    app, json(status,body) {answer={status,body}; return answer;},
  });
  return answer;
}
assert.equal(call(request(),null).status,401);
assert.equal(call({...request(),rogue:true}).status,200,
  'Extra top-level fields are inert and cannot change the whitelist');
reset();
const wrongUser=call(request(),stranger);
assert.equal(wrongUser.status,409);
assert.equal(rows[firstId].end_time,oldBoundary);
reset();
assert.equal(call({...request(),first:{...request().first,
  unexpected:'anything'}}).status,400);
assert.equal(call({...request(),second:{...request().second,
  id:firstId}}).status,400);
assert.equal(call({...request(),first:{...request().first,
  new_end:'2026-11-13T14:30:00.000Z'}}).status,400);
assert.equal(call({...request(),second:{...request().second,
  expected_updated:'2026-11-13T17:30:00.500Z'}}).status,409);
assert.equal(rows[firstId].end_time,oldBoundary);
rows[obstacleId]={user_id:owner,title:'Call',parent_id:'',
  updated:revision,status:'stopped',
  start_time:'2026-11-13T13:40:00.000Z',
  end_time:'2026-11-13T13:55:00.000Z'};
assert.equal(call().status,409);
assert.equal(rows[firstId].end_time,oldBoundary);
delete rows[obstacleId];
rejectedSave=secondId;
assert.equal(call().status,409);
assert.equal(rows[firstId].end_time,oldBoundary,
  'Failure on second save must rollback first edit');
rejectedSave='';
assert.equal(call().status,200);
assert.equal(rows[firstId].end_time,newBoundary);
assert.equal(rows[secondId].start_time,newBoundary);
assert.equal(rows[secondId].end_time,finish);
assert.equal(call().status,409,
  'A stale request cannot be committed twice');
process.stdout.write('Viktor atomic Record resize transaction verified\\n');

// P0 timeline interval scenarios
{
const h = require('../pb_hooks/records.interval_sanitize_helpers.js');
global.BadRequestError = Error;

const stamp = t => '2026-11-29T' + t + ':00.000Z';
const row = (id, s, end, extra={}) => {
  const values = {id, user_id:'u', parent_id:'', title:'Activity', start_time:stamp(s),
    end_time:end ? stamp(end) : '', status:end ? 'completed' : 'running', ...extra};
  return {id, get:k=>values[k], set:(k,v)=>values[k]=v, values};
};
function app(rows) {
  let saves=0, queries=0;
  const a = {
    rows, get saves(){return saves}, get queries(){return queries},
    findRecordsByFilter(collection, filter, sort, limit, offset, p) {
      queries++;
      assert.equal(collection, 'records');
      if (p.id && p.boundary) return rows.filter(r=>r.values.parent_id===p.id && (!r.values.end_time || Date.parse(r.values.end_time)>Date.parse(p.boundary))).slice(0,limit);
      assert.match(filter,/end_time > \{:begin\}/);
      assert.match(filter,/parent_id = \{:parent\}/);
      assert.ok(limit <= 32);
      return rows.filter(r=>r.values.user_id===p.uid && r.values.parent_id === p.parent &&
        r.id!==p.id && (!r.values.end_time || Date.parse(r.values.end_time)>Date.parse(p.begin)) &&
        (!p.finish || Date.parse(r.values.start_time)<Date.parse(p.finish)))
        .sort((a,b)=>a.values.start_time.localeCompare(b.values.start_time)).slice(offset,offset+limit);
    },
    findRecordById(collection,id){const r=rows.find(r=>r.id===id);if(!r)throw Error('missing parent');return r;},
    save(r){saves++;if(!rows.includes(r))rows.push(r);},
    runInTransaction(fn) {
      const snapshot=rows.map(r=>[r,{...r.values}]), length=rows.length;
      try{fn(a);}catch(err){
        rows.length=length;
        for(const [r,v] of snapshot) Object.assign(r.values,v);
        throw err;
      }
    },
  };
  return a;
}
{
 const older=Array.from({length:2500},(_,i)=>row('old'+i,'00:00','00:01'));
 const a=row('a','06:18',null), b=row('b','07:36',null);
 const db=app([...older,a]);
 h.closeAuthorizedPredecessor(db,b,false);
 assert.equal(a.get('end_time'),stamp('07:36'));
 h.assertNoOverlap(db,b);
 assert.equal(db.saves,1);
 assert.equal(db.queries,3);
}
{
 const a=row('a','06:18',null), b=row('b','07:36',null), c=row('c','08:14',null);
 const db=app([a,b]);
 assert.throws(()=>h.closeAuthorizedPredecessor(db,c,false),/conflict/);
 assert.equal(db.saves,0);
 assert.equal(a.get('end_time'),'');
 assert.equal(b.get('end_time'),'');
}
{
 const film=row('film','20:00',null);
 const sleep=row('sleep','22:40','23:59',{title:'Сон', external_kind:'sleep',external_source:'xiaomi',sleep_source:'xiaomi',external_id:'night-1'});
 const db=app([film]);
 h.saveAuthorizedSleepInterval(db,sleep);
 assert.equal(film.get('end_time'),stamp('22:40'));
 assert.equal(sleep.get('start_time'),stamp('22:40'));
 assert.equal(sleep.get('end_time'),stamp('23:59'));
 assert.equal(db.saves,2);
}
{
 const film=row('film','20:00','23:50'), later=row('later','23:00','23:20');
 const sleep=row('sleep','22:40','23:59',{title:'Sleep',external_kind:'sleep',external_source:'xiaomi',sleep_source:'xiaomi',external_id:'night-1'});
 const db=app([film,later]);
 assert.throws(()=>h.saveAuthorizedSleepInterval(db,sleep),/conflict/);
 assert.equal(film.get('end_time'),stamp('23:50'));
 assert.equal(db.saves,0);
}
{
 const db=app([row('a','06:18','07:36')]);
 assert.throws(()=>h.assertNoOverlap(db,row('b','07:35','08:00')),/conflict/);
 h.assertNoOverlap(db,row('b','07:36','08:00'));
 h.assertNoOverlap(db,row('zero','07:00','07:00'));
 assert.equal(db.saves,0);
}
{
 const db=app([]);
 db.findRecordsByFilter=()=>{throw Error('query failed')};
 assert.throws(()=>h.assertNoOverlap(db,row('new','07:00',null)),/query failed/);
}
console.log('P0 timeline hook scenarios passed');

{
 const parent=row('parent','06:00','08:00');
 const first=row('first','06:10','06:20',{parent_id:'parent'});
 const db=app([parent,first]);
 h.assertNoOverlap(db,row('second','06:20','06:30',{parent_id:'parent'}));
 assert.throws(()=>h.assertNoOverlap(db,row('overlap','06:15','06:30',{parent_id:'parent'})),/conflict/);
 assert.throws(()=>h.assertNoOverlap(db,row('outside','07:59','08:01',{parent_id:'parent'})),/outside parent/);
}
{
 const parent=row('parent','06:00',null);
 const child=row('child','06:10',null,{parent_id:'parent'});
 const db=app([parent,child]);
 h.closeAuthorizedPredecessor(db,row('next','07:00',null),false);
 assert.equal(parent.get('end_time'),stamp('07:00'));
 assert.equal(child.get('end_time'),stamp('07:00'));
}
}
