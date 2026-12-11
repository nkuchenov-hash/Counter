// Prototype only; never reads/writes PocketBase or production credentials.
// Vue client owns this implementation; the server wire format is an external contract.
export const FORMAT = 'lifeos_notes_blocks_v2';
export function freshNote(){
  return {title:'Поездка в Петербург',document:{format:FORMAT,version:2,meta:{pinned:false},blocks:[
    {id:'demo-heading',type:'heading',level:1,text:'Подготовка'},
    {id:'demo-body',type:'paragraph',text:'Купить билеты и забронировать жильё.'},
    {id:'demo-check',type:'checklist',text:'Составить маршрут',checked:false}
  ]}};
}
export function readDraft(storage,namespace){
  const raw=storage.getItem('lifeos-parallel-lab-v1:'+namespace);
  if(!raw)return freshNote();
  const value=JSON.parse(raw);
  if(value.document?.format!==FORMAT||value.document?.version!==2||!Array.isArray(value.document.blocks)||typeof value.title!=='string')throw Error('Unsupported draft format');
  return value;
}
export function writeDraft(storage,namespace,note){
  storage.setItem('lifeos-parallel-lab-v1:'+namespace,JSON.stringify(note));
}
export function changeText(note,id,text){
  const block=note.document.blocks.find(b=>b.id===id);
  if(!block||!['paragraph','heading','checklist'].includes(block.type)||block.runs?.length||block.bold||block.italic||block.underline||block.color)throw Error('Rich or unsupported block cannot be edited in this prototype');
  return {...note,document:{...note.document,blocks:note.document.blocks.map(b=>b.id===id?{...b,text}:b)}};
}
export function toggleCheck(note,id){
  const b=note.document.blocks.find(b=>b.id===id);
  if(b?.type!=='checklist')throw Error('Not a checklist');
  return {...note,document:{...note.document,blocks:note.document.blocks.map(x=>x.id===id?{...x,checked:!x.checked}:x)}};
}
