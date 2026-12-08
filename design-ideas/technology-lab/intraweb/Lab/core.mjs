export const seed=()=>({title:'Тренировка в зале',body:'Сегодня увеличил рабочий вес.',category:'Спорт',planDone:false,startedAt:null,elapsed:0,version:0});
export const categories=['Спорт','Работа','Отдых'];
export const timeline=Array.from({length:10000},(_,i)=>({id:i,title:categories[i%3],minutes:15+i%46}));
export const formatTime=s=>[Math.floor(s/3600),Math.floor(s/60)%60,s%60].map(n=>String(n).padStart(2,'0')).join(':');
export const elapsed=(s,now=Date.now())=>s.elapsed+(s.startedAt==null?0:Math.max(0,Math.floor((now-s.startedAt)/1000)));
export function change(s,action,now=Date.now()){
 let n={...s};
 if(action.type==='save'){n.title=action.title;n.body=action.body;n.category=action.category;}
 else if(action.type==='plan'){n.planDone=!s.planDone;}
 else if(action.type==='timer'){if(s.startedAt==null){n.startedAt=now;}else{n.elapsed=elapsed(s,now);n.startedAt=null;}}
 else throw Error('unknown action');
 return {...n,version:s.version+1};
}
export function localAdapter(key,storage=localStorage){return {load:()=>{try{return {...seed(),...JSON.parse(storage.getItem(key)||'{}')}}catch{return seed()}},save:s=>storage.setItem(key,JSON.stringify(s))};}
export function backend(endpoint,fetcher=fetch){const root=new URL(endpoint);if(!['localhost','127.0.0.1'].includes(root.hostname))throw Error('Only isolated local PocketBase allowed');const url=root.origin+'/api/collections/lab_state/records/labstate0000001';return {async load(){const r=await fetcher(url);if(!r.ok)throw Error('Read '+r.status);return (await r.json()).state;},async save(s){const r=await fetcher(url,{method:'PATCH',headers:{'Content-Type':'application/json'},body:JSON.stringify({state:s})});if(!r.ok)throw Error('Write '+r.status);return (await r.json()).state;}}}
export function createStore(name,storage=localStorage,search=location.search){
 const local=localAdapter('life-lab-'+name,storage);const param=new URLSearchParams(search).get('api');const remote=param?backend(param):null;let state=local.load(),status=remote?'Подключение':'Локально',dirty=storage.getItem('life-lab-dirty-'+name)==='1',listeners=new Set(),tail=Promise.resolve();
 const notify=()=>listeners.forEach(f=>f()); const setDirty=x=>{dirty=x;storage.setItem('life-lab-dirty-'+name,x?'1':'0')};
 const sync=()=>{if(!remote)return Promise.resolve();const pending={...state};tail=tail.catch(()=>{}).then(async()=>{try{if(dirty){await remote.save(pending);if(state.version===pending.version)setDirty(false);}else{state={...seed(),...await remote.load()};local.save(state);}status='Синхронизировано';}catch{status='Офлайн · изменения локально';}notify();});return tail;};
 return {get:()=>state,status:()=>status,subscribe(f){listeners.add(f);return()=>listeners.delete(f)},dispatch(action){state=change(state,action);local.save(state);if(remote){setDirty(true);status='Сохранение';}notify();void sync();},sync};
}
