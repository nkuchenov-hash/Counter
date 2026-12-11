import test from 'node:test';
import assert from 'node:assert/strict';
import {freshNote,changeText,toggleCheck,readDraft,writeDraft} from './notes.mjs';
test('same data contract; stable ids and unrelated blocks preserved',()=>{
 const original=freshNote(); const changed=changeText(original,'demo-body','Новый текст');
 assert.equal(changed.document.blocks[1].text,'Новый текст');
 assert.equal(original.document.blocks[1].text,'Купить билеты и забронировать жильё.');
 assert.deepEqual(changed.document.blocks[2],original.document.blocks[2]);
 assert.equal(toggleCheck(changed,'demo-check').document.blocks[2].checked,true);
});
test('isolated local drafts and reload',()=>{
 const data=new Map(),storage={getItem:k=>data.get(k),setItem:(k,v)=>data.set(k,v)};
 const note=changeText(freshNote(),'demo-body','Vue test');
 writeDraft(storage,'vue',note);assert.deepEqual(readDraft(storage,'vue'),note);
 assert.deepEqual(readDraft(storage,'intraweb'),freshNote());
});
test('unsupported rich block cannot be silently flattened',()=>{
 const n=freshNote();n.document.blocks[1].runs=[{text:'rich',marks:{bold:true}}];
 assert.throws(()=>changeText(n,'demo-body','text'));
});
