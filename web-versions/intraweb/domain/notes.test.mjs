import test from 'node:test';
import assert from 'node:assert/strict';
import {freshNote,changeText,toggleCheck,readDraft,writeDraft} from './notes.mjs';
test('IW independent draft model preserves stable block identities',()=>{
 const n=freshNote(),e=changeText(n,'demo-body','Текст IW');
 assert.equal(e.document.blocks[1].text,'Текст IW');
 assert.notEqual(n.document.blocks[1].text,e.document.blocks[1].text);
 assert.deepEqual(e.document.blocks[0],n.document.blocks[0]);
 assert.equal(toggleCheck(e,'demo-check').document.blocks[2].checked,true);
});
test('IW local persistence',()=>{
 const data=new Map(),storage={getItem:k=>data.get(k),setItem:(k,v)=>data.set(k,v)};
 const n=changeText(freshNote(),'demo-body','Локальный черновик');
 writeDraft(storage,'intraweb',n);assert.deepEqual(readDraft(storage,'intraweb'),n);
});
test('IW rejects loss of rich formatting',()=>{
 const n=freshNote();n.document.blocks[1].runs=[{text:'rich',marks:{bold:true}}];
 assert.throws(()=>changeText(n,'demo-body','text'));
});
