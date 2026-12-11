<script setup>
import {ref,nextTick} from 'vue';
import {changeText,toggleCheck,insertBlock,moveBlock,removeBlock,setCell,setPinned,isPlainEditable,textTypes} from '../domain/notes.mjs';
const props=defineProps({note:{type:Object,required:true},kind:String,status:String});
const emit=defineEmits(['change','close','remove']);
const selection=ref(null),menu=ref(false),error=ref('');
const label={note:'Заметка',record:'Заметка записи',plan:'Заметка плана'};
const types=[['paragraph','Текст'],['heading','Заголовок'],['checklist','Чек-лист'],['bulletedList','Маркированный список'],['numberedList','Нумерованный список'],['quote','Цитата'],['divider','Разделитель'],['table','Таблица'],['codeBlock','Код']];
function run(fn){try{emit('change',fn());error.value=''}catch(e){error.value=e.message}}
function text(id,e){if(e.isComposing)return;run(()=>changeText(props.note,id,e.target.value))}
function add(type){
 const id=crypto.randomUUID();run(()=>insertBlock(props.note,type,selection.value,id));selection.value=id;menu.value=false;
 nextTick(()=>document.querySelector('[data-block-id="'+id+'"] textarea')?.focus());
}
function deleteSelected(){if(selection.value&&window.confirm('Удалить блок?')){run(()=>removeBlock(props.note,selection.value));selection.value=null;}}
function resize(e){e.target.style.height='auto';e.target.style.height=e.target.scrollHeight+'px';}
const vAutoHeight={mounted(el){el.style.height='auto';el.style.height=el.scrollHeight+'px'},updated(el){if(document.activeElement!==el){el.style.height='auto';el.style.height=el.scrollHeight+'px'}}};
</script>
<template>
  <article class="editor">
    <div class="nav"><div class="actions"><button aria-label="Закрепить" :aria-pressed="!!note.document.meta?.pinned" @click="run(()=>setPinned(note,!note.document.meta?.pinned))"><svg viewBox="0 0 24 24"><path d="M16 3 21 8l-4 1-3 5v3l-7-7h3l5-3 1-4ZM10 14l-6 6"/></svg></button><button aria-label="Удалить" @click="$emit('remove')">···</button></div><button aria-label="Закрыть" @click="$emit('close')"><svg viewBox="0 0 24 24"><path d="m6 6 12 12M18 6 6 18"/></svg></button></div>
    <div class="scroll"><article class="doc">
      <div v-if="kind!=='note'" class="context">{{label[kind]}}</div>
      <input class="title" placeholder="Название" aria-label="Название" :value="note.title" @input="$emit('change',{...note,title:$event.target.value})">
      <div v-if="note.title==='Поездка в Петербург'" class="metadata"><span>Путешествия</span><span>#поездка</span></div>
      <section v-for="(block,index) in note.document.blocks" :key="block.id" :data-block-id="block.id" :class="['block',block.type,{active:selection===block.id}]" @focusin="selection=block.id">
        <input v-if="block.type==='checklist'" type="checkbox" aria-label="Выполнено" :checked="block.checked" @change="run(()=>toggleCheck(note,block.id))">
        <span v-if="block.type==='bulletedList'" class="marker">•</span><span v-if="block.type==='numberedList'" class="marker">{{index+1}}.</span>
        <textarea v-if="isPlainEditable(block)" v-auto-height rows="1" :class="['body',{checked:block.checked}]" :aria-label="'Текст '+block.id" :value="block.text" placeholder="Начните писать…" @input="text(block.id,$event);resize($event)" @compositionend="text(block.id,$event);resize($event)"/>
        <div v-else-if="textTypes.includes(block.type)" class="body rich-readonly" :aria-label="'Форматированный блок '+block.id">{{block.runs?.map(r=>r.text).join('')||block.text}}<small>Форматированный блок пока только для чтения</small></div>
        <hr v-else-if="block.type==='divider'">
        <div v-else-if="block.type==='table'" class="table-wrap"><table><tbody><tr v-for="(row,r) in block.table?.cells||[]" :key="r"><td v-for="(cell,c) in row" :key="c"><input v-if="typeof cell==='string'" :aria-label="'Ячейка '+(r+1)+' '+(c+1)" :value="cell" @input="run(()=>setCell(note,block.id,r,c,$event.target.value))"><span v-else>Сложная ячейка</span></td></tr></tbody></table></div>
        <div v-else class="body rich-readonly">Блок {{block.type}} сохранён без изменений</div>
      </section>
      <button v-if="!note.document.blocks.length" class="empty" @click="add('paragraph')">Начните писать…</button>
    </article></div>
    <div class="dock"><div v-if="menu" class="menu"><button v-for="[type,title] in types" :key="type" @click="add(type)">{{title}}</button></div>
      <div class="toolbar"><button @click="menu=!menu" aria-label="Добавить блок">+</button><button @click="add('heading')" aria-label="Заголовок">H</button><button @click="add('checklist')" aria-label="Чек-лист">☑</button><button @click="add('table')" aria-label="Таблица">▦</button><button :disabled="!selection" @click="run(()=>moveBlock(note,selection,-1))" aria-label="Выше">↑</button><button :disabled="!selection" @click="run(()=>moveBlock(note,selection,1))" aria-label="Ниже">↓</button><button :disabled="!selection" @click="deleteSelected" aria-label="Удалить блок">×</button></div>
    </div>
    <footer role="status">{{error||status}}</footer>
  </article>
