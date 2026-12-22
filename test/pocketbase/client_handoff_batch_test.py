"""Real, disposable PocketBase integration for /api/lifeos/record-handoff/start."""
import concurrent.futures
import json
import os
from pathlib import Path
import shutil
import socket
import sqlite3
import subprocess
import tempfile
import threading
import time
from urllib import error, request, parse

ROOT = Path(__file__).resolve().parents[2]
FIXTURE = '''migrate((app)=>{
 const p=new Collection({type:"auth",name:"profiles",createRule:""});app.save(p);
 const own="user_id = @request.auth.id";
 for (const n of ["categories","plans"]) {
   const c=new Collection({type:"base",name:n,listRule:own,viewRule:own,createRule:own,fields:[
   {name:"user_id",type:"relation",collectionId:p.id,required:true,maxSelect:1}]});app.save(c);
 }
 const ct=app.findCollectionByNameOrId("categories"), pl=app.findCollectionByNameOrId("plans");
 const r=new Collection({type:"base",name:"records",listRule:own,viewRule:own,createRule:own+" && title != 'NoCreate'",updateRule:own+" && title != 'NoUpdate'",fields:[
 {name:"user_id",type:"relation",collectionId:p.id,required:true,maxSelect:1},
 {name:"record_id",type:"text",required:true},{name:"start_time",type:"date",required:true},
 {name:"end_time",type:"date"},{name:"status",type:"select",values:["running","stopped","completed"],maxSelect:1},
 {name:"title",type:"text"},{name:"note",type:"text"},{name:"external_kind",type:"text"},{name:"sleep_source",type:"text"},{name:"category_id",type:"relation",collectionId:ct.id,maxSelect:1},
 {name:"category_link",type:"relation",collectionId:ct.id,maxSelect:1},
 {name:"source_plan_id",type:"relation",collectionId:pl.id,maxSelect:1},
 {name:"updated",type:"autodate",onCreate:true,onUpdate:true}]});app.save(r);
 r.fields.add(new RelationField({name:"parent_id",collectionId:r.id,maxSelect:1}));app.save(r);
},()=>{});'''
START = "/api/lifeos/record-handoff/start"
STOP = "/api/lifeos/record-handoff/stop"
ROWS = "/api/collections/records/records"

