"""PocketBase 0.34 integration with isolated fixtures and exact client writes."""
import json
import os
from pathlib import Path
import shutil
import socket
import sqlite3
import subprocess
import tempfile
import time
from urllib import error, request

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = '''migrate((app) => {
  const p=new Collection({type:"auth",name:"profiles",createRule:""});app.save(p);
  const own='user_id = @request.auth.id';
  const r=new Collection({type:"base",name:"records",listRule:own,viewRule:own,createRule:own,
    updateRule:own,fields:[
    {name:"user_id",type:"relation",collectionId:p.id,required:true,maxSelect:1},
    {name:"record_id",type:"text",required:true},
    {name:"start_time",type:"date",required:true},{name:"end_time",type:"date"},
    {name:"status",type:"select",values:["running","stopped","completed"],maxSelect:1}
  ]});
  app.save(r);
},()=>{});'''

def check(root):
    hooks, migrations, data = [root / name for name in ("hooks", "migrations", "data")]
    hooks.mkdir()
    migrations.mkdir()
    for path in (ROOT / "pb_hooks").glob("records.interval_sanitize*"):
        shutil.copy(path, hooks)
    shutil.copy(ROOT / "pb_migrations/1797800000_enable_explicit_record_handoff_batch.js", migrations)
    (migrations / "1700000000_fixture.js").write_text(FIXTURE)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    base = f"http://127.0.0.1:{port}"
    records = "/api/collections/records/records"
    with (root / "log").open("w+") as log:
        proc = subprocess.Popen([
            os.environ.get("POCKETBASE_BIN", "pocketbase"), "serve",
            "--http", f"127.0.0.1:{port}", "--dir", str(data),
            "--hooksDir", str(hooks), "--migrationsDir", str(migrations),
            "--hooksWatch=false",
        ], stdout=log, stderr=subprocess.STDOUT)
        def api(path, body=None, method=None, token=None):
            headers = {"Content-Type": "application/json"}
            if token:
                headers["Authorization"] = token
            req = request.Request(base + path, headers=headers, method=method,
                                  data=None if body is None else json.dumps(body).encode())
            with request.urlopen(req, timeout=10) as response:
                return json.load(response)
        try:
            for attempt in range(100):
                try:
                    api("/api/health")
                    break
                except OSError:
                    if proc.poll() is not None or attempt == 99:
                        raise
                    time.sleep(.1)
            profiles = "/api/collections/profiles"
            login = {"identity": "fixture@example.com", "password": "fixture-only-password"}
            owner = api(profiles + "/records", {
                "email": login["identity"], "password": login["password"],
                "passwordConfirm": login["password"],
            })["id"]
            token = api(profiles + "/auth-with-password", login)["token"]
            fields = lambda key, start: {
                "user_id": owner, "record_id": key, "start_time": start, "status": "running",
            }
            put = lambda path, body: api(path, body, "POST", token)
            get = lambda row: api(records + "/" + row["id"], token=token)
            with sqlite3.connect(data / "data.db") as db:
                db.executemany(
                    "INSERT INTO records (id,user_id,record_id,start_time,end_time,status)"
                    " VALUES (?,?,?,'2020-01-01 01:00:00.000Z','2020-01-01 02:00:00.000Z','stopped')",
                    [(f"fixture{i:08d}", owner, str(i)) for i in range(2101)],
                )
            first = put(records, fields("a", "2026-12-20 23:58:00.000Z"))
            second_start = "2026-12-21 00:02:00.000Z"
            patch = {"method": "PATCH", "url": records + "/" + first["id"],
                     "body": {"status": "stopped", "end_time": second_start}}
            bad_create = {"method": "POST", "url": records,
                          "body": {**fields("bad", second_start),
                                   "end_time": "2026-12-20 01:00:00.000Z"}}
            try:
                put("/api/batch", {"requests": [patch, bad_create]})
                raise AssertionError("invalid batch was accepted")
            except error.HTTPError as ex:
                assert ex.code == 400
            assert get(first)["status"] == "running" and not get(first)["end_time"]
            result = put("/api/batch", {"requests": [
                patch, {"method": "POST", "url": records, "body": fields("b", second_start)},
            ]})
            assert len(result) == 2 and all(r["status"] == 200 for r in result), result
            second = result[1]["body"]
            assert get(first)["end_time"] == get(second)["start_time"] == second_start
            assert get(first)["status"] == "stopped" and get(second)["status"] == "running"
            # Verify server does not guess any predecessor or alter earlier
            # rows when given a plain write. App invariants guard that entry.
            third = put(records, fields("plain", "2026-12-21 01:38:00.000Z"))
            assert get(second)["end_time"] == get(third)["end_time"] == ""
            with sqlite3.connect(data / "data.db") as db:
                count = db.execute(
                    "SELECT COUNT(*) FROM records WHERE record_id GLOB '[0-9]*' "
                    "AND end_time = '2020-01-01 02:00:00.000Z'"
                ).fetchone()[0]
            assert count == 2101
            print("PASS PocketBase: explicit atomic writes, midnight, rollback, no archive repair")
        finally:
            proc.terminate()
            proc.wait(timeout=10)

if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as work:
        check(Path(work))
