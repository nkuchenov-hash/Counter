'use strict';
const fs = require('node:fs');

const owner = 'aaaaabbbbbccccc';
const category = 'ccccccccccccccc';
const beforeId = 'before000000000';
const movingId = 'moving000000000';
const laterId = 'later0000000000';
const newId = 'created00000000';
const tag = 'tag000000000000';
const start = '2026-12-08T11:00:00.000Z';
const end = '2026-12-08T11:30:00.000Z';
const clone = x => JSON.parse(JSON.stringify(x));
function check(condition, message) {
  if (!condition) throw new Error(message);
}
class MockRecord {
  constructor() { this.id = ''; this.values = {}; }
  set(k,v) { this.values[k] = v; }
  getString(k) { return String(this.values[k] ?? ''); }
  getBool(k) { return this.values[k] === true; }
  getStringSlice(k) { return this.values[k] ?? []; }
  getFloat(k) { return Number(this.values[k] ?? 0); }
}
let route;
const hook = fs.readFileSync('pb_hooks/plans.explicit_insertion.pb.js','utf8');
new Function('routerAdd','Record',hook)((method,path,handler) => {
  check(method === 'POST' && path === '/api/plans/insert-explicit','wrong route');
  route = handler;
},MockRecord);
const initial = {
  [beforeId]:{user_id:owner,start_time:'2026-12-08T09:00:00.000Z',
    end_time:'2026-12-08T10:15:00.000Z',title:'3QC'},
  [movingId]:{user_id:owner,start_time:'2026-12-08T10:15:00.000Z',
    end_time:'2026-12-08T11:15:00.000Z',title:'CARROLL WOODS'},
  [laterId]:{user_id:owner,start_time:'2026-12-08T13:00:00.000Z',
    end_time:'2026-12-08T13:30:00.000Z',title:'Later',is_time_fixed:true},
};
const input = {
  plan:{plan_id:'00000000-0000-4000-8000-000000000001',user_id:owner,
    title:'CHAPEL HILL',category_id:category,start_time:start,end_time:end,
    initial_date_key:'2026-12-08',is_time_fixed:true},
  moves:[{id:movingId,before_start:initial[movingId].start_time,
    before_end:initial[movingId].end_time,start_time:end,
    end_time:'2026-12-08T12:30:00.000Z'}],
  fixed_tag_ids:[tag],
};
let stored;
let failAt = -1;
function reset() { stored = clone(initial); failAt = -1; }
function row(id,values) {
  const r = new MockRecord(); r.id=id; r.values=values; return r;
}
const app = {
  runInTransaction(callback) {
    const staged=clone(stored);
    let writes=0;
    callback({
      findRecordById(collection,id) {
        if (collection === 'categories' && id === category)
          return row(id,{user_id:owner});
        if (collection === 'tags' && id === tag)
          return row(id,{user_id:owner,default_plan_duration_minutes:30});
        if (collection === 'plans' && staged[id])
          return row(id,staged[id]);
        throw new Error('not_found');
      },
      findRecordsByFilter(collection,filter,order,limit,offset,params) {
        check(collection === 'plans','wrong collection');
        return Object.entries(staged).filter(([,v]) => {
          if (v.user_id !== params.owner) return false;
          if (params.pid !== undefined) return v.plan_id === params.pid;
          return Date.parse(v.start_time) < Date.parse(params.latest) &&
            (Date.parse(v.end_time) > Date.parse(params.earliest) ||
             (!v.end_time && Date.parse(v.start_time) >= Date.parse(params.lookback)));
        }).map(([id,v])=>row(id,v));
      },
      findCollectionByNameOrId(name) {
        check(name === 'plans','wrong create collection'); return {};
      },
      save(r) {
        if (writes++ === failAt) throw new Error('simulated_failure');
        if (!r.id) r.id=newId;
        staged[r.id]=clone(r.values);
      },
    });
    stored=staged;
  },
};
function call(body=input,auth=owner) {
  let response;
  route({requestInfo:()=>({auth:auth?{id:auth}:null,body}),app,
    json(status,body){response={status,body};return response;}});
  return response;
}
reset();
check(call(input,null).status===401,'anonymous must not write');
check(call({...input,plan:{...input.plan,user_id:'other'}}).status===400,
  'foreign owner must not write');
check(call({...input,moves:[]}).status===409,'unmoved overlap must reject');
check(JSON.stringify(stored)===JSON.stringify(initial),'rejected write mutated state');

for(const protection of [{is_time_fixed:true},{is_done:true},
    {rrule:'FREQ=DAILY'},{recurrence_instance_date_key:'2026-12-08'},
    {tags_link:[tag]},{user_id:'foreign'}]) {
  reset(); Object.assign(stored[movingId],protection);
  const old=JSON.stringify(stored);
  check(call().status===409,'protected or foreign move accepted');
  check(JSON.stringify(stored)===old,'protected move changed state');
}
reset();
stored[movingId].end_time='2026-12-08T11:20:00.000Z';
check(call().status===409,'stale source schedule accepted');
reset();
check(call({...input,moves:[{...input.moves[0],
  end_time:'2026-12-08T12:15:00.000Z'}]}).status===400,'duration loss accepted');
reset();
failAt=1;
check(call().status===409,'failed create did not fail whole transaction');
check(JSON.stringify(stored)===JSON.stringify(initial),'failed create left partial move');
reset();
const saved=call();
check(saved.status===200 && saved.body.ok===true,'valid insertion failed');
check(stored[newId].start_time===start && stored[newId].is_time_fixed===true,
  'meeting not pinned at 11:00');
check(stored[movingId].start_time===end &&
  stored[movingId].end_time==='2026-12-08T12:30:00.000Z','duration-preserving move failed');
check(JSON.stringify(stored[beforeId])===JSON.stringify(initial[beforeId]) &&
  JSON.stringify(stored[laterId])===JSON.stringify(initial[laterId]),'unrelated plans moved');
const originalCommit=JSON.stringify(stored);
check(call().body.replay===true,'idempotent replay failed');
check(JSON.stringify(stored)===originalCommit,'replay changed committed rows');
stored[movingId].start_time='2026-12-08T14:00:00.000Z';
check(call().body.replay===true,'replay after later user edit failed');
check(stored[movingId].start_time==='2026-12-08T14:00:00.000Z',
  'replay undid later user edit');
process.stdout.write('Explicit plan atomic insertion: all regression cases passed\n');
