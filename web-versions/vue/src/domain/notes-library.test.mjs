import test from 'node:test';
import assert from 'node:assert/strict';
import {defaultLibrary,loadLibrary,saveLibrary,addEntry,updateEntry} from './notes-library.mjs';
import {insertBlock,changeText,moveBlock,setCell,setPinned} from './notes.mjs';
test('independent notes, record and plan drafts: create, edit, reorder, table and reload',()=>{
 const storage=new Map(),api={getItem:k=>storage.get(k),setItem:(k,v)=>storage.set(k,v)};
 let list=addEntry(defaultLibrary(),'note','n2');let n=list.at(-1).note;
 n=insertBlock(n,'paragraph',null,'p1');n=changeText(n,'p1','Текст');n=insertBlock(n,'table',null,'t1');n=setCell(n,'t1',0,0,'Расход');n=moveBlock(n,'t1',-1);n=setPinned(n,true);
 list=updateEntry(list,'n2',{...n,title:'Новая заметка'});saveLibrary(api,list);
 const loaded=loadLibrary(api);assert.deepEqual(loaded,list);assert.equal(loaded.at(-1).note.document.blocks[0].table.cells[0][0],'Расход');assert.equal(loaded[1].kind,'record');
});
