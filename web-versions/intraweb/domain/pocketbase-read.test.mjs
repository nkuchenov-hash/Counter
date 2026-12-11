import test from 'node:test';
import assert from 'node:assert/strict';
import {createPocketBaseReader} from './pocketbase-read.mjs';
const owner='profile00000001',id='plan00000000001';
const session={id:owner,token:'synthetic-test-token'};
const row={id,user_id:owner,title:'Заметка',notes_delta:{format:'lifeos_notes_blocks_v2',version:2,meta:{pinned:true},blocks:[{id:'p1',type:'paragraph',text:'Текст',runs:[{text:'Текст',marks:{bold:true}}]},{id:'u1',type:'futureBlock',unknown:{data:[1,2,3]}}]},notes_plain:'Текст'};

test('IW reads exact owned record wire payload, including unknown fields',async()=>{
 const reader=createPocketBaseReader('https://test.example',session,async(url,options)=>{
  assert.equal(url,'https://test.example/api/collections/records/records/'+id);
  assert.equal(options.method,'GET');assert.equal(options.headers.Authorization,session.token);
  return {ok:true,json:async()=>structuredClone(row)};
 });
 assert.deepEqual(await reader.get('records',id),row);
});
test('IW denies mismatched owner and invalid IDs; HTTP failures surface',async()=>{
 const reader=createPocketBaseReader('https://test.example',session,async()=>({ok:true,json:async()=>({...row,user_id:'different000001'})}));
 await assert.rejects(reader.get('plans',id),/Owner/);
 await assert.rejects(reader.get('plans','business-uuid'),/system id/);
 const expired=createPocketBaseReader('https://test.example',session,async()=>({ok:false,status:401}));
 await assert.rejects(expired.get('plans',id),/401/);
 assert.throws(()=>createPocketBaseReader('https://test.example',{id:owner,token:''}),/Authenticated/);
});