def check(root):
    hooks, mig, data = [root/s for s in ("hooks","migrations","data")]
    hooks.mkdir(); mig.mkdir()
    for path in (ROOT/"pb_hooks").glob("records.interval_sanitize*"):
        shutil.copy(path,hooks)
    # Synthetic equivalent of the provider's existing server-side app.save
    # (not a REST edit). No connection to Xiaomi or production data.
    (hooks/"fixture_provider.pb.js").write_text("""routerAdd("POST","/fixture/provider/{id}",e=>{
        const r=e.app.findRecordById("records",e.request.pathValue("id"));
        r.set("sleep_source","xiaomi"); r.set("external_kind","sleep"); r.set("end_time", e.requestInfo().body.end_time); e.app.save(r);
        return e.json(200,r.publicExport());
    });""")
    shutil.copy(ROOT/"pb_migrations/1797800001_record_handoff_provenance.js",mig)
    shutil.copy(ROOT/"pb_migrations/1797800002_primary_interval_barrier.js",mig)
    (mig/"1700000000_fixture.js").write_text(FIXTURE)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0)); port=sock.getsockname()[1]
    url=f"http://127.0.0.1:{port}"
    def http(path,body=None,token=None,method=None):
        headers={"Content-Type":"application/json"}
        if token: headers["Authorization"]=token
        req=request.Request(url+path, data=None if body is None else json.dumps(body).encode(),headers=headers,method=method)
        try:
            with request.urlopen(req,timeout=10) as res: return res.status,json.load(res)
        except error.HTTPError as ex: return ex.code,json.load(ex)
    def api(path,body=None,token=None,method=None,code=200):
        status,reply=http(path,body,token,method)
        assert status==code,(path,status,code,reply)
        return reply
    def profile(n):
        login=f"test{n}@example.com";pw="test-only-secret"
        pid=api("/api/collections/profiles/records",dict(email=login,password=pw,passwordConfirm=pw))["id"]
        tok=api("/api/collections/profiles/auth-with-password",dict(identity=login,password=pw))["token"]
        return pid,tok
    def add(who,key,start,*,hint="",code=200,**fields):
        uid,auth=who
        return api(START,{"record":{"user_id":uid,"record_id":key,"status":"running","start_time":start,**fields},
                         "predecessorId":hint},auth,code=code)
    def get(who,r):
        return api(ROWS+"/"+r["id"],token=who[1])
    def patch(who,r,body,code=200):
        return api(ROWS+"/"+r["id"],body,who[1],"PATCH",code)
    def plain(who,key,start,**extra):
        return api(ROWS,{"user_id":who[0],"record_id":key,"status":"running","start_time":start,**extra},who[1])
    def state(who,row,end=None):
        actual=get(who,row)
        assert (actual["end_time"],actual["status"])==(end or "", "stopped" if end else "running"),actual
    # Deliberately retain subsecond boundaries and cross UTC midnight.
    at=["2026-12-20 23:56:04.017Z","2026-12-21 00:00:12.123Z","2026-12-21 00:05:53.456Z","2026-12-21 00:08:00.789Z"]
    with (root/"log").open("w+") as log:
        proc=subprocess.Popen([os.environ.get("POCKETBASE_BIN","pocketbase"),"serve","--http",f"127.0.0.1:{port}","--dir",str(data),
            "--hooksDir",str(hooks),"--migrationsDir",str(mig),"--hooksWatch=false","--dev"],stdout=log,stderr=subprocess.STDOUT)
        try:
            for i in range(100):
                try: api("/api/health");break
                except OSError:
                    if proc.poll() is not None or i==99: raise
                    time.sleep(.1)
            a,b,c,d,e,f,g,h=[profile(i) for i in range(8)]
            api(START,{},code=401)
            for person,order in ((a,[1,2]),(b,[2,1])):
                x=add(person,"work",at[0])["record"]
                rows={}
                for i in order:
                    response=add(person,["work","lunch","call"][i],at[i],hint=x["id"])
                    assert not response["replayed"]
                    rows[i]=response["record"]
                state(person,x,at[1]); state(person,rows[1],at[2]);state(person,rows[2])
                again=add(person,"lunch",at[1])
                assert again["replayed"] and again["record"]["id"]==rows[1]["id"] and again["record"]["end_time"]==at[2]
                assert x["id"] in [r["id"] for r in again["updatedRecords"]]
                # A stale start for the same stable identity is a read-only
                # receipt, even if its capture differs from the stored start.
                stale=add(person,"lunch",at[3])
                assert stale["replayed"] and stale["record"]["id"]==rows[1]["id"]
                assert stale["record"]["start_time"]==at[1]
                state(person,x,at[1]);state(person,rows[1],at[2]);state(person,rows[2])
            # Concurrent independent requests from two devices, first without
            # and then with a common predecessor. Equal starts use business id.
            def race(person, first=None):
                gate=threading.Barrier(2)
                def do(i):
                    gate.wait()
                    return add(person,["b","c"][i],at[1+i],hint=first["id"] if first else "")["record"]
                with concurrent.futures.ThreadPoolExecutor(2) as pool:
                    r=list(pool.map(do,[0,1]))
                if first: state(person,first,at[1])
                state(person,r[0],at[2]);state(person,r[1])
            race(c);race(d,add(d,"a",at[0])["record"])
            same=add(c,"d",at[2])["record"];state(c,same)
            # User's observed case: a pending 14:10 start must shorten the
            # one preceding 14:00 activity, despite its manually set 14:30
            # end. These timestamps are UTC for UTC+03:00 local times.
            actual=["2026-12-21 11:00:00.000Z","2026-12-21 11:10:00.000Z",
                    "2026-12-21 11:30:00.000Z","2026-12-21 12:00:00.000Z"]
            first=add(e,"manual",actual[0],title="Keep previous metadata")["record"]
            patch(e,first,dict(end_time=actual[2],status="stopped"))
            future=add(e,"following",actual[3])["record"]
            add(e,"queued-draft",actual[1],user_id=a[0],code=403)
            # If creating the new row is rejected, the handoff does not leave
            # the previous manual end shortened or a partial new row behind.
            add(e,"queued-draft",actual[1],title="NoCreate",code=403)
            state(e,first,actual[2]);state(e,future)
            assert len(api(ROWS,token=e[1])["items"])==2
            response=add(e,"queued-draft",actual[1],hint=first["id"])
            inserted=response["record"]
            assert not response["replayed"] and inserted["record_id"]=="queued-draft"
            assert [r["id"] for r in response["updatedRecords"]]==[first["id"],future["id"]]
            state(e,first,actual[1]);state(e,inserted,actual[3]);state(e,future)
            assert get(e,first)["title"]=="Keep previous metadata"
            # Replay must not retrim a later explicit edit, add a duplicate,
            # or restore the original time of the already stored new activity.
            shortened="2026-12-21 11:05:00.000Z"
            patch(e,first,dict(end_time=shortened))
            again=add(e,"queued-draft",actual[1],hint=first["id"])
            assert again["replayed"] and again["record"]["id"]==inserted["id"]
            assert len(api(ROWS,token=e[1])["items"])==3
            state(e,first,shortened);state(e,inserted,actual[3]);state(e,future)
            # Device B edits the committed start; device A lost its POST
            # response and resends its old captured instant. Acknowledging
            # this old request must not overwrite any server interval.
            moved="2026-12-21 11:12:00.000Z"
            patch(e,inserted,dict(start_time=moved))
            before=[get(e,row) for row in (first,inserted,future)]
            replay=add(e,"queued-draft",actual[1],hint=first["id"])
            assert replay["replayed"] and replay["record"]["id"]==inserted["id"]
            assert replay["record"]["start_time"]==moved
            assert [get(e,row) for row in (first,inserted,future)]==before
            # The next durable start in the queue can now proceed.
            queued=add(e,"next-durable-start",actual[2])["record"]
            state(e,first,shortened);state(e,inserted,actual[2])
            state(e,queued,actual[3]);state(e,future)
            assert len(api(ROWS,token=e[1])["items"])==4
            # Two authenticated devices, one lost response followed by eight
            # offline captures. The server already has a later running row.
            mobile=profile(18)
            web=(mobile[0],api("/api/collections/profiles/auth-with-password",
                dict(identity="test18@example.com",password="test-only-secret"))["token"])
            batch_times=[f"2026-12-22 12:{i:02d}:00.000Z" for i in range(10,19)]
            base=add(web,"before-batch","2026-12-22 12:00:00.000Z")["record"]
            original=add(mobile,"offline-0",batch_times[0])["record"]
            latest=add(web,"web-latest","2026-12-22 12:30:00.000Z")["record"]
            edited="2026-12-22 12:10:30.000Z"
            patch(web,original,dict(start_time=edited,title="edited on web"))
            committed=add(mobile,"offline-0",batch_times[0])
            assert committed["replayed"] and committed["record"]["id"]==original["id"]
            assert committed["record"]["start_time"]==edited
            assert committed["record"]["title"]=="edited on web"
            backlog=[add(mobile,f"offline-{i}",start)["record"]
                     for i,start in enumerate(batch_times[1:],1)]
            for i,row in enumerate(backlog):
                end=batch_times[i+2] if i+2<len(batch_times) else latest["start_time"]
                state(web,row,end)
            state(web,base,batch_times[0]);state(web,original,batch_times[1]);state(web,latest)
            assert len(api(ROWS,token=mobile[1])["items"])==11
            assert add(mobile,"offline-8",batch_times[-1])["replayed"]
            assert len(api(ROWS,token=web[1])["items"])==11

            # A direct explicit stop edit still cannot overlap the next start.
            patch(e,first,dict(end_time=actual[2]),code=409);state(e,first,shortened)

            # Receipt order (including a very old draft between two newer
            # records) cannot change final chronological placement. A manual
            # save of the existing end at the same time is still a valid edit.
            for person,order in ((f,[1,2]),(profile(11),[2,1])):
                old=add(person,"a",at[0])["record"]
                next_row=add(person,"d",at[3])["record"]
                patch(person,old,dict(end_time=at[3]))
                result={}
                for i in order:
                    result[i]=add(person,["a","b","c","d"][i],at[i],hint=old["id"])["record"]
                state(person,old,at[1]);state(person,result[1],at[2])
                state(person,result[2],at[3]);state(person,next_row)
                patch(person,old,dict(end_time=at[2]),code=409);state(person,old,at[1])
            # If the predecessor is not running and has no end, there is no
            # valid interval to shorten. Do not repair malformed history here.
            missing=profile(12)
            api(ROWS,{"user_id":missing[0],"record_id":"unknown","start_time":at[0],"status":"stopped"},missing[1],code=400)
            state(missing,add(missing,"draft",at[1])["record"])
            # A child with an identical business key is not a primary start
            # receipt. Never acknowledge or mutate the wrong kind of record.
            child_owner=profile(17)
            root_row=add(child_owner,"parent",at[0])["record"]
            child_row=plain(child_owner,"child-only",at[1],parent_id=root_row["id"])
            add(child_owner,"child-only",at[2],code=409)
            state(child_owner,root_row);state(child_owner,child_row)

            # Direct old-client root POST follows the same transactional rule.
            direct=plain(g,"old",at[0]); child=plain(g,"child",at[1],parent_id=direct["id"])
            direct2=plain(g,"new",at[2]);state(g,direct,at[2]);state(g,child)
            directMid=plain(g,"middle",at[1]);state(g,direct,at[1]);state(g,directMid,at[2]);state(g,direct2)
            # The old 2767 PATCH→POST client must interoperate with a
            # delayed start in the atomic API; a plain POST can likewise split.
            legacy=profile(9); old=plain(legacy,"work",at[0])
            patch(legacy,old,dict(end_time=at[2],status="stopped"))
            latest=plain(legacy,"call",at[2])
            pending=add(legacy,"lunch",at[1])["record"]
            state(legacy,old,at[1]);state(legacy,pending,at[2]);state(legacy,latest)
            legacy_delayed=profile(13)
            old2=add(legacy_delayed,"work",at[0])["record"]
            patch(legacy_delayed,old2,dict(end_time=at[2],status="stopped"))
            plain_pending=plain(legacy_delayed,"delayed",at[1])
            state(legacy_delayed,old2,at[1]);state(legacy_delayed,plain_pending)
            # Simultaneous queued starts, both overlapping a previously
            # manual ended activity, serialize and keep each exact boundary.
            manual_race=profile(14)
            oldest=add(manual_race,"oldest",at[0])["record"]
            patch(manual_race,oldest,dict(end_time=at[3],status="stopped"))
            gate=threading.Barrier(2)
            def race_manual(i):
                gate.wait()
                return add(manual_race,["b","c"][i],at[i+1])["record"]
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                mid1,mid2=pool.map(race_manual,[0,1])
            state(manual_race,oldest,at[1]);state(manual_race,mid1,at[2]);state(manual_race,mid2)
            # Same business id can race before either client sees an ACK.
            replay_owner=profile(10);gate=threading.Barrier(2)
            def duplicate(_):
                gate.wait();return add(replay_owner,"once",at[0])
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                duplicates=list(pool.map(duplicate,[0,1]))
            assert duplicates[0]["record"]["id"]==duplicates[1]["record"]["id"]
            assert sorted([d["replayed"] for d in duplicates])==[False,True]
            # Plain completed/child POSTs also race on the same business id.
            # Native REST stays compatible: the second write receives 409 and
            # the retry client confirms the unique already persisted row.
            plain_owner=profile(16)
            parent=plain(plain_owner,"parent",at[0])
            for key,extra in (("completed-once",dict(status="completed",end_time=at[2])),
                              ("child-once",dict(parent_id=parent["id"]))):
                gate=threading.Barrier(2)
                def duplicate_plain(_):
                    gate.wait()
                    return http(ROWS,{"user_id":plain_owner[0],"record_id":key,
                        "start_time":at[1],"status":"running",**extra},plain_owner[1])
                with concurrent.futures.ThreadPoolExecutor(2) as pool:
                    attempts=list(pool.map(duplicate_plain,[0,1]))
                assert sorted(status for status,_ in attempts)==[200,409],attempts
                result=api(ROWS+"?filter="+parse.quote('record_id = "'+key+'"'),token=plain_owner[1])
                assert result["totalItems"]==1,result
            # A delayed explicit stop cannot re-extend a timer another device
            # already closed. An earlier captured stop may shorten only a
            # still-proven automatic boundary, never a later manual edit.
            stopped_owner=profile(15)
            first=add(stopped_owner,"stop-first",at[0])["record"]
            following=add(stopped_owner,"stop-following",at[2])["record"]
            def stop_request(person,row,end,code=200):
                return api(STOP,{"recordId":row["id"],"businessId":row["record_id"],"endTime":end},person[1],code=code)
            assert stop_request(stopped_owner,first,at[3])["replayed"]
            state(stopped_owner,first,at[2]);state(stopped_owner,following)
            assert not stop_request(stopped_owner,first,at[1])["replayed"]
            state(stopped_owner,first,at[1]);state(stopped_owner,following)
            assert stop_request(stopped_owner,first,at[0])["replayed"]
            patch(stopped_owner,first,dict(end_time=at[0]))
            assert stop_request(stopped_owner,first,at[1])["replayed"]
            state(stopped_owner,first,at[0])
            assert not stop_request(stopped_owner,following,at[3])["replayed"]
            state(stopped_owner,following,at[3])
            assert stop_request(stopped_owner,following,at[2])["replayed"]
            state(stopped_owner,following,at[3])
            stop_request(a,first,at[1],code=404)
            api(STOP,{},code=401)
            # Owner and collection API rules (including other linked owners).
            add(a,"foreign",at[3],user_id=b[0],code=403)
            add(a,"deniedcreate",at[3],title="NoCreate",code=403)
            blocked=add(h,"locked",at[0],title="NoUpdate")["record"]
            add(h,"cannotclose",at[1],code=403);state(h,blocked)
            stop_request(h,blocked,at[1],code=403);state(h,blocked)
            api(ROWS,{"user_id":h[0],"record_id":"legacy-denied","start_time":at[1],"status":"running"},h[1],code=403)
            state(h,blocked)
            provider_owner=profile(118)
            provider=api(ROWS,{"user_id":provider_owner[0],"record_id":"provider","start_time":at[1],"end_time":at[2],"status":"completed"},provider_owner[1])
            plain(provider_owner,"after-provider",at[2])
            imported=api("/fixture/provider/"+provider["id"],{"end_time":at[3]})
            assert imported["end_time"]==at[2] and imported["status"]=="completed"
            # Provider revisions may extend when there is no later overlap.
            provider_free=profile(119)
            night=plain(provider_free,"night",at[0],status="completed",end_time=at[1])
            imported=api("/fixture/provider/"+night["id"],{"end_time":at[2]})
            assert imported["end_time"]==at[2] and imported["status"]=="completed"
            foreignplan=api("/api/collections/plans/records",{"user_id":b[0]},b[1])
            foreigncat=api("/api/collections/categories/records",{"user_id":b[0]},b[1])
            add(a,"foreignplan",at[3],source_plan_id=foreignplan["id"],code=403)
            add(a,"foreigncat",at[3],category_id=foreigncat["id"],code=403)
            add(a,"spoof",at[3],external_source="forged",code=400)
            # REST create/update must not associate owned rows with foreign
            # parents, sources or category relations, or transfer ownership.
            own_row=api(ROWS,{"user_id":a[0],"record_id":"owned-plain","status":"completed",
                              "start_time":at[0],"end_time":at[1]},a[1])
            foreign_parent=api(ROWS,{"user_id":b[0],"record_id":"foreign-parent","status":"completed",
                                  "start_time":at[0],"end_time":at[1]},b[1])
            for relation,value in (("source_plan_id",foreignplan["id"]),("category_id",foreigncat["id"]),
                                   ("category_link",foreigncat["id"]),("parent_id",foreign_parent["id"])):
                api(ROWS,{"user_id":a[0],"record_id":"blocked-"+relation,"status":"completed",
                          "start_time":at[0],"end_time":at[1],relation:value},a[1],code=403)
                patch(a,own_row,{relation:value},code=403)
            patch(a,own_row,{"user_id":b[0]},code=403)
            assert get(a,own_row)["user_id"]==a[0]
            patch(a,own_row,{"record_id":"different-identity"},code=409)
            gate=threading.Barrier(2)
            def metadata_patch(body):
                gate.wait();return patch(a,own_row,body)
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                list(pool.map(metadata_patch,[{"title":"New title"},{"note":"New note"}]))
            final=get(a,own_row)
            assert final["title"]=="New title" and final["note"]=="New note",final


            # Three production failure classes: completed offline creates,
            # start edits crossing an existing predecessor, and raw late
            # stops/updates. Same boundaries, reversed arrival, no duplicates.
            regression=profile(120)
            later=add(regression,"later",at[2])["record"]
            older=plain(regression,"older",at[0],status="stopped",end_time=at[3])
            state(regression,older,at[2])
            patch(regression,later,dict(start_time=at[1]),code=409)
            state(regression,older,at[2]);state(regression,later)
            middle=plain(regression,"middle",at[1],status="completed",end_time=at[3])
            state(regression,older,at[1])
            assert get(regression,middle)["end_time"]==at[2]
            # Direct SQLite cannot bypass app hooks to insert or widen.
            rawdb=sqlite3.connect(data/"data.db")
            for sql,args in (
                ("INSERT INTO records(id,user_id,record_id,start_time,end_time,status) VALUES(?,?,?,?,?,?)",
                 ("directbad000001",regression[0],"raw",at[0],at[3],"stopped")),
                ("UPDATE records SET end_time=? WHERE id=?",(at[3],older["id"])),
                ("UPDATE records SET start_time=? WHERE id=?",(at[0],later["id"])),
            ):
                try:
                    rawdb.execute(sql,args)
                    raise AssertionError("SQLite accepted overlapping write")
                except sqlite3.IntegrityError as exc:
                    assert "primary interval overlap" in str(exc),exc
                finally: rawdb.rollback()
            # Simulate legacy damage already present before migration using
            # a disposable fixture only. In prod the trigger is never removed.
            old=profile(121)
            first=add(old,"first",at[0])["record"]
            second=add(old,"second",at[1])["record"]
            guard=rawdb.execute("SELECT sql FROM sqlite_master WHERE name='lifeos_primary_interval_update'").fetchone()[0]
            rawdb.execute("DROP TRIGGER lifeos_primary_interval_update")
            rawdb.execute("UPDATE records SET end_time='',status='running' WHERE id=?",(first["id"],))
            rawdb.execute(guard);rawdb.commit()
            patch(old,first,dict(end_time=at[3],status="stopped"))
            state(old,first,at[1]);state(old,second)
            # Even direct conditional stop of a preexisting corrupt open row
            # must cap at its chronological successor, not stop-all time.
            rawdb.execute("DROP TRIGGER lifeos_primary_interval_update")
            rawdb.execute("UPDATE records SET end_time='',status='running' WHERE id=?",(first["id"],))
            rawdb.execute(guard);rawdb.commit()
            stop_request(old,first,at[3]);state(old,first,at[1])
            assert not rawdb.execute("SELECT a.id,b.id FROM records a JOIN records b ON a.user_id=b.user_id AND a.id<b.id WHERE a.user_id IN (?,?) AND a.parent_id='' AND b.parent_id='' AND (a.end_time='' OR a.end_time>a.start_time) AND (b.end_time='' OR b.end_time>b.start_time) AND (a.end_time='' OR b.start_time<a.end_time) AND (b.end_time='' OR a.start_time<b.end_time)",(regression[0],old[0])).fetchall()
            print("PASS database barrier: completed replay, manual move, legacy late stops, direct SQL, provider revision, exact touching")
            # Room for a long archive, plus write-failure rollback.
            db=sqlite3.connect(data/"data.db")
            from datetime import datetime, timedelta, timezone
            archive_base=datetime(2020,1,1,tzinfo=timezone.utc)
            iso=lambda t:t.strftime("%Y-%m-%d %H:%M:%S.000Z")
            db.executemany("INSERT INTO records (id,user_id,record_id,start_time,end_time,status) VALUES (?,?,?,?,?,'stopped')",
                [(f"fixture{i:08d}",a[0],str(i),iso(archive_base+timedelta(minutes=i)),iso(archive_base+timedelta(minutes=i+1))) for i in range(2101)])
            db.commit()
            new=add(a,"after-archive",at[3])["record"];state(a,new)
            assert db.execute("SELECT COUNT(*) FROM records WHERE record_id GLOB '[0-9]*' AND end_time>start_time AND julianday(end_time)-julianday(start_time) BETWEEN 0.00069 AND 0.00070").fetchone()[0]==2101
            query="SELECT id FROM records WHERE user_id=? AND parent_id='' AND (start_time,record_id,id) < (?,?,?) AND start_time<>'' ORDER BY start_time DESC,record_id DESC,id DESC LIMIT 1"
            plan=str(db.execute("EXPLAIN QUERY PLAN "+query,(a[0],at[2],"b",new["id"])).fetchall())
            assert "SEARCH" in plan and "idx_lifeos_handoff_neighbors_v2" in plan and "TEMP B-TREE" not in plan,plan
            db.execute("CREATE TRIGGER fixture_fail BEFORE INSERT ON records WHEN NEW.record_id='fault' BEGIN SELECT RAISE(ABORT,'fixture');END;");db.commit()
            status,_=http(START,{"record":{"user_id":a[0],"record_id":"fault","status":"running","start_time":"2026-12-21 01:00:00.000Z"}},a[1])
            assert status>=400;state(a,new)
            assert not db.execute("SELECT id FROM records WHERE record_id IN ('fault','deniedcreate','cannotclose')").fetchall()
            print("PASS PocketBase: authenticated handoff, forward/reverse, midnight/milliseconds, simultaneous new starts, shared predecessor, replay, manual overlap placement, edited-start receipts, nine queued starts, direct edits, unreachable predecessor conflict, legacy mixed clients, rollback, owner isolation, access rules, legacy create, 2101 untouched rows, bounded index seek")
        except Exception:
            log.flush(); print((root/"log").read_text()[-7000:]); raise
        finally:
            proc.terminate();proc.wait(timeout=10)

if __name__=="__main__":
    with tempfile.TemporaryDirectory() as work: check(Path(work))
