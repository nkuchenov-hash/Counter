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
      assert.match(filter,/parent_id = (?:''|\{:parent\})/);
      assert.ok(limit <= 32);
      return rows.filter(r=>r.values.user_id===p.uid && r.values.parent_id === (p.parent || '') &&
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

// Optional real PocketBase integration suite, using a disposable local database.
// This never reads the production database, account, credentials or provider.
if (process.env.LIFEOS_PB_TEST_BINARY) {
  const os = require('node:os');
  const path = require('node:path');
  const {spawn,execFileSync} = require('node:child_process');
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),'lifeos-pb-timeline-'));
  const binary = path.resolve(process.env.LIFEOS_PB_TEST_BINARY);
  const hooks = path.join(dir,'pb_hooks');
  const migrations = path.join(dir,'pb_migrations');
  fs.mkdirSync(hooks); fs.mkdirSync(migrations);
  for(const name of ['records.interval_sanitize.pb.js','records.interval_sanitize_helpers.js']) {
    fs.copyFileSync(path.join('pb_hooks',name),path.join(hooks,name));
  }
  fs.writeFileSync(path.join(migrations,'1700000000_fixture.js'),`migrate(function(app) {
    var profiles = new Collection({name:"profiles",type:"auth",createRule:""});
    app.save(profiles);
    var records = new Collection({name:"records",type:"base"});
    records.fields.add(new RelationField({name:"user_id",collectionId:profiles.id,maxSelect:1,required:true}));
    for(var name of ["title","record_id","status"]) records.fields.add(new TextField({name:name,required:true}));
    records.fields.add(new DateField({name:"start_time",required:true}));
    records.fields.add(new DateField({name:"end_time"}));
    for(var name of ["external_source","external_id","external_kind","sleep_source"]) records.fields.add(new TextField({name:name}));
    records.listRule="user_id = @request.auth.id";
    records.viewRule="user_id = @request.auth.id";
    records.createRule="@request.auth.id != '' && user_id = @request.auth.id";
    records.updateRule="user_id = @request.auth.id";
    records.deleteRule="user_id = @request.auth.id";
    records.addIndex("idx_fixture_owner_time",false,"user_id,start_time,end_time","");
    app.save(records);
    records.fields.add(new RelationField({name:"parent_id",collectionId:records.id,maxSelect:1}));
    app.save(records);
  },function(app){});`);
  fs.writeFileSync(path.join(hooks,'fixture.pb.js'),`routerAdd("POST","/api/fixture/sleep",function(e){
    if(!e.auth) return e.json(401,{});
    var b=e.requestInfo().body;
    var r=new Record(e.app.findCollectionByNameOrId("records"));
    for (var k of ["title","record_id","start_time","end_time","status","external_source","external_id","external_kind","sleep_source"]) r.set(k,b[k]);
    r.set("user_id",e.auth.id);
    require(__hooks+"/records.interval_sanitize_helpers.js").saveAuthorizedSleepInterval(e.app,r);
    return e.json(200,{id:r.id});
  });`);
  const args=['--dir='+path.join(dir,'pb_data'),'--hooksDir='+hooks,'--migrationsDir='+migrations];
  let server;
  const run = async () => {
    execFileSync(binary,['migrate','up',...args],{stdio:'inherit',timeout:30000});
    const port=18091;
    server=spawn(binary,['serve','--http=127.0.0.1:'+port,...args],{stdio:['ignore','inherit','inherit']});
    const base='http://127.0.0.1:'+port;
    let token='';
    const req=async(method,url,body) => {
      const r=await fetch(base+url,{method,headers:{'Content-Type':'application/json',...(token?{Authorization:token}:{})},body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(8000)});
      return {code:r.status,body:await r.json()};
    };
    for(let i=0;i<80;i++) {try {if((await req('GET','/api/health')).code===200)break;}catch(_){} await new Promise(r=>setTimeout(r,150));}
    const api='/api/collections/records/records';
    const pw='Fixture-only-password-123!';
    const user=await req('POST','/api/collections/profiles/records',{email:'fixture@example.test',password:pw,passwordConfirm:pw});
    assert.equal(user.code,200,JSON.stringify(user));
    const login=await req('POST','/api/collections/profiles/auth-with-password',{identity:'fixture@example.test',password:pw});
    assert.equal(login.code,200,JSON.stringify(login));token=login.body.token;
    const iso=t=>'2026-11-29T'+t+':00.000Z';
    const record=(id,start,end,more={})=>({user_id:user.body.id,record_id:id,title:id,start_time:iso(start),end_time:end?iso(end):'',status:end?'completed':'running',...more});
    const create=async data=>{const r=await req('POST',api,data);assert.equal(r.code,200,JSON.stringify(r));return r.body;};
    const get=async id=>{const r=await req('GET',api+'/'+id);assert.equal(r.code,200,JSON.stringify(r));return r.body;};
    const endIs=(r,t)=>assert.equal(Date.parse(r.end_time),Date.parse(iso(t)));
    const a=await create(record('A','06:18',null));
    const bad=await req('POST',api,record('bad','07:00',null,{title:''}));
    assert.ok(bad.code>=400,JSON.stringify(bad));assert.equal((await get(a.id)).end_time,'');
    const b=await create(record('B','07:36',null));endIs(await get(a.id),'07:36');
    const child=await create(record('child','07:40',null,{parent_id:b.id}));
    const c=await create(record('C','08:14',null));endIs(await get(b.id),'08:14');endIs(await get(child.id),'08:14');
    const invalid=await req('PATCH',api+'/'+a.id,{end_time:iso('08:00'),status:'stopped'});
    assert.ok(invalid.code>=400,JSON.stringify(invalid));endIs(await get(a.id),'07:36');
    const stopBody={id:c.id,business_id:'C',effective_end:iso('09:00'),expected_start:iso('08:14')};
    const stop=await req('POST','/api/records/stop',stopBody);assert.equal(stop.code,200,JSON.stringify(stop));
    assert.equal((await req('POST','/api/records/stop',stopBody)).code,200);
    assert.equal((await req('POST','/api/records/stop',{...stopBody,effective_end:iso('09:01')})).code,409);
    endIs(await get(c.id),'09:00');
    const film=await create(record('film','20:00',null));
    const sleep=await req('POST','/api/fixture/sleep',record('sleep','22:40','23:59',{title:'Сон',external_source:'xiaomi',external_id:'night-1',external_kind:'sleep',sleep_source:'xiaomi'}));
    assert.equal(sleep.code,200,JSON.stringify(sleep));endIs(await get(film.id),'22:40');endIs(await get(sleep.body.id),'23:59');
    assert.equal((await req('POST','/api/records/stop',{id:film.id,business_id:'film',effective_end:iso('23:30'),expected_start:iso('20:00')})).code,409);
    endIs(await get(film.id),'22:40');
    const invalidChild=await req('POST',api,record('outside','07:59','08:20',{parent_id:b.id}));assert.ok(invalidChild.code>=400);
    const list=await req('GET',api+'?perPage=100&sort=start_time');
    assert.equal(list.code,200);
    const primaries=list.body.items.filter(x=>!x.parent_id);
    for(let i=1;i<primaries.length;i++)assert.ok(Date.parse(primaries[i-1].end_time)<=Date.parse(primaries[i].start_time));
    console.log('REAL PocketBase: authenticated handoff, rollback, nested stop, historical conflict and Xiaomi factual boundary verified');
  };
  run().catch(error=>{console.error(error);process.exitCode=1;}).finally(()=>{if(server)server.kill();fs.rmSync(dir,{recursive:true,force:true});});
}
