<script setup>
import {ref,computed} from 'vue';
import NotesEditor from './screens/NotesEditor.vue';
import {defaultLibrary,loadLibrary,saveLibrary,addEntry,updateEntry} from './domain/notes-library.mjs';
const entries=ref(defaultLibrary()),kind=ref('note'),activeId=ref(null),query=ref(''),status=ref('Локальные демоданные'),blocked=ref(false);
try{entries.value=loadLibrary(localStorage)}catch(e){blocked.value=true;status.value='Ошибка чтения: '+e.message}
const labels={note:'Заметки',record:'Записи',plan:'Планы'};
const active=computed(()=>entries.value.find(e=>e.id===activeId.value));
const visible=computed(()=>entries.value.filter(e=>e.kind===kind.value&&e.note.title.toLocaleLowerCase().includes(query.value.toLocaleLowerCase())).sort((a,b)=>Number(!!b.note.document.meta?.pinned)-Number(!!a.note.document.meta?.pinned)));
function commit(next){entries.value=next;if(blocked.value)return;try{saveLibrary(localStorage,next);status.value='Сохранено на этом устройстве'}catch(e){status.value='Не сохранено: '+e.message}}
function add(){if(blocked.value)return;const next=addEntry(entries.value,kind.value);commit(next);activeId.value=next.at(-1).id;}
function remove(id){if(confirm('Удалить локальный черновик?')){commit(entries.value.filter(e=>e.id!==id));activeId.value=null}}
function selectKind(k){kind.value=k;activeId.value=null;query.value='';}
</script>
<template>
  <main class="shell">
    <header class="lab-header"><div><strong>LIFE OS</strong><small>Vue · локальная тестовая версия</small></div><span class="badge">Без записи в PocketBase</span></header>
    <NotesEditor v-if="active" :key="active.id" :note="active.note" :kind="active.kind" :status="status" @change="commit(updateEntry(entries,active.id,$event))" @close="activeId=null" @remove="remove(active.id)"/>
    <section v-else class="library">
      <nav class="tabs" aria-label="Разделы"><button v-for="(label,k) in labels" :key="k" :class="{selected:k===kind}" @click="selectKind(k)">{{label}}</button></nav>
      <div class="library-head"><h1>{{labels[kind]}}</h1><button class="add" @click="add" :disabled="blocked" aria-label="Создать">+</button></div>
      <input v-model="query" type="search" class="search" placeholder="Поиск" aria-label="Поиск">
      <div class="cards">
        <button v-for="e in visible" :key="e.id" class="note-card" @click="activeId=e.id">
          <strong>{{e.note.title||'Без названия'}}</strong><span>{{e.note.document.blocks.find(b=>b.text)?.text||'Пустая заметка'}}</span>
          <small v-if="e.note.document.meta?.pinned">Закреплено</small>
        </button>
        <p v-if="!visible.length" class="empty">Нет элементов</p>
      </div>
      <footer role="status">{{status}}</footer>
    </section>
  </main>
</template>
<style scoped>
.shell{max-width:760px;margin:auto;padding:16px 24px}.lab-header{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:16px}.lab-header strong{font-size:21px}.lab-header small{display:block;color:var(--dim);font-size:13px;margin-top:3px}.badge{font-size:12px;color:var(--dim);text-align:right}.library{background:var(--paper);border:1px solid #dfe4eb;border-radius:24px;padding:24px;min-height:400px}.tabs{display:flex;gap:20px;border-bottom:1px solid var(--line);overflow:auto}.tabs button{border:0;background:none;color:var(--dim);padding:10px 0;white-space:nowrap}.tabs .selected{color:#111;border-bottom:2px solid #111;font-weight:600}.library-head{display:flex;align-items:center;justify-content:space-between}.library-head h1{font-size:28px;letter-spacing:-.65px}.add{width:44px;height:44px;background:#111;color:#fff;border:0;border-radius:50%;font-size:24px}.search{border:1px solid var(--line);border-radius:12px;background:#f4f6f9;width:100%;padding:11px 12px}.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,210px),1fr));gap:12px;margin:20px 0}.note-card{display:flex;flex-direction:column;align-items:flex-start;text-align:left;gap:8px;min-height:120px;padding:16px;background:#fff;border:1px solid var(--line);border-radius:16px}.note-card:hover{background:#f9fafb}.note-card strong{font-size:17px}.note-card span,.note-card small,.empty,footer{font-size:13px;color:var(--dim)}.note-card span{overflow:hidden;display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical}@media(max-width:600px){.shell{padding:10px}.library{padding:16px}}
</style>
