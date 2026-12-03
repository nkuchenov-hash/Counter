#!/usr/bin/env python3
"""Exercise actual migration SQL and actual route handler with SQLite.

PocketBase JS runtime is stubbed only at its query/route boundary. This does
not prove production SSE/UI delivery; that needs the two real clients.
"""
import json
import re
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MIGRATION = ROOT / "pb_migrations/1796050000_lifeos_sync_journal.js"
ROUTE = ROOT / "pb_hooks/lifeos.sync_journal.pb.js"
DOMAINS = ("records", "plans", "tags", "categories", "profiles")
OWNER_A = "aaaaaaaaaaaaaaa"
OWNER_B = "bbbbbbbbbbbbbbb"
ROW = "ccccccccccccccc"

NODE_MIGRATION = r"""
const fs = require('fs'), vm = require('vm');
let up = [], down = [];
global.migrate = (a,b) => {
  const app = out => ({db: () => ({newQuery: sql => ({execute: () => out.push(sql)})})});
  a(app(up)); b(app(down));
};
vm.runInThisContext(fs.readFileSync(process.argv[1], 'utf8'));
console.log(JSON.stringify({up,down}));
"""

NODE_ROUTE = r"""
const fs = require('fs'), vm = require('vm'), cp = require('child_process');
const args = JSON.parse(process.argv[2]);
let route, authCollection, skipLogger, result;
global.DynamicModel = function(x){return x};
global.arrayOf = () => [];
global.$apis = {
  requireAuth: name => {authCollection=name; return name;},
  skipSuccessActivityLog: () => {skipLogger=true; return true;}
};
global.routerAdd = (method,path,handler) => {if(method!=='GET'||path!=='/api/lifeos/sync/delta')throw Error('wrong route'); route=handler;};
vm.runInThisContext(fs.readFileSync(process.argv[1], 'utf8'));
const query = sql => {
  let params = {};
  const run = () => JSON.parse(cp.execFileSync(args.python, [args.script,'--query',args.db,sql,JSON.stringify(params)],{encoding:'utf8'}));
  const q = {bind(p){params=p;return q;},one(o){const rows=run();if(rows.length!==1)throw Error('one');Object.assign(o,rows[0]);},all(o){o.push(...run());}};
  return q;
};
if(authCollection!=='profiles'||!skipLogger) throw Error('missing auth or activity-log guard');
if(!args.owner){console.log(JSON.stringify({status:401,body:{}}));process.exit(0);}
route({
 auth:{id:args.owner}, requestInfo:()=>({query:args.query}),
 app:{db:()=>({newQuery:query})}, response:{header:()=>({set(){}})},
 json:(status,body)=>{result={status,body};return result;}
});
console.log(JSON.stringify(result));
"""

def run_node(source, *args):
    return json.loads(subprocess.check_output(
        ["node", "-e", source, *map(str, args)], text=True,
    ).strip().splitlines()[-1])

def query_mode():
    _, _, db_path, sql, params = sys.argv
    sql = re.sub(r"\{:(\w+)\}", r":\1", sql)
    with sqlite3.connect(db_path) as db:
        db.row_factory = sqlite3.Row
        rows = db.execute(sql, json.loads(params)).fetchall()
        print(json.dumps([dict(row) for row in rows]))

