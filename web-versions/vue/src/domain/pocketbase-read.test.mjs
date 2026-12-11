import test from 'node:test';
import assert from 'node:assert/strict';
import {PocketBaseRead} from './pocketbase-read.mjs';
const owner='profile00000001',id='plan00000000001';
const session={id:owner,token:'synthetic-test-token'};
const row={id,user_id:owner,title:'Заметка',notes_delta:{format:'lifeos_notes_blocks_v2',version:2,meta:{pinned:true},blocks:[{id:'p1',type:'paragraph',text:'Текст',runs:[{text:'Текст',marks:{bold:true}}]},{id:'u1',type:'futureBlock',unknown:{data:[1,2,3]}}]},notes_plain:'Текст'};

test('reads owned row from existing PocketBase endpoint without altering rich or unknown data',async()=>{
 const client=new PocketBaseRead({baseUrl:'https://test.example',session,fetcher:async(url,options)=>{
  assert.equal(url,'https://test.example/api/collections/plans/records/'+id);
  assert.equal(options.method,'GET');assert.equal(options.headers.Authorization,session.token);
  return {ok:true,json:async()=>structuredClone(row)};
 }});
 assert.deepEqual(await client.row('plans',id),row);
});
test('rejects foreign row, business UUID, and invalid auth',async()=>{
 const client=new PocketBaseRead({baseUrl:'https://test.example',session,fetcher:async()=>({ok:true,json:async()=>({...row,user_id:'different000001'})})});
 await assert.rejects(client.row('plans',id),/Owner/);
 await assert.rejects(client.row('plans','business-uuid'),/system id/);
 assert.throws(()=>new PocketBaseRead({baseUrl:'https://test.example',session:{id:owner,token:''}}),/Authenticated/);
});
