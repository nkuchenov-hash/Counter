// No backfill or repair. A previously saved finite end has no provenance and
// must be treated as manual. Only this app's new automatic stops are tracked.
migrate((app) => {
    app.db().newQuery("CREATE TABLE lifeos_handoff_auto_ends (id TEXT PRIMARY KEY NOT NULL REFERENCES records(id) ON DELETE CASCADE,user_id TEXT NOT NULL,start_time TEXT NOT NULL,end_time TEXT NOT NULL)").execute();
    app.db().newQuery("CREATE INDEX idx_lifeos_handoff_neighbors_v2 ON records(user_id,parent_id,start_time,record_id,id)").execute();
    app.db().newQuery("CREATE INDEX idx_lifeos_handoff_identity_v2 ON records(user_id,record_id)").execute();
    app.db().newQuery("CREATE TRIGGER lifeos_handoff_invalidate_end AFTER UPDATE ON records WHEN OLD.user_id IS NOT NEW.user_id OR OLD.parent_id IS NOT NEW.parent_id OR OLD.record_id IS NOT NEW.record_id OR OLD.start_time IS NOT NEW.start_time OR OLD.end_time IS NOT NEW.end_time OR OLD.status IS NOT NEW.status BEGIN DELETE FROM lifeos_handoff_auto_ends WHERE id=NEW.id; END").execute();
}, (app) => {
    app.db().newQuery("DROP TRIGGER IF EXISTS lifeos_handoff_invalidate_end").execute();
    app.db().newQuery("DROP INDEX IF EXISTS idx_lifeos_handoff_neighbors_v2").execute();
    app.db().newQuery("DROP INDEX IF EXISTS idx_lifeos_handoff_identity_v2").execute();
    app.db().newQuery("DROP TABLE IF EXISTS lifeos_handoff_auto_ends").execute();
});