def main():
    migration = run_node(NODE_MIGRATION, MIGRATION)
    with tempfile.TemporaryDirectory() as tmp:
        db_path = Path(tmp) / "fixture.sqlite"
        db = sqlite3.connect(db_path)
        for domain in DOMAINS:
            db.execute(f'CREATE TABLE {domain}(id TEXT PRIMARY KEY, user_id TEXT, title TEXT)')
        for sql in migration["up"]:
            db.execute(sql)
        db.commit()

        def request(auth_owner, after=None, epoch=None, **extra):
            q = dict(extra)
            if after is not None:
                q["after"] = str(after)
            if epoch is not None:
                q["epoch"] = epoch
            return run_node(NODE_ROUTE, ROUTE, json.dumps({
                "owner": auth_owner, "query": q, "db": str(db_path),
                "script": str(Path(__file__).resolve()), "python": sys.executable,
            }))

        def delta(auth_owner, after=None, epoch=None, **extra):
            response = request(auth_owner, after, epoch, **extra)
            assert response["status"] == 200, response
            return response["body"]

        first = delta(OWNER_A)
        assert first["reset"] and first["head"] == 0
        epoch = first["epoch"]
        assert request(None)["status"] == 401
        assert request(OWNER_A, after="nope", epoch=epoch)["status"] == 400
        db.execute("INSERT INTO plans VALUES(?,?,?)", (ROW, OWNER_A, "one"))
        db.execute("UPDATE plans SET title='two' WHERE id=?", (ROW,))
        db.execute("INSERT INTO records VALUES(?,?,?)", ("ddddddddddddddd", OWNER_B, "private"))
        db.commit()
        a = delta(OWNER_A, 0, epoch, owner=OWNER_B)
        assert [x["revision"] for x in a["events"]] == [1, 2]
        assert [x["latest"] for x in a["events"]] == [2, 2]
        assert all(x["domain"] == "plans" for x in a["events"])
        assert "title" not in a["events"][0]
        b = delta(OWNER_B, 0, epoch)
        assert b["head"] == 1 and b["events"][0]["domain"] == "records"

        db.execute("UPDATE plans SET title='rolled-back' WHERE id=?", (ROW,))
        db.rollback()
        assert delta(OWNER_A, 2, epoch)["events"] == []
        assert db.execute("SELECT title FROM plans WHERE id=?", (ROW,)).fetchone()[0] == "two"

        # Both directions: independent clients have distinct cursors. The
        # disconnected peer later reconstructs the exact current row set.
        peer_a, peer_b = {}, {}
        cursors = [0, 0]
        def catch_up(peer, cursor):
            while True:
                page = delta(OWNER_A, cursor, epoch)
                assert not page["reset"], page
                for event in page["events"]:
                    assert event["revision"] == cursor + 1
                    cursor = event["revision"]
                    if event["revision"] != event["latest"]:
                        continue
                    key = (event["domain"], event["recordId"])
                    row = db.execute(
                        f"SELECT title FROM {event['domain']} WHERE id=? AND user_id=?",
                        (event["recordId"], OWNER_A),
                    ).fetchone()
                    if row is None:
                        assert event["action"] == "delete"
                        peer.pop(key, None)
                    else:
                        peer[key] = row[0]
                if cursor == page["head"]:
                    return cursor
        cursors[0] = catch_up(peer_a, cursors[0])
        for i in range(150):
            row_id = f"{i+1:015d}"
            db.execute("INSERT INTO records VALUES(?,?,?)", (row_id, OWNER_A, f"v{i}"))
            if i % 3 == 0:
                db.execute("UPDATE records SET title=? WHERE id=?", (f"edited{i}", row_id))
            if i % 5 == 0:
                db.execute("DELETE FROM records WHERE id=?", (row_id,))
        db.execute("DELETE FROM plans WHERE id=?", (ROW,))
        db.commit()
        cursors[0] = catch_up(peer_a, cursors[0])
        cursors[1] = catch_up(peer_b, cursors[1])
        assert cursors[0] == cursors[1] and peer_a == peer_b
        expected = {("records", row_id): title for row_id, title in
                    db.execute("SELECT id,title FROM records WHERE user_id=?", (OWNER_A,))}
        assert peer_a == expected
        assert catch_up(peer_b, cursors[1]) == cursors[1]

        # Owner transfer has a delete for the old and an upsert for the new.
        transfer = "000000000000002"
        db.execute("UPDATE records SET user_id=? WHERE id=?", (OWNER_B, transfer))
        db.commit()
        old = delta(OWNER_A, cursors[0], epoch)
        assert old["events"][-1]["action"] == "delete"
        new = delta(OWNER_B, 1, epoch)
        assert new["events"][-1]["action"] == "upsert"
        # Bounded retention and reset for a stale cursor.
        for i in range(4300):
            db.execute("UPDATE records SET title=? WHERE id=?", (str(i), transfer))
        db.commit()
        count = db.execute("SELECT COUNT(*) FROM lifeos_sync_events WHERE owner=?", (OWNER_B,)).fetchone()[0]
        assert 4096 <= count <= 4223, count
        assert delta(OWNER_B, 0, epoch)["reset"]
        assert delta(OWNER_B, 0, "old-epoch")["reset"]
        db.execute("DROP TRIGGER lifeos_sync_records_update")
        db.commit()
        assert request(OWNER_B)["status"] == 503
        for sql in migration["down"]:
            db.execute(sql)
        db.commit()
        assert db.execute("SELECT COUNT(*) FROM records").fetchone()[0] > 0
        assert db.execute("SELECT COUNT(*) FROM sqlite_master WHERE name LIKE 'lifeos_sync_%'").fetchone()[0] == 0
        db.close()
    print("sync_journal_sql: PASS (atomic rollback, owner isolation, pagination, 150 mutations, two cursors, transfer, retention, trigger guard, non-destructive rollback)")

if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--query":
        query_mode()
    else:
        main()
