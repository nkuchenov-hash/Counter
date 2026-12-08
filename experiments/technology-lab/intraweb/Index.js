var LifeLab;
(function(ns){
class Index extends ns.IndexGen{
 WhenPageLoaded(){this.initializeLab();}
 Page_AfterLoad(){this.initializeLab();}
 initializeLab(){
  if(this.initializedLab)return;this.initializedLab=true;
  const initial={title:'Тренировка в зале',body:'Сегодня увеличил рабочий вес.',startedAt:null,elapsed:0,planDone:false};
  this.state={...initial,...JSON.parse(localStorage.getItem('life-iw17')||'{}')};
  this.TitleEdit.Text.Value=this.state.title;this.BodyEdit.Lines.Value = String(this.state.body).split('\n');
  this.refresh();this.interval=setInterval(()=>this.refresh(),250);
  document.documentElement.dataset.ready='true';
 }
 save(){localStorage.setItem('life-iw17',JSON.stringify(this.state));this.StatusText.Text.Value='Сохранено локально';}
 refresh(){let s=this.state;let t=s.elapsed+(s.startedAt===null?0:Math.max(0,Math.floor((Date.now()-s.startedAt)/1000)));this.ClockText.Text.Value=[Math.floor(t/3600),Math.floor(t/60)%60,t%60].map(x=>String(x).padStart(2,'0')).join(':');this.PlanText.Text.Value=s.planDone?'Выполнено':'Не выполнено';}
 Event_SaveButton_Click(){this.state.title=this.TitleEdit.Text.Value;this.state.body=this.BodyEdit.Lines.Value.join('\n');this.save();}
 Event_TimerButton_Click(){let s=this.state;if(s.startedAt===null)s.startedAt=Date.now();else{s.elapsed+=Math.floor((Date.now()-s.startedAt)/1000);s.startedAt=null;}this.save();this.refresh();}
 Event_PlanButton_Click(){this.state.planDone=!this.state.planDone;this.save();this.refresh();}
 WhenSaveButtonClicked(){this.Event_SaveButton_Click()}
 WhenTimerButtonClicked(){this.Event_TimerButton_Click()}
 WhenPlanButtonClicked(){this.Event_PlanButton_Click()}
}
ns.Index=Index;
})(LifeLab||(LifeLab={}));