</template>
<style scoped>
.editor{position:relative;height:min(850px,calc(100dvh - 105px));min-height:320px;display:flex;flex-direction:column;background:#fff;border:1px solid #dfe4eb;border-radius:24px;overflow:hidden;box-shadow:0 8px 35px #15243b12}.nav{height:47px;flex:none;display:flex;align-items:center;justify-content:space-between;padding:0 24px;gap:7px}.actions{display:flex;gap:2px}.nav button{display:grid;place-items:center;width:34px;height:34px;border-radius:10px;border:0;background:none;font-size:21px}.nav svg{width:22px;height:22px;fill:none;stroke:currentColor;stroke-width:1.75;stroke-linecap:round;stroke-linejoin:round}.nav button[aria-pressed=true]{background:#e5e7eb}.scroll{position:relative;flex:1;min-height:0;overflow:auto;overscroll-behavior:contain;scrollbar-width:thin;scrollbar-color:#b9c1cd60 transparent}.doc{max-width:740px;margin:auto;padding:10px 24px 120px;font-size:17px;line-height:26px;overflow-wrap:anywhere}.title{font-size:28px;line-height:1.22;letter-spacing:-.65px;font-weight:700;width:100%;border:0;padding:0;margin:0 0 10px;background:transparent}.context{font-size:13px;color:var(--dim);margin-bottom:8px}.metadata{display:flex;gap:6px;margin:0 0 20px}.metadata span{background:#f4f6f9;color:var(--dim);font-size:13px;padding:4px 8px;border-radius:6px;line-height:18px}.block{display:flex;align-items:flex-start;gap:9px;margin:0 0 8px;position:relative}.block.active:focus-within::before{content:'';position:absolute;left:-14px;top:3px;width:2px;height:20px;background:#1116;border-radius:2px}.body{display:block;flex:1;min-width:0;width:100%;border:0;resize:none;background:transparent;white-space:pre-wrap;overflow-wrap:anywhere;line-height:26px;font-size:17px;outline:none;padding:0;color:inherit}.body:focus-visible{outline:none}.heading{margin-top:18px}.heading .body{font-size:22px;font-weight:700;line-height:1.25}.checked{text-decoration:line-through;color:var(--dim)}.block input[type=checkbox]{width:19px;height:19px;accent-color:#111;margin:3px 0 0}.quote .body,.callout .body{background:#f4f6f9;border:1px solid var(--line);border-radius:10px;padding:10px 12px;font-style:italic}.codeBlock .body{font-family:monospace;background:#f4f6f9;padding:10px}.marker{flex:none}.block hr{border:0;border-top:1px solid var(--line);width:100%;margin:16px 0}.table-wrap{overflow:auto;width:100%;margin:16px 0}.table-wrap table{border-collapse:collapse;width:100%;font-size:13px}.table-wrap td{border:1px solid var(--line);padding:7px 8px}.table-wrap input{width:100%;min-width:40px;border:0;background:none}.rich-readonly small{display:block;color:var(--dim);font-size:12px}.empty{color:var(--dim);border:0;background:none;padding:0}.dock{position:absolute;bottom:40px;left:0;right:0;padding:30px 12px 8px;background:linear-gradient(transparent,#fff 75%);pointer-events:none}.toolbar,.menu{pointer-events:auto;background:#fff;border:1px solid var(--line);border-radius:24px;box-shadow:0 3px 12px #1118270a;max-width:390px;margin:auto;padding:4px 8px;display:flex;align-items:center;justify-content:space-between;gap:2px}.toolbar button{height:36px;min-width:32px;flex:1;border:0;background:transparent;border-radius:9px;font-size:20px;transition:transform .13s}.toolbar button:active{transform:scale(.92)}.toolbar button:disabled{opacity:.3}.menu{border-radius:15px;flex-wrap:wrap;margin-bottom:8px}.menu button{background:#f4f6f9;border:0;border-radius:8px;padding:8px}.editor footer{padding:12px 24px;color:var(--dim);font-size:12px;border-top:1px solid var(--line);flex:none}
</style>
