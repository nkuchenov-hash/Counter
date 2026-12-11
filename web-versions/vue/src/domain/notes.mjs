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
  if(!block||!textTypes.includes(block.type)||block.runs?.length||block.bold||block.italic||block.underline||block.color)throw Error('Rich or unsupported block cannot be edited in this prototype');
  return {...note,document:{...note.document,blocks:note.document.blocks.map(b=>b.id===id?{...b,text}:b)}};
}
export function toggleCheck(note,id){
  const b=note.document.blocks.find(b=>b.id===id);
  if(b?.type!=='checklist')throw Error('Not a checklist');
  return {...note,document:{...note.document,blocks:note.document.blocks.map(x=>x.id===id?{...x,checked:!x.checked}:x)}};
}

export const textTypes=['paragraph','heading','checklist','bulletedList','numberedList','quote','callout','codeBlock','collapsible'];
export function isPlainEditable(block){return textTypes.includes(block.type)&&!block.runs?.length&&!block.bold&&!block.italic&&!block.underline&&!block.color;}
export function newDocument(title=''){return {title,document:{format:FORMAT,version:2,meta:{pinned:false},blocks:[]}};}
export function insertBlock(note,type,after=null,id=globalThis.crypto.randomUUID()){
 if(![...textTypes,'divider','table'].includes(type))throw Error('Unsupported new block type');
 if(note.document.blocks.some(b=>b.id===id))throw Error('Duplicate block id');
 const block={id,type,...(type==='divider'||type==='table'?{}:{text:''}),...(type==='checklist'?{checked:false}:{}),...(type==='heading'?{level:2}:{}),...(type==='table'?{table:{cells:[['',''],['','']],hasHeader:true,columnAlignments:[]}}:{})};
 const blocks=[...note.document.blocks];const i=after===null?blocks.length:blocks.findIndex(b=>b.id===after)+1;
 if(after!==null&&i===0)throw Error('Unknown block');
 blocks.splice(i,0,block);return {...note,document:{...note.document,blocks}};
}
export function moveBlock(note,id,direction){
 if(direction!==-1&&direction!==1)throw Error('Invalid direction');
 const blocks=[...note.document.blocks],i=blocks.findIndex(b=>b.id===id),j=i+direction;
 if(i<0)throw Error('Unknown block');if(j<0||j>=blocks.length)return note;
 [blocks[i],blocks[j]]=[blocks[j],blocks[i]];return {...note,document:{...note.document,blocks}};
}
export function removeBlock(note,id){return {...note,document:{...note.document,blocks:note.document.blocks.filter(b=>b.id!==id)}};}
export function setCell(note,id,row,col,text){
 const b=note.document.blocks.find(b=>b.id===id);
 if(b?.type!=='table'||typeof b.table?.cells?.[row]?.[col]!=='string')throw Error('Invalid or rich table cell');
 const cells=b.table.cells.map((r,i)=>i===row?r.map((v,j)=>j===col?text:v):r);
 return {...note,document:{...note.document,blocks:note.document.blocks.map(x=>x.id===id?{...x,table:{...x.table,cells}}:x)}};
}
export function setPinned(note,pinned){return {...note,document:{...note.document,meta:{...note.document.meta,pinned}}};}
