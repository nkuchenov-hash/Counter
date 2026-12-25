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
        # Public control contains only static data and has no script, no
        # capability, no private note storage or redirect.
        control='/api/lifeos/share-preview-check-20261225'
        control_html=api(control,raw=True)
        assert control_html==api(control+'?untrusted=must-not-echo',raw=True)
        assert all('property="og:'+field+'"' in control_html for field in ('title','type','url','image','description'))
        assert 'noindex' not in control_html and '<script' not in control_html and 'shared-note/' not in control_html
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
        canonical='https://137-22-146-109.sslip.io'+guest
        for page in (html,api(guest+'?v=2',raw=True)):
            assert f'<meta property="og:url" content="{canonical}">' in page
            assert f'<link rel="canonical" href="{canonical}">' in page
            assert '<meta property="og:image:type" content="image/png">' in page
            assert 'noindex,nofollow' in page and share['editKey'] not in page
        state=api(guest+'/data')
        assert len(state['items'])==2 and set(state)=={'title','items'}
        api(path,token=othertoken,code=404)
        if os.environ.get('SHARED_NOTE_BROWSER_TEST'):
            subprocess.run(['node',os.environ['SHARED_NOTE_BROWSER_TEST'],f'http://127.0.0.1:{port}'+guest,share['editKey']],check=True)
            # Browser acceptance uses a separate third item and removes it.
            assert len(api(guest+'/data')['items'])==2
        # Standard guest editor: full typed document, capability-only, no
        # private metadata. The same canonical note accepts owner+guest edits.
        rich_d={'format':'lifeos_notes_blocks_v2','version':2,'meta':{'pinned':True},'blocks':[
            {'id':'rich-heading','type':'heading','level':2,'text':'Овощи','runs':[{'text':'Овощи','marks':{'bold':True}}]},
            {'id':'rich-check','type':'checklist','text':'Помидоры','checked':False}]}
        rich=api(rows,{'user_id':owner,'title':'Rich note','notes_delta':rich_d},token)
        rich_path=rows+'/'+rich['id']; rich_manage='/api/lifeos/notes/share/'+rich['id']
        rshare=api(rich_manage,{'action':'enable','title':'Rich note','document':rich_d},token)
        rguest='/api/lifeos/shared-note/'+rshare['readKey']
        endpoint=rguest+'/document'
        assert '<h2>Овощи</h2>' in api(rguest,raw=True)
        public=api(endpoint)
        assert set(public)=={'title','document'} and public['document']['meta']=={'shared':True}
        assert public['document']['blocks'][0]==rich_d['blocks'][0]
        api(endpoint,{'action':'access'},code=403)
        api(endpoint,{'action':'access','editKey':'0'*64},code=403)
        assert api(endpoint,{'action':'access','editKey':rshare['editKey']})==public
        change=json.loads(json.dumps(public['document']))
        change['blocks'][0]['level']=1
        change['blocks'][0]['runs']=[{'text':'Овощи','marks':{'bold':True,'italic':True}}]
        save={'action':'save','editKey':rshare['editKey'],'beforeTitle':public['title'],'title':'Rich note updated','before':public['document'],'document':change}
        api(endpoint,{**save,'editKey':'0'*64},code=403)
        # Another guest checkbox update during local formatting is retained.
        api(rguest+'/data',{'action':'check','id':'rich-check','before':False,'checked':True,'editKey':rshare['editKey']})
        result=api(endpoint,save)
        assert result['document']['blocks'][0]['level']==1
        assert result['document']['blocks'][0]['runs'][0]['marks']['italic']
        assert result['document']['blocks'][1]['checked'] is True
        actual=api(rich_path,token=token)
        assert actual['notes_delta']['meta']['pinned'] and actual['title']=='Rich note updated'
        assert api(endpoint,save)==result  # idempotent retry preserves concurrent check
        conflict={**save,'document':json.loads(json.dumps(change))}
        conflict['document']['blocks'][0]['level']=3
        api(endpoint,conflict,code=409)
        invalid={**save,'beforeTitle':result['title'],'title':result['title'],'before':result['document'],'document':json.loads(json.dumps(result['document']))}
        invalid['document']['meta']['pinned']=False
        api(endpoint,invalid,code=400)
        invalid['document']['meta']={'shared':True}
        invalid['document']['blocks'][0]['reference']={'targetId':owner}
        api(endpoint,invalid,code=400)
        api(rich_manage,{'action':'revoke'},token)
        api(endpoint,code=404)
        api(endpoint,save,code=404)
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

        # Atomic structure mutations retain original blocks, including rich inline marks.
        base=api(path,token=token)['notes_delta']
        styled=json.loads(json.dumps(base))
        styled['blocks'][0]['runs']=[{'text':'Молоко','marks':{'bold':True}},{'text':' 2л'}]
        api(path,{'notes_delta':{**styled,'_lifeosSharedEditBase':{'document':base,'title':'Список продуктов'}}},token,'PATCH')
        base=api(path,token=token)['notes_delta']; original={b['id']:b for b in base['blocks']}
        order=list(original); heading1='mcp-group-heading-one'; heading2='mcp-group-heading-two'
        group={'action':'group','beforeOrder':order,'groups':[
            {'id':heading1,'text':'Молочные','itemIds':[order[1],order[0]]},
            {'id':heading2,'text':'Остальное','itemIds':[order[2]]}]}
        api(guest+'/data',group,code=403)
        api(guest+'/data',{**group,'editKey':'0'*64},code=403)
        duplicate={**group,'groups':[group['groups'][0],{'id':heading2,'text':'Dup','itemIds':[order[0]]}]}
        api(guest+'/data',{**duplicate,'editKey':share['editKey']},code=400)
        group={**group,'editKey':share['editKey']}
        grouped=api(guest+'/data',group)
        expected=[heading1,order[0],order[1],heading2,order[2]]
        assert [b['id'] for b in grouped['items']]==expected
        assert grouped['items'][0]['type']=='heading' and grouped['items'][0]['level']==2
        grouped_doc=api(path,token=token)['notes_delta']
        assert all(b==original[b['id']] for b in grouped_doc['blocks'] if b['id'] in original)
        updated=api(path,token=token)['updated']
        assert api(guest+'/data',group)==grouped
        assert api(path,token=token)['updated']==updated # no redundant write on retry
        # A stale order may not move, insert, or group any further blocks.
        move={'action':'move','beforeOrder':order,'id':order[2],'beforeId':order[0],'editKey':share['editKey']}
        api(guest+'/data',move,code=409)
        # Owner adds a paragraph from the pre-group snapshot; guest grouping survives.
        owner_add=json.loads(json.dumps(base))
        owner_add['blocks'].append({'id':'owner-added','type':'paragraph','text':'owner append'})
        api(path,{'notes_delta':{**owner_add,'_lifeosSharedEditBase':{'document':base,'title':'Список продуктов'}}},token,'PATCH')
        expected.append('owner-added')
        assert [b['id'] for b in api(guest+'/data')['items']]==expected
        api(guest+'/data',group,code=409)
        # Supported existing block types insert into the same ordinary note.
        typed=[('heading',1),('heading',3),('paragraph',None),('bulletedList',None),('numberedList',None),('quote',None),('codeBlock',None),('checklist',None)]
        for idx,(kind,level) in enumerate(typed):
            new_id='mcp-standard-block-'+str(idx)
            ins={'action':'insert','id':new_id,'type':kind,'text':kind,'beforeOrder':expected,'beforeId':heading1,'editKey':share['editKey']}
            if level:ins['level']=level
            if kind=='checklist':ins['checked']=True
            result=api(guest+'/data',ins)
            expected=expected[:idx]+[new_id]+expected[idx:]
            assert [b['id'] for b in result['items']]==expected
            assert api(guest+'/data',ins)==result
            assert result['items'][idx]['type']==kind
            if level:assert result['items'][idx]['level']==level
            if kind=='checklist':assert result['items'][idx]['checked']
        move={**move,'beforeOrder':expected,'beforeId':heading1}
        result=api(guest+'/data',move)
        expected.remove(order[2]);expected.insert(expected.index(heading1),order[2])
        assert [b['id'] for b in result['items']]==expected
        assert api(guest+'/data',move)==result
        # Two competing order changes: one commits, the other is rejected.
        def competing_move(block):
            op={'action':'move','id':block,'beforeOrder':expected,'beforeId':None,'editKey':share['editKey']}
            try:api(guest+'/data',op);return 200
            except AssertionError as ex:
                assert '409' in str(ex);return 409
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            outcomes=list(pool.map(competing_move,expected[:2]))
        assert sorted(outcomes)==[200,409],outcomes
        final=api(path,token=token)['notes_delta']
        assert all(b==original[b['id']] for b in final['blocks'] if b['id'] in original)
        assert len(final['blocks'])==len(expected)
        # Real user's import size: 40 already-existing items, grouped atomically.
        grocery_blocks=[{'id':f'grocery-{n}', 'type':'checklist','text':f'Product {n}',
                         'checked':n%3==0,'runs':[{'text':f'Product {n}','marks':{'italic':True}}]}
                        for n in range(40)]
        grocery={**d,'blocks':grocery_blocks}
        grocery_row=api(rows,{'user_id':owner,'title':'Groceries','notes_delta':grocery},token)
        grocery_share=api('/api/lifeos/notes/share/'+grocery_row['id'],{'action':'enable','title':'Groceries','document':grocery},token)
        grocery_guest='/api/lifeos/shared-note/'+grocery_share['readKey']+'/data'
        groups=[{'id':f'mcp-grocery-group-{g}', 'text':f'Group {g}',
                 'itemIds':[f'grocery-{n}' for n in range(g,40,8)]} for g in range(8)]
        bulk={'action':'group','beforeOrder':[b['id'] for b in grocery_blocks],'groups':groups,'editKey':grocery_share['editKey']}
        gstate=api(grocery_guest,bulk)
        assert len(gstate['items'])==48
        assert api(grocery_guest,bulk)==gstate
        actual_grocery=api(rows+'/'+grocery_row['id'],token=token)['notes_delta']['blocks']
        assert sorted((b for b in actual_grocery if b['type']=='checklist'),key=lambda b:b['id'])==sorted(grocery_blocks,key=lambda b:b['id'])
        assert len([b for b in actual_grocery if b['type']=='heading' and b['level']==2])==8
        api(manage,{'action':'revoke'},token)
        api(guest+'/data',code=404);api(guest+'/data',{**op,'editKey':share['editKey']},code=404)
        print('Shared notes: owner-only enable, preview escaping, read-only denial, checked/add and concurrent owner merge, stale write denial, 40-item atomic grouping, typed insertion, exact retry, concurrent order CAS, owner append preservation, revoke PASS')
    except BaseException:
        log.flush();log.seek(0);print(log.read()[-10000:]);raise
    finally:
        p.terminate();p.wait(timeout=10);log.close()
