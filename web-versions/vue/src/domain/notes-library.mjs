import {freshNote,newDocument} from './notes.mjs';
const key='lifeos-vue-library-v1';
export function defaultLibrary(){
 return [{id:'demo-note',kind:'note',note:freshNote()},{id:'demo-record',kind:'record',note:newDocument('Тренировка в зале')},{id:'demo-plan',kind:'plan',note:newDocument('Тренировка в зале')}];
}
export function loadLibrary(storage){
 const raw=storage.getItem(key);if(!raw)return defaultLibrary();
 const list=JSON.parse(raw);
 if(!Array.isArray(list)||list.some(x=>!['note','record','plan'].includes(x.kind)||typeof x.id!=='string'||x.note?.document?.format!=='lifeos_notes_blocks_v2'||!Array.isArray(x.note.document.blocks)))throw Error('Unsupported library');
 return list;
}
export function saveLibrary(storage,list){storage.setItem(key,JSON.stringify(list));}
export function addEntry(list,kind,id=globalThis.crypto.randomUUID()){
 if(!['note','record','plan'].includes(kind)||list.some(e=>e.id===id))throw Error('Invalid new entry');
 return [...list,{id,kind,note:newDocument()}];
}
export function updateEntry(list,id,note){
 if(!list.some(e=>e.id===id))throw Error('Unknown entry');
 return list.map(e=>e.id===id?{...e,note}:e);
}
