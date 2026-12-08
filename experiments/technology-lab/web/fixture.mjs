import {seed} from './core.mjs';
const origin='http://127.0.0.1:8090';const email='lab@example.invalid',password='isolated-test-password-2026';
const request=async(path,body,token,method='POST')=>{const r=await fetch(origin+path,{method,headers:{'Content-Type':'application/json',...(token?{Authorization:token}:{})},body:JSON.stringify(body)});if(!r.ok)throw Error(path+' '+r.status+' '+await r.text());return r.json()};
const auth=await request('/api/collections/_superusers/auth-with-password',{identity:email,password});
await request('/api/collections',{name:'lab_state',type:'base',listRule:'',viewRule:'',createRule:null,updateRule:'',deleteRule:null,fields:[{name:'state',type:'json',maxSize:2000000}]},auth.token);
await request('/api/collections/lab_state/records',{id:'labstate0000001',state:seed()},auth.token);
