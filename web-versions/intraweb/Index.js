// Real IWML code-behind, using the official IntraWeb.Code convention.
// Runtime and control property compatibility must be verified with IW17 FE.
var LifeOS;
(function(LifeOS){
 class Index extends LifeOS.IndexGen {
  async model(){return import(new URL('domain/notes.mjs',window.location.href).href);}
  async WhenPageLoaded(){await this.WhenLoadButtonClicked();}
  status(text){this.StatusText.Text.Value=text;}
  show(note){
   this.TitleEdit.Text.Value=note.title;
   this.HeadingEdit.Text.Value=note.document.blocks.find(x=>x.id==='demo-heading').text;
   this.BodyEdit.Text.Value=note.document.blocks.find(x=>x.id==='demo-body').text;
   this.ChecklistEdit.Text.Value=note.document.blocks.find(x=>x.id==='demo-check').text;
   this.CheckState.Text.Value=note.document.blocks.find(x=>x.id==='demo-check').checked?'Выполнено':'Не выполнено';
  }
  async WhenLoadButtonClicked(){
   try{const m=await this.model();this.note=m.readDraft(localStorage,'intraweb');this.show(this.note);this.status('Локальный черновик открыт');}
   catch(e){this.status('Ошибка: '+e.message);}
  }
  async WhenCheckButtonClicked(){
   if(!this.note){this.status('Сначала откройте заметку');return;}
   const m=await this.model();this.note=m.toggleCheck(this.note,'demo-check');
   this.CheckState.Text.Value=this.note.document.blocks.find(x=>x.id==='demo-check').checked?'Выполнено':'Не выполнено';
  }
  async WhenSaveButtonClicked(){
   if(!this.note){this.status('Сначала откройте заметку');return;}
   try{
    const m=await this.model();let n={...this.note,title:this.TitleEdit.Text.Value};
    for(const [id,control] of [['demo-heading',this.HeadingEdit],['demo-body',this.BodyEdit],['demo-check',this.ChecklistEdit]])n=m.changeText(n,id,control.Text.Value);
    m.writeDraft(localStorage,'intraweb',n);this.note=n;this.status('Сохранено на этом устройстве');
   }catch(e){this.status('Ошибка сохранения: '+e.message);}
  }
 }
 LifeOS.Index=Index;
})(LifeOS||(LifeOS={}));
