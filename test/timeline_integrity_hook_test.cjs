const assert = require('node:assert/strict');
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
      assert.match(filter,/end_time > \{:begin\}/);
      assert.match(filter,/parent_id = ''/);
      assert.ok(limit <= 32);
      return rows.filter(r=>r.values.user_id===p.uid && !r.values.parent_id &&
        r.id!==p.id && (!r.values.end_time || Date.parse(r.values.end_time)>Date.parse(p.begin)) &&
        (!p.finish || Date.parse(r.values.start_time)<Date.parse(p.finish)))
        .sort((a,b)=>a.values.start_time.localeCompare(b.values.start_time)).slice(offset,offset+limit);
    },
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
 assert.equal(db.queries,2);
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
