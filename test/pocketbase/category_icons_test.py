"""Disposable PocketBase old-schema/additive migration and two-client icon replay."""
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time
import uuid
from urllib import error, request

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = '''migrate(app=>{
const p=new Collection({type:"auth",name:"profiles",createRule:""});app.save(p);
const own="user_id = @request.auth.id";
const c=new Collection({type:"base",name:"categories",listRule:own,viewRule:own,createRule:own,updateRule:own,
 fields:[{name:"user_id",type:"relation",collectionId:p.id,required:true,maxSelect:1},
 {name:"name",type:"text"},{name:"icon_code_point",type:"number"},{name:"is_archived",type:"bool"}]});app.save(c);
},()=>{});'''
with tempfile.TemporaryDirectory(prefix="category-icons-") as directory:
    root = Path(directory)
    hooks, mig, data = [root/s for s in ("hooks","migrations","data")]
    hooks.mkdir(); mig.mkdir()
    (mig/"1700000000_fixture.js").write_text(FIXTURE)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0)); port=sock.getsockname()[1]
    url=f"http://127.0.0.1:{port}"
    rows="/api/collections/categories/records"
    profiles="/api/collections/profiles"
    def api(path, body=None, token=None, method=None, code=200):
        headers={"Content-Type":"application/json"}
        if token: headers["Authorization"]=token
        req=request.Request(url+path,data=None if body is None else json.dumps(body).encode(),headers=headers,method=method)
        try:
            with request.urlopen(req,timeout=10) as res: result=(res.status,json.load(res))
        except error.HTTPError as ex: result=(ex.code,json.load(ex))
        assert result[0]==code,(path,result,code)
        return result[1]
    def login(email):
        return api(profiles+"/auth-with-password",{"identity":email,"password":"test-only-secret"})["token"]
    def create(email):
        return api(profiles+"/records",{"email":email,"password":"test-only-secret","passwordConfirm":"test-only-secret"})["id"]
    def start(log):
        proc=subprocess.Popen([os.environ.get("POCKETBASE_BIN","pocketbase"),"serve","--http",f"127.0.0.1:{port}",
            "--dir",str(data),"--hooksDir",str(hooks),"--migrationsDir",str(mig),"--hooksWatch=false"],stdout=log,stderr=subprocess.STDOUT)
        for i in range(100):
            try: api("/api/health"); return proc
            except OSError:
                if proc.poll() is not None or i==99:
                    log.flush(); log.seek(0); print(log.read()); raise
                time.sleep(.1)
    def stop(proc):
        proc.terminate(); proc.wait(timeout=10)
    with (root/"log").open("w+") as log:
        proc=start(log)
        try:
            uid=create("owner@example.com"); outsider=create("other@example.com")
            a=login("owner@example.com"); b=login("owner@example.com"); other=login("other@example.com")
            row=api(rows,{"user_id":uid,"name":"Old category","icon_code_point":123},a)["id"]
            foreign=api(rows,{"user_id":outsider,"name":"Other"},other)["id"]
        finally: stop(proc)
        shutil.copy(ROOT/"pb_migrations/1798620000_category_stable_icons.js",mig)
        shutil.copy(ROOT/"pb_hooks/categories.stable_icons.pb.js",hooks)
        proc=start(log)
        try:
            route="/api/lifeos/category-icon/"+row
            def op(key,rev,legacy=False,filled=True,ancestors=()):
                return dict(key=key,filled=filled,baseRevision=rev,legacy=legacy,ancestors=list(ancestors),operationId=str(uuid.uuid4()))
            def send(body,token=a,code=200):
                return api(route,body,token,code=code)
            def state(token,key,filled,revision):
                found=api(rows+"/"+row,token=token)
                assert (found["icon_key"],found["icon_filled"],found["icon_revision"])==(key,filled,revision),found
                return found
            before=state(a,"",False,0); assert before["icon_code_point"]==123
            legacy=op("dog",0,True,False)
            assert send(legacy)["applied"]; assert send(legacy,b)["revision"]==1
            assert send(op("fridge",0,True),b)["conflict"]
            state(b,"dog",False,1)
            user_edit=op("fluent__toilet",1)
            stale=op("home",1)
            assert send(user_edit,b)["applied"]
            assert send(stale,a)["conflict"]; state(a,"fluent__toilet",True,2)
            assert send(user_edit)["revision"]==2
            pending_first=op("bed",2,filled=False)
            pending_next=op("coffee",2,ancestors=[pending_first["operationId"]])
            assert send(pending_first)["revision"]==3
            assert send(pending_next)["revision"]==4
            state(b,"coffee",True,4)
            assert send(pending_first)["conflict"]
            api(rows+"/"+row,{"name":"Old client rename","icon_code_point":456},b,"PATCH")
            after=state(a,"coffee",True,4)
            assert after["name"]=="Old client rename" and after["icon_code_point"]==456
            api(rows+"/"+row,{"icon_key":"bad"},a,"PATCH",400)
            api(rows,{"user_id":uid,"name":"bad","icon_revision":50},a,code=400)
            api("/api/lifeos/category-icon/"+foreign,op("home",0),a,code=404)
            send(op("home",4),other,404)
            send({**op("home",4),"baseRevision":-1},a,400)
            api(rows+"/"+row,{"is_archived":True},a,"PATCH")
            send(op("home",4),a,404)
        finally: stop(proc)
        proc=start(log)
        try: state(login("owner@example.com"),"coffee",True,4)
        finally: stop(proc)
print("Category icon migration, two clients, offline CAS/replay, old client and restart: PASS")
