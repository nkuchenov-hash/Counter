"""Disposable PocketBase acceptance: capability isolation, exact note, concurrency."""
import concurrent.futures, json, os, shutil, socket, subprocess, tempfile, time
from pathlib import Path
from urllib import request, error
ROOT=Path(__file__).resolve().parents[2]
FIXTURE='''migrate(app=>{
 const p=new Collection({type:"auth",name:"profiles",createRule:""});app.save(p);
 const own="user_id = @request.auth.id";
 const c=new Collection({type:"base",name:"plans",listRule:own,viewRule:own,createRule:own,updateRule:own,deleteRule:own,fields:[
 {name:"user_id",type:"relation",collectionId:p.id,required:true,maxSelect:1},
 {name:"title",type:"text",required:true},{name:"start_time",type:"date"},
 {name:"notes_delta",type:"json",maxSize:5242880},{name:"notes_plain",type:"text"},
 {name:"checklist",type:"json"},{name:"updated",type:"autodate",onCreate:true,onUpdate:true}]});app.save(c);
},()=>{});'''
with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp); hooks=root/'hooks'; mig=root/'migrations'; hooks.mkdir();mig.mkdir()
    for path in (ROOT/'pb_hooks').glob('shared_notes*.js'):shutil.copy(path,hooks)
    shutil.copy(ROOT/'pb_migrations/1798100000_shared_notes.js',mig)
    (mig/'1000000000_fixture.js').write_text(FIXTURE)
    with socket.socket() as sock:sock.bind(('127.0.0.1',0));port=sock.getsockname()[1]
    log=(root/'log').open('w+')
    p=subprocess.Popen([os.environ['POCKETBASE_BIN'],'serve','--http',f'127.0.0.1:{port}','--dir',str(root/'data'),'--hooksDir',str(hooks),'--migrationsDir',str(mig),'--hooksWatch=false','--dev'],stdout=log,stderr=subprocess.STDOUT)
    def api(path,body=None,token=None,method=None,code=200,raw=False):
        headers={'Content-Type':'application/json'}
        if token:headers['Authorization']=token
        req=request.Request(f'http://127.0.0.1:{port}'+path,data=None if body is None else json.dumps(body).encode(),headers=headers,method=method)
        try:
            with request.urlopen(req,timeout=10) as r:status=r.status;data=r.read()
        except error.HTTPError as ex:status=ex.code;data=ex.read()
        assert status==code,(path,status,code,data[:1000])
        return data.decode() if raw else json.loads(data)
    def profile(n):
        login=f'test{n}@example.com';pw='test-only-secret'
        row=api('/api/collections/profiles/records',dict(email=login,password=pw,passwordConfirm=pw))
        auth=api('/api/collections/profiles/auth-with-password',dict(identity=login,password=pw))
        return row['id'],auth['token']
    try:
        for i in range(100):
            try:api('/api/health');break
            except OSError:
                if p.poll() is not None or i==99:raise
                time.sleep(.1)
        owner,token=profile(1);other,othertoken=profile(2)
        d={'format':'lifeos_notes_blocks_v2','version':2,'meta':{'pinned':False},'blocks':[{'id':'item-one','type':'checklist','text':'Молоко','checked':False},{'id':'item-two','type':'checklist','text':'<script>test</script>','checked':False}]}
        rows='/api/collections/plans/records'
        note=api(rows,{'user_id':owner,'title':'Список продуктов','notes_delta':d},token)
        path=rows+'/'+note['id']; manage='/api/lifeos/notes/share/'+note['id']
        api(manage,token=othertoken,code=404)
        api(manage,{'action':'enable','title':'wrong','document':d},token,code=409)
        share=api(manage,{'action':'enable','title':'Список продуктов','document':d},token)
        assert share['active']
        guest='/api/lifeos/shared-note/'+share['readKey']
        html=api(guest,raw=True)
        assert 'og:description' in html and 'Молоко' in html and '&lt;script&gt;test' in html and share['editKey'] not in html
        state=api(guest+'/data')
        assert len(state['items'])==2 and set(state)=={'title','items'}
        api(path,token=othertoken,code=404)
        if os.environ.get('SHARED_NOTE_BROWSER_TEST'):
            subprocess.run(['node',os.environ['SHARED_NOTE_BROWSER_TEST'],f'http://127.0.0.1:{port}'+guest,share['editKey']],check=True)
            # Browser acceptance uses a separate third item and removes it.
            assert len(api(guest+'/data')['items'])==2
        op={'action':'check','id':'item-one','before':False,'checked':True}
        api(guest+'/data',op,code=403)
        api(guest+'/data',{**op,'editKey':share['editKey']})
        api(guest+'/data',{'action':'add','id':'test-add-id-0123456789','text':'Попкорн','editKey':share['editKey']})
        edit=json.loads(json.dumps(d));edit['blocks'][1]['text']='Масло'
        edit['_lifeosSharedEditBase']={'document':d,'title':'Список продуктов'}
        api(path,{'notes_delta':edit},token,'PATCH')
        actual=api(path,token=token);blocks=actual['notes_delta']['blocks']
        assert blocks[0]['checked'] and blocks[1]['text']=='Масло' and blocks[2]['text']=='Попкорн',actual
        assert '_lifeosSharedEditBase' not in actual['notes_delta']
        api(path,{'notes_delta':d},token,'PATCH',409)
        # Disjoint guest operations submitted simultaneously must both survive.
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            ops=[{'action':'check','id':'item-one','before':True,'checked':False},
                 {'action':'text','id':'item-two','before':'Масло','text':'Сливочное масло'}]
            list(pool.map(lambda o:api(guest+'/data',{**o,'editKey':share['editKey']}),ops))
        after=api(guest+'/data')['items']
        assert after[0]['checked'] is False and after[1]['text']=='Сливочное масло',after
        api(guest+'/data',{'action':'text','id':'item-two','before':'old','text':'bad','editKey':share['editKey']},code=409)
        base=api(path,token=token)['notes_delta']
        middle=json.loads(json.dumps(base));middle['blocks'][0]['text']='Молоко 1л';middle['blocks'][0]['runs']=[{'text':'Молоко 1л'}]
        first={**middle,'_lifeosSharedEditBase':{'document':base,'title':'Список продуктов'}}
        api(path,{'notes_delta':first},token,'PATCH')
        api(guest+'/data',{'action':'check','id':'item-one','before':False,'checked':True,'editKey':share['editKey']})
        final=json.loads(json.dumps(middle));final['blocks'][0]['text']='Молоко 2л';final['blocks'][0]['runs']=[{'text':'Молоко 2л'}]
        second={**final,'_lifeosSharedEditBase':{'document':base,'title':'Список продуктов','alternatives':[{'document':middle,'title':'Список продуктов'}]}}
        api(path,{'notes_delta':second},token,'PATCH')
        after=api(guest+'/data')['items']
        assert after[0]['checked'] is True and after[0]['text']=='Молоко 2л',after

        api(manage,{'action':'revoke'},token)
        api(guest+'/data',code=404);api(guest+'/data',{**op,'editKey':share['editKey']},code=404)
        print('Shared notes: owner-only enable, preview escaping, read-only denial, checked/add and concurrent owner merge, stale write denial, revoke PASS')
    except BaseException:
        log.flush();log.seek(0);print(log.read()[-10000:]);raise
    finally:
        p.terminate();p.wait(timeout=10);log.close()
