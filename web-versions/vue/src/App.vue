<script setup>
import NotesEditor from './screens/NotesEditor.vue';
</script>
<template>
  <main class="shell">
    <header class="lab-header"><div><strong>LIFE OS</strong><small>Vue · независимая тестовая версия</small></div><span class="badge">Локальные демоданные</span></header>
    <NotesEditor/>
  </main>
</template>
<style scoped>
.shell{max-width:760px;margin:auto;padding:16px 24px}.lab-header{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:16px}.lab-header strong{font-size:21px}.lab-header small{display:block;color:var(--dim);font-size:13px;margin-top:3px}.badge{font-size:12px;color:var(--dim);text-align:right}@media(max-width:600px){.shell{padding:10px}}
</style>
