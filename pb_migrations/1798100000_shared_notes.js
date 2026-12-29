/// <reference path="../pb_data/types.d.ts" />
// Private capability registry. It is not a PocketBase API collection.
migrate(app => {
    app.db().newQuery(`CREATE TABLE lifeos_shared_notes (
        note_id TEXT PRIMARY KEY REFERENCES plans(id) ON DELETE CASCADE,
        owner_id TEXT NOT NULL,
        read_key TEXT NOT NULL UNIQUE,
        edit_key TEXT NOT NULL,
        active INTEGER NOT NULL DEFAULT 1
    )`).execute();
}, app => {
    app.db().newQuery("DROP TABLE IF EXISTS lifeos_shared_notes").execute();
});
