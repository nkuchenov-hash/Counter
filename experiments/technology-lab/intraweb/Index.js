"use strict";
var LifeLab;(function(ns){
class Index extends ns.IndexGen {
 async WhenPageLoaded(){
  try{
   this.core=await import('./core.mjs');this.store=this.core.createStore('intraweb');this.previous=null;this.CategoryEdit.Items.Value=this.core.categories;this.CategoryEdit.RowCount.Value=1;this.applyReferenceClasses();
   this.store.subscribe(()=>this.renderState());this.renderState();await this.store.sync();
   this.interval=setInterval(()=>this.updateClock(),250);document.documentElement.dataset.ready='true';
  }catch(error){console.error(error);document.documentElement.dataset.labError=String(error);}
 }
 renderState(){
   const s=this.store.get();
   if(s!==this.previous){this.TitleEdit.Text.Value=s.title;this.BodyEdit.Text.Value=s.body.split('\n');this.CategoryEdit.Index.Value=this.core.categories.indexOf(s.category);this.previous=s;}
   this.StatusText.Text.Value=this.store.status();
   this.PlanButton.Text.Value=s.planDone?'Выполнено':'Выполнить';this.TimerButton.Text.Value=s.startedAt===null?'Начать':'Остановить';this.updateClock();
 }
 updateClock(){this.ClockText.Text.Value=this.core.formatTime(this.core.elapsed(this.store.get()));}
 applyReferenceClasses(){
  const cls=(id,name)=>document.getElementById(id).classList.add(...name.split(' '));
  cls('Lab','lab-main');cls('HeaderRow','lab-header');cls('Header','lab-title');cls('Edition','meta');
  for(const id of ['NotePanel','TimerPanel','PlanPanel','TimelinePanel'])cls(id,'panel');
  for(const id of ['NoteHeading','TimerHeading','PlanHeading','TimelineHeading'])cls(id,'lab-heading');
  for(const id of ['TitleLabel','BodyLabel','CategoryLabel'])cls(id,'lab-label');
  for(const id of ['SaveRow','TimerRow','PlanRow'])cls(id,'row');
  cls('StatusText','meta');cls('ClockText','clock');cls('TimerCategory','tag');cls('SaveButton','primary');cls('TimerButton','primary');cls('Timeline','list');
  for(let i=0;i<100;i++)cls('Entry'+i,'entry');
 }
 WhenSaveButtonClicked(){this.store.dispatch({type:'save',title:this.TitleEdit.Text.Value,body:this.BodyEdit.Text.Value.join('\n'),category:this.CategoryEdit.Text.Value});}
 WhenTimerButtonClicked(){this.store.dispatch({type:'timer'});}
 WhenPlanButtonClicked(){this.store.dispatch({type:'plan'});}
 WhenSyncButtonClicked(){void this.store.sync();}
}
ns.Index=Index;
})(LifeLab||(LifeLab={}));
