// IntraWeb's independent domain implementation.
// No imports from Vue, Flutter or a shared client runtime.
const prefix='lifeos-iw17-prototype:';
export function freshNote(){
  return {
    title:'Поездка в Петербург',
    document:{format:'lifeos_notes_blocks_v2',version:2,meta:{pinned:false},blocks:[
      {id:'demo-heading',type:'heading',level:1,text:'Подготовка'},
      {id:'demo-body',type:'paragraph',text:'Купить билеты и забронировать жильё.'},
      {id:'demo-check',type:'checklist',text:'Составить маршрут',checked:false}
    ]}
  };
}
export function readDraft(storage,namespace){
  const raw=storage.getItem(prefix+namespace);
  if(raw===null||raw===undefined)return freshNote();
  const result=JSON.parse(raw);
  if(typeof result.title!=='string'||result.document?.format!=='lifeos_notes_blocks_v2'||result.document?.version!==2||!Array.isArray(result.document?.blocks))throw new Error('Unsupported draft format');
  return result;
}
export function writeDraft(storage,namespace,note){
  storage.setItem(prefix+namespace,JSON.stringify(note));
}
function block(note,id){
  const result=note.document.blocks.find(b=>b.id===id);
  if(!result)throw new Error('Unknown block');
  return result;
}
export function changeText(note,id,text){
  const original=block(note,id);
  if(!['paragraph','heading','checklist'].includes(original.type)||original.runs?.length||original.bold||original.italic||original.underline||original.color)throw new Error('Rich or unsupported block cannot be edited in this prototype');
  const draft=structuredClone(note);
  block(draft,id).text=text;
  return draft;
}
export function toggleCheck(note,id){
  if(block(note,id).type!=='checklist')throw new Error('Not a checklist');
  const draft=structuredClone(note);
  const target=block(draft,id);
  target.checked=!target.checked;
  return draft;
}
