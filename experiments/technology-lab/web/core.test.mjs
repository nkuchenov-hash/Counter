import test from 'node:test';import assert from 'node:assert/strict';import {seed,change,elapsed,timeline,formatTime,localAdapter,backend} from './core.mjs';
test('timer stops correctly',()=>{let s=change(seed(),{type:'timer'},1000);assert.equal(elapsed(s,4200),3);s=change(s,{type:'timer'},4200);assert.equal(s.elapsed,3);assert.equal(s.startedAt,null);assert.equal(formatTime(s.elapsed),'00:00:03')});
test('note + plan independent',()=>{let s=change(seed(),{type:'save',title:'A',body:'B',category:'Работа'});s=change(s,{type:'plan'});assert.equal(s.title,'A');assert.equal(s.planDone,true);assert.equal(s.version,2);assert.equal(timeline.length,10000)});
test('persistence',()=>{const m=new Map(),storage={getItem:k=>m.get(k),setItem:(k,v)=>m.set(k,v)};const a=localAdapter('x',storage);a.save(change(seed(),{type:'plan'}));assert.equal(a.load().planDone,true)});
test('production endpoint prohibited',()=>assert.throws(()=>backend('https://example.com')));
