# Permanent multi-client product contract — 2026-12-11

Owner decision: Flutter, Vue and IntraWeb are permanent, equal LIFE OS clients. Not a competition or temporary migration. Independent projects and releases, one production PocketBase database and one user account/data identity.

## Meaning of identical
- Same screens, content, design tokens, typography, layout, responsive behavior, accessibility, actions, navigation and user-visible outcomes for the same platform form factor.
- Same business rules, server API, owner checks, stable IDs, UTC/profile-wall-time semantics, recurrence semantics and rich Notes format. Independent implementations; no cross-client runtime imports, code generation from another client's UI, or shared state package.
- Every supported operation in one client is available in all equivalent clients. Native-only features (Wear, Health Connect etc.) need explicit platform capability classification, not a silently missing screen.
- Each client has independent local offline storage and durable outbox. The server is canonical for committed data; local pending writes survive restart and reconcile without erasing newer changes. Never use public client credentials or service/admin tokens. No new PocketBase schema just to accommodate a client.
- User-facing design is identical; code structure and renderer need not be identical.
- A feature is product-complete only when every applicable client passes the same behavioral acceptance criteria, screenshots and performance thresholds. Track each client independently; don't mislabel a demo, placeholder, code-only implementation or syntax test as complete.

## Release gate
Use a dedicated non-production PocketBase instance with the existing schema, hooks and synthetic data before enabling production mutations. Test: create from Flutter, read from Vue/IW, update in each, observe on others; repeat for plan, record, note, category, tag, recurrent series, deletion and offline replay. Include two simultaneously editing clients; verify conflict handling and no silent overwrite. Auth/ownership and failures must be tested. Production changes to shared API must be backward compatible during rolling upgrades.

## Current increment
Both new clients have separate Notes prototypes and now separate read-only PocketBase transport adapters. They are intentionally not connected to production yet. Each adapter accepts an already authenticated profiles session, reads only owned plan/record rows by 15-character system ID, and retains the original JSON payload unchanged. Authentication, note domain/library filtering, legacy document normalization, UI integration, realtime subscriptions, writes, outbox and conflict handling are still open. No schema or production changes.
