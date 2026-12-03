#!/usr/bin/env python3
"""Execute actual registration migration and dispatcher with no FCM credentials."""
import importlib.util
import json
import sqlite3
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("dispatcher", ROOT / "scripts/sync/fcm_dispatcher.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)
script = """
const fs=require('fs'),vm=require('vm'); let out=[];
global.migrate=(up,down)=>up({db:()=>({newQuery:sql=>({execute:()=>out.push(sql)})})});
vm.runInThisContext(fs.readFileSync(process.argv[1],'utf8'));console.log(JSON.stringify(out));
"""
sql = json.loads(subprocess.check_output(["node","-e",script,str(ROOT/"pb_migrations/1796050001_lifeos_sync_push_devices.js")],text=True))
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)/"db.sqlite"
    with sqlite3.connect(path) as db:
        db.execute("CREATE TABLE profiles(id TEXT PRIMARY KEY)")
        db.execute("CREATE TABLE lifeos_sync_meta(id INTEGER PRIMARY KEY,epoch TEXT)")
        db.execute("CREATE TABLE lifeos_sync_clock(owner TEXT PRIMARY KEY,revision INTEGER)")
        for statement in sql:
            db.execute(statement)
        db.execute("INSERT INTO profiles VALUES('a'),('b')")
        db.execute("INSERT INTO lifeos_sync_meta VALUES(1,'epoch')")
        db.execute("INSERT INTO lifeos_sync_clock VALUES('a',1),('b',2)")
        db.execute("INSERT INTO lifeos_sync_push_devices VALUES('one','rustore','a','token-a',100),('two','rustore','b','token-b',100),('one','fcm','a','fcm-a',100)")
    assert len(module.registrations(path,100,"rustore")) == 2
    assert len(module.registrations(path,100,"fcm")) == 1
    assert module.rustore_message("x") == {"message":{"token":"x","data":{"lifeos_sync":"1"},"android":{"ttl":"86400s"}}}
    dispatcher = module.Dispatcher()
    sent=[]
    def send(payload):
        sent.append(payload)
        return 200
    dispatcher.tick(module.registrations(path,100),send,100)
    assert len(sent)==2
    assert sent[0]["message"]["data"] == {"lifeos_sync":"1"}
    assert "notification" not in sent[0]["message"]
    dispatcher.tick(module.registrations(path,101),send,101)
    assert len(sent)==2
    with sqlite3.connect(path) as db:
        db.execute("UPDATE lifeos_sync_clock SET revision=3 WHERE owner='a'")
    dispatcher.tick(module.registrations(path,102),send,102)
    assert len(sent)==3 and sent[-1]["message"]["token"]=="token-a"
    dispatcher.tick(module.registrations(path,103),send,103)
    assert len(sent)==3
    with sqlite3.connect(path) as db:
        db.execute("UPDATE lifeos_sync_push_devices SET owner='b',token='new-token' WHERE installation='one' AND provider='rustore'")
    dispatcher.tick(module.registrations(path,104),send,104)
    assert len(sent)==4 and sent[-1]["message"]["token"]=="new-token"
    with sqlite3.connect(path) as db:
        db.execute("DELETE FROM profiles WHERE id='b'")
    assert module.registrations(path,105)==[]
    assert len(module.registrations(path,105,"fcm"))==1
    assert module.registrations(path,100+module.REGISTRATION_TTL+1)==[]
# A project-level 404 must retry; only the structured FCM error may
# suppress delivery to an obsolete registration.
class Response:
    status_code = 404
    def __init__(self, body):
        self.body = body
    def json(self):
        return self.body
assert module.fcm_status(Response({"error": {"status": "NOT_FOUND"}})) == 404
assert module.fcm_status(Response({"error": {"details": [
    {"errorCode": "UNREGISTERED"}]}})) == module.TOKEN_UNREGISTERED
dispatcher = module.Dispatcher()
row = ("one", "a", "token-a", "epoch", 1)
calls = []
def wrong_project(payload):
    calls.append(payload)
    return 404
dispatcher.tick([row], wrong_project, 100)
dispatcher.tick([row], wrong_project, 103)
assert len(calls) == 2 and not dispatcher.invalid_tokens
dispatcher.tick([row], lambda _: module.TOKEN_UNREGISTERED, 110)
assert dispatcher.invalid_tokens["one"] == "token-a"
dispatcher.tick([("one","a","token-a","epoch",2)], wrong_project, 111)
assert len(calls) == 2
# Preflight uses the exact journal migration on a fresh fixture, and
# rejects missing triggers and noncanonical ownership without any writes.
journal_sql = json.loads(subprocess.check_output(
    ["node", "-e", script, str(ROOT/"pb_migrations/1796050000_lifeos_sync_journal.js")], text=True))
