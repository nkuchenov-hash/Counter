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
        db.execute("INSERT INTO lifeos_sync_push_devices VALUES('one','a','token-a',100),('two','b','token-b',100)")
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
        db.execute("UPDATE lifeos_sync_push_devices SET owner='b',token='new-token' WHERE installation='one'")
    dispatcher.tick(module.registrations(path,104),send,104)
    assert len(sent)==4 and sent[-1]["message"]["token"]=="new-token"
    with sqlite3.connect(path) as db:
        db.execute("DELETE FROM profiles WHERE id='b'")
    assert module.registrations(path,105)==[]
    assert module.registrations(path,100+module.REGISTRATION_TTL+1)==[]
print("sync_push_dispatch: PASS")
