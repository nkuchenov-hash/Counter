/// <reference path="../pb_data/types.d.ts" />
// Additive private SQLite change journal. Triggers execute within the exact
// transaction of every source write, including server hooks and raw SQL.
// No user data payloads or credentials are duplicated in the journal.
migrate((app) => {
  const exec = sql => app.db().newQuery(sql).execute();
  exec("CREATE TABLE lifeos_sync_meta (id INTEGER PRIMARY KEY CHECK(id=1), epoch TEXT NOT NULL)");
  exec("INSERT INTO lifeos_sync_meta(id,epoch) VALUES(1,lower(hex(randomblob(16))))");
  exec("CREATE TABLE lifeos_sync_clock (owner TEXT PRIMARY KEY, revision INTEGER NOT NULL CHECK(revision>=0))");
  exec("CREATE TABLE lifeos_sync_events (owner TEXT NOT NULL, revision INTEGER NOT NULL, domain TEXT NOT NULL, record_id TEXT NOT NULL, action TEXT NOT NULL CHECK(action IN ('upsert','delete')), PRIMARY KEY(owner,revision)) WITHOUT ROWID");
  exec("CREATE INDEX lifeos_sync_entity ON lifeos_sync_events(owner,domain,record_id,revision)");
  for (const domain of ["records","plans","tags","categories","profiles"]) {
    const owner = domain === "profiles" ? "id" : "user_id";
    const write = (which, action) => {
      const o = which + '."' + owner + '"';
      const id = which + '."id"';
      return "INSERT INTO lifeos_sync_clock(owner,revision) VALUES("+o+",1) ON CONFLICT(owner) DO UPDATE SET revision=revision+1;"+
        "INSERT INTO lifeos_sync_events(owner,revision,domain,record_id,action) SELECT "+o+",revision,'"+domain+"',"+id+",'"+action+"' FROM lifeos_sync_clock WHERE owner="+o+";"+
        "DELETE FROM lifeos_sync_events WHERE owner="+o+" AND revision <= (SELECT revision-4096 FROM lifeos_sync_clock WHERE owner="+o+") AND (SELECT revision % 128 FROM lifeos_sync_clock WHERE owner="+o+")=0;";
    };
    const valid = which => "length(coalesce("+which+'."'+owner+'",'+ "'')) > 0";
    exec('CREATE TRIGGER lifeos_sync_'+domain+'_insert AFTER INSERT ON "'+domain+'" WHEN '+valid("NEW")+' BEGIN '+write("NEW","upsert")+' END');
    exec('CREATE TRIGGER lifeos_sync_'+domain+'_update AFTER UPDATE ON "'+domain+'" WHEN '+valid("NEW")+' BEGIN '+write("NEW","upsert")+' END');
    exec('CREATE TRIGGER lifeos_sync_'+domain+'_delete AFTER DELETE ON "'+domain+'" WHEN '+valid("OLD")+' BEGIN '+write("OLD","delete")+' END');
    exec('CREATE TRIGGER lifeos_sync_'+domain+'_transfer AFTER UPDATE ON "'+domain+'" WHEN '+valid("OLD")+' AND OLD."'+owner+'" IS NOT NEW."'+owner+'" BEGIN '+write("OLD","delete")+' END');
  }
}, (app) => {
  const exec = sql => app.db().newQuery(sql).execute();
  for (const domain of ["records","plans","tags","categories","profiles"]) {
    for (const kind of ["insert","update","delete","transfer"]) {
      exec("DROP TRIGGER IF EXISTS lifeos_sync_"+domain+"_"+kind);
    }
  }
  // Rollback drops only derived journal state. Source tables are untouched.
  exec("DROP TABLE IF EXISTS lifeos_sync_events");
  exec("DROP TABLE IF EXISTS lifeos_sync_clock");
  exec("DROP TABLE IF EXISTS lifeos_sync_meta");
});
