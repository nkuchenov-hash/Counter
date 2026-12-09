# LIFE OS HTML-first editor migration

Use the approved HTML source at cfdd8e3a2ccd469cd82c236e497460ccbd30670d as the actual UI. No Flutter or canvas renderer in this web build. Do not regenerate the visual design.

## Scope of this first increment
- Build unchanged reference and derived editor as separate deployable static pages.
- Persist browser-local drafts in IndexedDB with debounced writes; no scroll handler performs persistence.
- Compare real scroll travel, browser callback cadence and process CPU against the same approved reference; reject publication on regression.
- Check reload persistence for text and checkboxes.

## Not yet implemented
- Production document codec: stable block IDs, inline marks, full NoteDocument v2 round-trip, attachments, unsupported-block preservation.
- Server auth, synchronization, conflicts, real plan/record/category IDs, migrations.
- Full application routes, native platform packaging, notifications, integrations, offline application-shell caching.
- IntraWeb 17 FE integration is not assumed or ruled out. Keep the HTML/CSS and platform-neutral document contract independent of a framework.
- Prototype retains approved demo layout and demo entities. Do not use for real production data; local drafts are not backups and some metadata/actions are still demonstration-only.

Existing Flutter clients remain unchanged. No main-branch migration or production deployment is authorized by this experiment.
