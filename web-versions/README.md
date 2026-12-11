# LIFE OS: separate parallel web implementations

Owner decision 2026-12-11: Flutter, Vue and IntraWeb are permanent equal clients with identical user-visible design and functionality, using one PocketBase database. Vue and IntraWeb are NON-INTERSECTING implementations. See PARITY.md. Each owns its own domain models, state, business logic, CSS, components, tests, local storage, dependencies and build. No shared source package, runtime import, cross-client dependency or shared build preparation. They can diverge internally to use each platform's natural architecture.

- vue/ — self-contained Vue client.
- intraweb/ — self-contained IntraWeb 17 FE client (IWML + own JS/TS and official IWCL runtime).

Only external requirements are identical: existing PocketBase API/schema, data compatibility, approved LIFE OS design and behavior, acceptance criteria. Each keeps its own source-linked screen registry and tests. Existing Onest font is a product asset; preparation copies it independently into each app, never loads from the other client. No production writes or changes to Flutter, existing web deployment, APK or backend.

Current milestone: independent plain-text Notes prototypes; full design and functionality not yet ported. IntraWeb runtime unverified. Read each app's README. Do not claim acceptance from a compile or syntax check.
