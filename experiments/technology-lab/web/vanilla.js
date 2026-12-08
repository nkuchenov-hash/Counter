import {createStore} from './core.mjs';import {skeleton,clockText,ready} from './view.js';
const store=createStore('vanilla');document.querySelector('#app').innerHTML=skeleton('HTML / CSS / JS');
const $=id=>document.getElementById(id);let previous=null;
function render(){const s=store.get();if(previous!==s){$('title').value=s.title;$('body').value=s.body;$('category').value=s.category;previous=s;}$('status').textContent=store.status();$('plan').textContent=s.planDone?'Выполнено':'Выполнить';$('timer').textContent=s.startedAt===null?'Начать':'Остановить';$('clock').textContent=clockText(s);}
$('save').onclick=()=>store.dispatch({type:'save',title:$('title').value,body:$('body').value,category:$('category').value});$('timer').onclick=()=>store.dispatch({type:'timer'});$('plan').onclick=()=>store.dispatch({type:'plan'});$('sync').onclick=()=>store.sync();store.subscribe(render);render();setInterval(()=>{$('clock').textContent=clockText(store.get())},250);void store.sync().then(ready);
