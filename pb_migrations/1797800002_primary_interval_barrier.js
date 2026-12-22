// Final SQLite guard shared by all entry points, including raw DB writes.
// Indexed end-time range and partial open index avoid walking old history
// when a new current activity starts. Half-open intervals permit touching.
migrate((app) => {
    app.db().newQuery("CREATE INDEX idx_lifeos_primary_end_guard ON records(user_id,end_time,start_time) WHERE parent_id='' AND start_time<>'' AND end_time<>''").execute();
    app.db().newQuery("CREATE INDEX idx_lifeos_primary_open_guard ON records(user_id,start_time) WHERE parent_id='' AND start_time<>'' AND end_time=''").execute();
    const primary="NEW.parent_id='' AND NEW.user_id<>'' AND NEW.start_time<>''";
    const shape="(NEW.end_time<>'' AND NEW.end_time<NEW.start_time) OR (NEW.end_time='' AND NEW.status<>'running') OR (NEW.end_time<>'' AND NEW.status='running')";
    const overlap="(NEW.end_time='' OR NEW.end_time>NEW.start_time) AND ("+
        "EXISTS(SELECT 1 FROM records r INDEXED BY idx_lifeos_primary_end_guard WHERE r.user_id=NEW.user_id AND r.parent_id='' AND r.start_time<>'' AND r.end_time<>'' AND r.id<>NEW.id AND r.end_time>NEW.start_time AND r.end_time>r.start_time AND (NEW.end_time='' OR r.start_time<NEW.end_time)) OR "+
        "EXISTS(SELECT 1 FROM records r INDEXED BY idx_lifeos_primary_open_guard WHERE r.user_id=NEW.user_id AND r.parent_id='' AND r.start_time<>'' AND r.end_time='' AND r.id<>NEW.id AND (NEW.end_time='' OR r.start_time<NEW.end_time)))";
    app.db().newQuery("CREATE TRIGGER lifeos_primary_interval_insert BEFORE INSERT ON records WHEN "+primary+" BEGIN SELECT CASE WHEN "+shape+" THEN RAISE(ABORT,'invalid primary interval') WHEN "+overlap+" THEN RAISE(ABORT,'primary interval overlap') END; END").execute();
    // Existing legacy corruption is a separate reviewed repair. A strict
    // contraction can never create overlap; allow it to reduce a legacy
    // interval without requiring every other corrupt row to change at once.
    const contraction="OLD.user_id=NEW.user_id AND OLD.parent_id='' AND OLD.start_time<>'' AND NEW.start_time>=OLD.start_time AND (OLD.end_time='' OR (NEW.end_time<>'' AND NEW.end_time<=OLD.end_time))";
    app.db().newQuery("CREATE TRIGGER lifeos_primary_interval_update BEFORE UPDATE OF user_id,parent_id,start_time,end_time,status ON records WHEN "+primary+" AND (OLD.user_id IS NOT NEW.user_id OR OLD.parent_id IS NOT NEW.parent_id OR OLD.start_time IS NOT NEW.start_time OR OLD.end_time IS NOT NEW.end_time OR OLD.status IS NOT NEW.status) BEGIN SELECT CASE WHEN "+shape+" THEN RAISE(ABORT,'invalid primary interval') WHEN NOT("+contraction+") AND "+overlap+" THEN RAISE(ABORT,'primary interval overlap') END; END").execute();
}, (app) => {
    app.db().newQuery("DROP TRIGGER IF EXISTS lifeos_primary_interval_update").execute();
    app.db().newQuery("DROP TRIGGER IF EXISTS lifeos_primary_interval_insert").execute();
    app.db().newQuery("DROP INDEX IF EXISTS idx_lifeos_primary_open_guard").execute();
    app.db().newQuery("DROP INDEX IF EXISTS idx_lifeos_primary_end_guard").execute();
});
