# LIFE OS: parallel web clients

Baseline production main: d685cdc2159e826437c4be8c07988b85d3f4cb0e. No changes to Flutter, existing deployed web, Android signing, PocketBase or data migrations.

## Layout
- `vue/`: Vue 3 client, independent build.
- `intraweb/`: actual IWML and IntraWeb.Code source, not a renamed HTML demo. IntraWeb 17 FE runtime is required and not bundled.
- `shared/`: framework-independent draft model, design tokens, source-linked screen register and parity tests.

The first increment is a **plain-text note editing prototype** using a shared synthetic NoteDocument v2 fixture. It is not the approved full editor, nor a production client. The original HTML B1 is the design reference: `cfdd8e3a2ccd469cd82c236e497460ccbd30670d:design-ideas/notes-editors.html`. The refined HTML-first implementation remains on `design/html-first-editor`. Port its approved interactions, do not redesign. Rich blocks, formatting, media, ordering, note library, plan/record editors, server sync and other screens remain open.

## Rules
- Both clients consume common contracts; no independent database, schema, backend or business rules.
- Read AGENTS.md, architecture, UX and task-specific contracts before each port. Preserve optimistic feedback within 100ms, durable outboxes, owner checks, profile timezone, recurring history and system-ID distinctions. Shared JS draft store here is test-only; never interpret its localStorage as production durability.
- Use one shared deterministic fixture/test set; isolated storage namespace per test client. No real user data in public previews.
- Screen is accepted only with design, interaction, data roundtrip, offline recovery and performance evidence. A placeholder or compilation does not count.
- First registry includes 29 named destinations and 26 unclassified source-file candidates. Audit actual shell routing, dialogs, roles, responsive states, health/voice and device-only functions before claiming completeness.
- Use different preview URLs; no production publication, migration or APK change until approved. Only deploy independently after checks.

## Run
From repository root: `node web-versions/prepare.mjs`, `node --test web-versions/shared/notes.test.mjs`.
Vue: `cd web-versions/vue && npm install && npm run dev` / `npm run build`.
IntraWeb: open `web-versions/intraweb` with official IW17 FE extension and run using its configured development server; loader expects official runtime at /IW17/IntraWeb/IntraWeb.js. Confirm current SDK configuration, generated files and build API rather than assuming them. `Index.iwml` and `Index.js` are written against official examples but not runtime-verified. No mock runtime.
Docs: https://www.atozed.com/docs/iw17/intraweb-extension-project.html and https://www.atozed.com/docs/iw17/project-deployment.html.

## Next acceptance slices
1. Runtime verification of the same note fixture in both clients; keyboard/scroll profiling.
2. Canonical full note editor and notes library, then record and plan editor.
3. Shell routes, Timeline, Plans/Time View, calendar, lists, statistics, Paths.
4. Settings, categories/tags, profile/auth, sync and remaining inventory including device adapters.
5. Authenticated test-server compatibility and cross-client synchronization; compare equivalent functionality, not development package sizes.
