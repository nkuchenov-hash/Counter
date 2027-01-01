"""Disposable PocketBase proof: concurrent recurring occurrence transactions."""
import concurrent.futures
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import tempfile
import time
from urllib import error, request
import uuid

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = '''migrate(app=>{
const p=new Collection({type:"auth",name:"profiles",createRule:""});app.save(p);
const own="user_id = @request.auth.id";
const relation=(name,id,required=false,maxSelect=1)=>({name,type:"relation",collectionId:id,required,maxSelect});
const owned=(name,fields)=>new Collection({name,type:"base",listRule:own,viewRule:own,createRule:own,updateRule:own,deleteRule:own,fields:[relation("user_id",p.id,true),...fields]});
const categories=owned("categories",[{name:"name",type:"text"}]);app.save(categories);
const tags=owned("tags",[{name:"name",type:"text"}]);app.save(tags);
const plans=owned("plans",[
 relation("category_id",categories.id,true),relation("tags_link",tags.id,false,99),
 {name:"plan_id",type:"text",required:true},{name:"title",type:"text",required:true,max:50},
 {name:"is_done",type:"bool"},{name:"is_postponed",type:"bool"},{name:"order",type:"number"},
 {name:"rrule",type:"text"},{name:"recurrence_instance_date_key",type:"text"},{name:"initial_date_key",type:"text"},
 {name:"external_read_only",type:"bool"},{name:"exception_dates",type:"json"},
 {name:"start_time",type:"date"},{name:"end_time",type:"date"},{name:"checklist",type:"json"},
 {name:"notes_delta",type:"json"},{name:"notes_plain",type:"text"},{name:"reminder_offset",type:"number"},
]);app.save(plans);
plans.fields.add(new RelationField(relation("parent_plan_id",plans.id)));app.save(plans);
},()=>{});'''
with tempfile.TemporaryDirectory(prefix="plan-materialize-") as directory:
    root = Path(directory)
    hooks, mig, data = [root/s for s in ("hooks", "migrations", "data")]
    hooks.mkdir()
    mig.mkdir()
    shutil.copy(ROOT / "pb_hooks/plans.materialize.pb.js", hooks)
    (mig / "1700000000_fixture.js").write_text(FIXTURE)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    url = f"http://127.0.0.1:{port}"
    rows = "/api/collections/plans/records"

    def api(path, body=None, token=None, method=None, code=200):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = token
        req = request.Request(url+path, data=None if body is None else json.dumps(body).encode(),
                              headers=headers, method=method)
        try:
            with request.urlopen(req, timeout=10) as res:
                result = res.status, json.load(res)
        except error.HTTPError as ex:
            result = ex.code, json.load(ex)
        if code is not None:
            assert result[0] == code, (path, result, code)
        return result if code is None else result[1]

    def profile(email):
        path = "/api/collections/profiles"
        credentials = dict(email=email, password="test-only-secret", passwordConfirm="test-only-secret")
        uid = api(path+"/records", credentials)["id"]
        token = api(path+"/auth-with-password", dict(identity=email, password=credentials["password"]))["token"]
        return uid, token

    with (root/"log").open("w+") as log:
        proc = subprocess.Popen([os.environ["POCKETBASE_BIN"], "serve", "--http", f"127.0.0.1:{port}",
            "--dir", str(data), "--hooksDir", str(hooks), "--migrationsDir", str(mig),
            "--hooksWatch=false"], stdout=log, stderr=subprocess.STDOUT)
        try:
            for i in range(100):
                try:
                    api("/api/health")
                    break
                except OSError:
                    if proc.poll() is not None or i == 99:
                        raise
                    time.sleep(.1)
            owner, first = profile("owner@example.com")
            other, outsider = profile("other@example.com")
            second = api("/api/collections/profiles/auth-with-password",
                dict(identity="owner@example.com", password="test-only-secret"))["token"]
            category = api("/api/collections/categories/records", dict(user_id=owner, name="Work"), first)["id"]
            foreign_category = api("/api/collections/categories/records", dict(user_id=other, name="Other"), outsider)["id"]
            tag = api("/api/collections/tags/records", dict(user_id=owner, name="Tag"), first)["id"]
            foreign_tag = api("/api/collections/tags/records", dict(user_id=other, name="Tag"), outsider)["id"]
            parent = api(rows, dict(user_id=owner, category_id=category, plan_id="series", title="Series",
                rrule="FREQ=DAILY", exception_dates=["2026-12-01"]), first)["id"]

            def payload(day, **extra):
                return dict(user_id=owner, plan_id=str(uuid.uuid4()), parent_plan_id=parent,
                    recurrence_instance_date_key=day, initial_date_key=day,
                    title="Edited occurrence", category_id=category, is_done=True,
                    is_postponed=False, order=1, tags_link=[tag], **extra)

            def create(body, token=first, code=200):
                return api("/api/plans/materialize", body, token, code=code)

            def skip(body, cancel=False, token=first, code=200):
                fields = {k: body[k] for k in ("user_id", "plan_id", "parent_plan_id", "recurrence_instance_date_key")}
                return api("/api/plans/skip-occurrence", dict(fields, cancel_materialization=cancel), token, code=code)

            def exceptions():
                return api(rows+"/"+parent, token=first)["exception_dates"]

            a = payload("2026-12-24")
            create(a, None, 401)
            create({**a, "user_id": other}, outsider, 409)
            create({**a, "category_id": foreign_category}, first, 409)
            create({**a, "tags_link": [foreign_tag]}, first, 409)
            assert exceptions() == ["2026-12-01"]
            # Invalid schema-controlled date prevents child and exception.
            create({**a, "title": "x"*51}, first, 409)
            assert exceptions() == ["2026-12-01"]
            b = payload("2026-12-24")
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                results = list(pool.map(lambda x: create(x[0], x[1], None), [(a, first), (b, second)]))
            assert sorted(x[0] for x in results) == [200, 409], results
            winner = a if results[0][0] == 200 else b
            won = create(winner, second)
            assert won["record"]["plan_id"] == winner["plan_id"]
            assert won["record"]["parent_plan_id"] == parent
            assert won["record"]["tags_link"] == [tag]
            assert won["parent"]["exception_dates"] == ["2026-12-01", "2026-12-24"]
            assert won["replayed"] is True
            api(rows+"/"+won["record"]["id"], dict(title="Later edit"), second, "PATCH")
            assert create(winner)["record"]["title"] == "Later edit"
            skip(winner, False, second, 409)
            skip(winner, True, second)
            create(winner, first, 409)
            skip(winner, True)
            c = payload("2026-12-25")
            skip(c)
            create(c, second, 409)
            assert exceptions() == ["2026-12-01", "2026-12-24", "2026-12-25"]
            assert api(rows, token=first)["totalItems"] == 1
        finally:
            proc.terminate()
            proc.wait(timeout=10)
print("Recurring materialization, owner/relation safety, concurrent receipt, skip/cancel: PASS")