with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp)/"preflight.sqlite"
    with sqlite3.connect(path) as db:
        db.execute("CREATE TABLE profiles(id TEXT PRIMARY KEY)")
        for domain in ("records", "plans", "tags", "categories"):
            db.execute(f"CREATE TABLE {domain}(id TEXT PRIMARY KEY,user_id TEXT)")
        for statement in journal_sql + sql:
            db.execute(statement)
        db.execute("INSERT INTO profiles VALUES('a')")
        db.execute("INSERT INTO plans VALUES('valid','a')")
    module.schema_preflight(path)
    with sqlite3.connect(path) as db:
        db.execute("INSERT INTO plans VALUES('legacy','missing')")
    try:
        module.schema_preflight(path)
        raise AssertionError("noncanonical owner accepted")
    except RuntimeError as error:
        assert str(error) == "noncanonical_owner:plans"
    with sqlite3.connect(path) as db:
        assert db.execute("SELECT COUNT(*) FROM plans").fetchone()[0] == 2
        db.execute("DELETE FROM plans WHERE id='legacy'")
        db.execute("DROP TRIGGER lifeos_sync_plans_update")
    try:
        module.schema_preflight(path)
        raise AssertionError("missing trigger accepted")
    except RuntimeError as error:
        assert str(error) == "journal_trigger_coverage"
# Check the actual authenticated hook and the transaction's owner-switch
# behavior, with SQLite and the same JS callback used in PocketBase.
hook = ROOT/"pb_hooks/lifeos.sync_push.pb.js"
hook_harness = r"""
const fs=require('fs'),vm=require('vm');
let routes={}, queries=[], reply=null;
global.$apis={requireAuth:(collection)=>({collection}),skipSuccessActivityLog:()=>null};
global.routerAdd=(method,path,fn,auth)=>{routes[path]={fn,auth};};
vm.runInThisContext(fs.readFileSync(process.argv[1],'utf8'));
const input=JSON.parse(process.argv[2]);
const app={db:()=>({newQuery:sql=>({bind:params=>({execute:()=>queries.push({sql,params})})})})};
app.runInTransaction=fn=>fn(app);
const route=routes[input.path];
if(route.auth.collection!=='profiles')throw Error('wrong auth collection');
route.fn({auth:{id:input.owner},requestInfo:()=>({body:input.body}),app,
json:(code,body)=>{reply={code,body};return reply;}});
console.log(JSON.stringify({reply,queries}));
"""
with tempfile.TemporaryDirectory() as tmp:
    path=Path(tmp)/"routes.sqlite"
    with sqlite3.connect(path) as db:
        for statement in sql:
            db.execute(statement)
        installation="12345678-1234-1234-1234-123456789abc"
        def route(owner, provider, action="register"):
            request={"path":"/api/lifeos/sync/push/"+action,"owner":owner,
                     "body":{"installation":installation,"provider":provider,
                             "token":provider+"-test-token-0123456789"}}
            result=json.loads(subprocess.check_output(
                ["node","-e",hook_harness,str(hook),json.dumps(request)],text=True))
            if result["reply"]["code"]==200:
                for q in result["queries"]:
                    import re
                    db.execute(re.sub(r"\{:(\w+)\}",r":\1",q["sql"]),q["params"])
            return result["reply"]["code"]
        assert route("a","rustore")==200
        assert route("a","fcm")==200
        assert db.execute("SELECT COUNT(*) FROM lifeos_sync_push_devices").fetchone()[0]==2
        assert route("a","unknown")==400
        assert route("b","rustore")==200
        assert db.execute("SELECT owner,provider FROM lifeos_sync_push_devices").fetchall()==[("b","rustore")]
        assert route("a","rustore","unregister")==200
        assert db.execute("SELECT COUNT(*) FROM lifeos_sync_push_devices").fetchone()[0]==1
        assert route("b","rustore","unregister")==200
        assert db.execute("SELECT COUNT(*) FROM lifeos_sync_push_devices").fetchone()[0]==0
print("sync_push_dispatch: PASS")
