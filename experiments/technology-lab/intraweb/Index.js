"use strict";
var LifeLab;(function(ns){
class Index extends ns.IndexGen {
 async WhenPageLoaded(){
  try{
   this.core=await import('./core.mjs');this.store=this.core.createStore('intraweb');this.previous=null;this.category='Спорт';
   this.store.subscribe(()=>this.renderState());this.renderState();await this.store.sync();
   this.interval=setInterval(()=>this.updateClock(),250);document.documentElement.dataset.ready='true';
  }catch(error){console.error(error);document.documentElement.dataset.labError=String(error);}
 }
 renderState(){
   const s=this.store.get();
   if(s!==this.previous){this.TitleEdit.Text.Value=s.title;this.BodyEdit.Text.Value=s.body.split('\n');this.category=s.category;this.previous=s;}
   this.CategoryText.Text.Value=this.category;this.StatusText.Text.Value=this.store.status();
   this.PlanButton.Text.Value=s.planDone?'Выполнено':'Выполнить';this.TimerButton.Text.Value=s.startedAt===null?'Начать':'Остановить';this.updateClock();
 }
 updateClock(){this.ClockText.Text.Value=this.core.formatTime(this.core.elapsed(this.store.get()));}
 choose(category){this.category=category;this.CategoryText.Text.Value=category;}
 WhenSportButtonClicked(){this.choose('Спорт');}
 WhenWorkButtonClicked(){this.choose('Работа');}
 WhenRestButtonClicked(){this.choose('Отдых');}
 WhenSaveButtonClicked(){this.store.dispatch({type:'save',title:this.TitleEdit.Text.Value,body:this.BodyEdit.Text.Value.join('\n'),category:this.category});}
 WhenTimerButtonClicked(){this.store.dispatch({type:'timer'});}
 WhenPlanButtonClicked(){this.store.dispatch({type:'plan'});}
 WhenSyncButtonClicked(){void this.store.sync();}
}
ns.Index=Index;
})(LifeLab||(LifeLab={}));
