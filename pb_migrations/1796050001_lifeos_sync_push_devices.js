/// <reference path="../pb_data/types.d.ts" />
// Private, derived device registration metadata. No direct collection API.
migrate((app) => {
  app.db().newQuery("CREATE TABLE lifeos_sync_push_devices (installation TEXT NOT NULL, provider TEXT NOT NULL CHECK(provider IN ('rustore','fcm')), owner TEXT NOT NULL, token TEXT NOT NULL, last_seen INTEGER NOT NULL, PRIMARY KEY(installation,provider), UNIQUE(provider,token))").execute();
  app.db().newQuery("CREATE INDEX lifeos_sync_push_owner ON lifeos_sync_push_devices(owner,last_seen)").execute();
}, (app) => {
  app.db().newQuery("DROP TABLE IF EXISTS lifeos_sync_push_devices").execute();
});
