<script setup>
import {ref,onBeforeUnmount} from 'vue';
import {freshNote,readDraft,writeDraft,changeText,toggleCheck} from '../../../shared/notes.mjs';
const note=ref(freshNote()),status=ref('Локальный черновик'),failed=ref(false);
try{note.value=readDraft(localStorage,'vue')}catch(e){status.value='Не удалось прочитать черновик: '+e.message;failed.value=true}
let timer;
function save(){clearTimeout(timer);if(failed.value)return;try{writeDraft(localStorage,'vue',note.value);status.value='Сохранено на этом устройстве'}catch(e){status.value='Ошибка сохранения: '+e.message}}
function update(n){note.value=n;status.value='Изменения не сохранены';clearTimeout(timer);timer=setTimeout(save,400)}
function change(id,text){try{update(changeText(note.value,id,text))}catch(e){status.value=e.message}}
onBeforeUnmount(save);
</script>
<template>
  <article class="editor">
    <div class="top"><span>Заметка</span><button type="button" @click="save" :disabled="failed">Сохранить</button></div>
    <div class="scroll">
      <input class="title" aria-label="Название заметки" :value="note.title" @input="update({...note,title:$event.target.value})">
      <div class="metadata"><span>Путешествия</span><span>#поездка</span></div>
      <section v-for="block in note.document.blocks" :key="block.id" class="block">
        <input v-if="block.type==='checklist'" type="checkbox" aria-label="Выполнено" :checked="block.checked" @change="update(toggleCheck(note,block.id))">
        <div v-if="['paragraph','heading','checklist'].includes(block.type)" :class="['body',block.type,{checked:block.checked}]" role="textbox" :aria-label="'Текст '+block.id" contenteditable="plaintext-only" @input="change(block.id,$event.currentTarget.innerText)">{{block.text}}</div>
        <span v-else>Неподдерживаемый блок: {{block.type}}</span>
      </section>
    </div>
    <footer role="status">{{status}}</footer>
  </article>
</template>
<style scoped>
.editor{height:min(820px,calc(100dvh - 105px));min-height:320px;display:flex;flex-direction:column;background:var(--paper);border:1px solid #dfe4eb;border-radius:24px;overflow:hidden;box-shadow:0 8px 35px #15243b12}.top{height:56px;display:flex;align-items:center;justify-content:space-between;padding:0 24px;border-bottom:1px solid var(--line);font-size:14px}.top button{border:0;background:#111;color:#fff;border-radius:12px;padding:8px 12px}.scroll{flex:1;min-height:0;overflow:auto;overscroll-behavior:contain;padding:22px 24px;scrollbar-width:thin}.title{font-size:28px;line-height:1.28;font-weight:650;width:100%;border:0;padding:0;background:transparent}.metadata{display:flex;gap:6px;margin:10px 0 24px}.metadata span{background:#f4f6f9;color:var(--dim);font-size:13px;padding:4px 8px;border-radius:6px}.block{display:flex;align-items:flex-start;gap:9px;margin:8px 0}.body{flex:1;min-width:0;white-space:pre-wrap;overflow-wrap:anywhere;line-height:26px;font-size:17px;outline:none}.heading{font-size:22px;font-weight:700}.checked{text-decoration:line-through;color:var(--dim)}.block input{width:19px;height:19px;accent-color:#111;margin:3px 0 0}.editor footer{padding:12px 24px;color:var(--dim);font-size:12px;border-top:1px solid var(--line)}
</style>
