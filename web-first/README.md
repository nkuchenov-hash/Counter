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

## HTML 2 visual refinements
- Port responsive desktop widths from Flutter v3.25: three actual columns, maximum 760 px per editor, unchanged CSS typography; small screens wrap instead of scaling.
- Bundle the repository Onest asset in both app and reference paths, preserve the original font licence.
- Port v3.20 category sheet lighter scrim and single root/child actions. Original HTML already contains the compact 140 px time wheels and v3.19 tag interaction.
- Thin native scrollbars, stable tags and nonwrapping tabs. 
- Browser tests verify Onest load and desktop geometry. Remaining visual differences are not considered resolved by this increment (Fluent category glyphs, focused line marker and keyboard/caret behavior need separate parity review).
