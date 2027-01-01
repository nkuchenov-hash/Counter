# APP_STRUCTURE (Life OS)

Physical map of the Flutter application: what exists, which layer owns it, who may import it, and who must not.

**Package name:** `counter` — all Dart imports use `package:counter/...` (no relative imports).

---

## 0. Current status (2026-08-18)

| Item | Value |
| :--- | :--- |
| **Structure baseline** | Live `main`; guarded by Architecture Guard + documentation parity + repository hygiene + PocketBase schema parity |
| **Structure audit verdict** | **STRICT PARITY** — zero accepted structural drift; historical audit reports remain historical records only |
| **UI decomposition** | Pass 3 / 3B complete (shell, planning, timeline, lists, shared edit sheets, plan card) |
| **Brain decomposition** | Pass 4A–4D complete (`plans/*`, `records/*`, `categories/*`, `profile/*`) |
| **Diagnostics ownership** | Phase 2B (2026-07-22): runtime logs + kill switches under `lib/shared/diagnostics/`; plan duplicate log under `lib/data/plans/diagnostics/` (Brain); desktop voice pipeline under `lib/shared/voice/diagnostics/` |
| **Voice ownership** | Phase 2C (2026-07-22): shared Voice contracts/adapters under `lib/shared/voice/`; Brain execution under `lib/data/voice/`; desktop Flutter Voice UI under `lib/features/voice/`; settings under `features/settings/voice/`; Shell keeps `shell_voice_routing` |
| **Categories ownership** | Phase 2D (2026-07-23): shared presentation/tree/picker/visibility under `lib/shared/categories/`; Brain CRUD remains `lib/data/categories/`; manager UI under `lib/features/settings/categories/`; Lists owns `category_filter_tree_field.dart`; plan/record draft helpers under `features/shared/edit_sheet/category_edit_draft.dart` |
| **Category icon system** | Canonical category renderer with the existing **2,259-icon pinned Fluent Regular/Filled library**, 22 licensed missing everyday SVG concepts and offline bilingual search. The vocabulary covers every source token; both chooser and collection editor use the same ranked index. A single-grid collection supports one-tap add/remove/clear; previous saved icon IDs, artwork and preferences remain renderable. New outline-only artwork explicitly disables Fill. Supplement sources and licensing are pinned in scripts/manual/generate_category_icon_supplement.py and bundled assets/licenses/category-icons.txt. The approved optical geometry and source/runtime digests for the ten normalized Phosphor/Health/Hugeicons subjects are in `scripts/manual/category_icon_remaining_optics.json`, with optional exact source reproduction in `scripts/manual/category_icon_optical_geometry.py`. Historical [Heroicons mapping study](reports/HEROICONS_FLUENT_324_MAPPING.csv) is not part of runtime. |
| **Paths ownership** | 2026-08-18: durable revisions under dedicated PocketBase `paths` / `path_revisions`; domain in `lib/data/paths/`; the only Path → Planner boundary is `lib/data/plans/path_planner_bridge.dart`; shell owns navigation only |
| **Health / unfilled-time doc parity** | 2026-08-17: Health Connect sleep, cloud sleep, unfilled Timeline-gap detection/notifications and settings modules added to the canonical manifest after strict guard exposed post-audit drift |
| **Strict architecture guard** | Baseline 2026-07-17 cleanup **complete**: 63 → 0 (A=0, B=0); hygiene audit 2026-07-21; diagnostics Phase 2B + voice Phase 2C 2026-07-22; categories Phase 2D 2026-07-23 |
| **Detailed file guide** | [`docs/APP_STRUCTURE_DETAILED.md`](APP_STRUCTURE_DETAILED.md) — owner-readable **evidence-backed** EN/RU entry per tracked folder and file (role, necessity, confidence, deletion consequence); regenerate via `generate_app_structure_detailed.py` |
| **Project Knowledge pack** | [`docs/PROJECT_KNOWLEDGE_PACK.md`](PROJECT_KNOWLEDGE_PACK.md) — 14-doc upload checklist |
| **Prior parity report** | [`docs/reports/FINAL_STRUCTURE_PARITY_AND_DOC_CLEANUP_2026-07-03.md`](reports/FINAL_STRUCTURE_PARITY_AND_DOC_CLEANUP_2026-07-03.md) |
| **Final completeness (2G)** | [`docs/reports/FINAL_REPOSITORY_COMPLETENESS_AUDIT_2026-07-23.md`](reports/FINAL_REPOSITORY_COMPLETENESS_AUDIT_2026-07-23.md) — ordinary repo cleanup formally closed (docs-only; deferred feature scopes remain) |

Regenerate the detailed guide after large tree changes:

```powershell
python scripts/manual/generate_app_structure_detailed.py
.\scripts\manual\structure_scan.ps1
```

---

## 1. Layer model

| Layer | Path | Owns | May import | Must NOT import |
| :--- | :--- | :--- | :--- | :--- |
| **Entry** | `lib/main.dart`, `lib/app/shell/` | Boot, auth gate, form-factor shell navigation, cross-tab wiring | `data/`, `core/`, `shared/`, `features/`, `l10n/`, `services/` | — |
| **Brain** | `lib/data/` | PocketBase I/O, in-memory cache, optimistic UI, offline outboxes, domain models; Planning-domain diagnostics under `plans/diagnostics/`; Voice parser/domain/cloud STT under `voice/`; Path interpretation under `paths/` | `core/` (utilities only), `shared/` (time + diagnostics + voice + categories contracts), `services/` (device bridge), other `data/` | `features/` |
| **Shared time** | `lib/shared/time/` | Multi-consumer UTC/wall-clock, timezone catalog, app clock hooks, shared plan-time math used by Brain + UI | `core/` (utilities), `data/models.dart` (types only) | `features/`, `data/database_service.dart` |
| **Shared diagnostics** | `lib/shared/diagnostics/` | General runtime logs (`runtime_log`, `platform_log`, `startup_log`); performance metrics + kill-switch registry under `performance/` | `core/` (utilities), `data/models.dart` (types only) | `features/`, `data/database_service.dart` |
| **Shared Voice** | `lib/shared/voice/` | One Voice system: commands, recognition, routing contracts, reusable UI, platform adapters (desktop/mobile), diagnostics | `core/` (utilities), `shared/`, `data/models.dart` (types only where contracts need them) | `features/`, `data/voice/`, `data/database_service.dart`, `app/shell/` |
| **Shared Categories** | `lib/shared/categories/` | Reusable category presentation, tree, picker UI/models, local visibility prefs; narrow injected tree/create contracts | `core/` (utilities), `shared/`, `data/models.dart` (`CategoryRule` type only) | `features/`, `data/database_service.dart`, `app/shell/` |
| **Foundation** | `lib/core/` | Theme, tokens, shared widgets, desktop tray/main-window infrastructure | `core/`, `shared/` (time + diagnostics + voice + categories), `data/models.dart` (types only) | `features/`, `data/database_service.dart` |
| **UI modules** | `lib/features/` | Screens, sheets, feature-specific layout; first-class Paths under `paths/`; desktop Voice overlay UI under `voice/`; Voice + Categories settings under `settings/` | `data/`, `core/`, `shared/`, `l10n/`, `features/shared/` | other features except via `shared/` or explicit shell routing |
| **Localization** | `lib/l10n/` | Locale catalog and `t()` lookup | Flutter SDK only | `data/`, `features/` |
| **Device bridge** | `lib/services/` | OS capabilities without UI | `data/models.dart`, `shared/time/`, Flutter/plugins | `features/` |

### Import boundary summary

```
features  →  data, core, shared, l10n, services   ✓
data      →  core, shared, services, data         ✓
data      →  features                             ✗
shared    →  core, data/models.dart, shared       ✓
shared    →  features, database_service           ✗
core      →  data/models.dart, shared, core       ✓
core      →  features, database_service           ✗
services  →  data/models, shared/time, plugins    ✓
services  →  features                             ✗
l10n      →  (self + langs)                       ✓
main/app/shell → all layers                       ✓
```

**Brain rule:** `lib/data/database_service.dart` and its `part of` extensions are the only files that perform HTTP/PocketBase calls. Domain logic lives in focused repositories/services; `paths/path_repository.dart` delegates durable persistence to `paths/path_service.dart` (a DatabaseService part).

**Optimistic UI rule:** User mutations update local Brain cache first, notify UI, then sync PocketBase in the background (`database_service.dart` and its parts).

---

## 2. Shell injection (main → shared time / categories / core)

These abstractions stay free of Brain imports in the UI layer; `main.dart` and canonical `app/shell/app_shell.dart` wire them at runtime:

| Symbol | File | Wired from | Purpose |
| :--- | :--- | :--- | :--- |
| `AppClock` | `shared/time/app_clock.dart` | `main.dart` `_wireAppClock()` | Profile-timezone wall clock and tick stream for headers |
| `ProfileTimezoneActions` | `shared/time/profile_timezone_actions.dart` | `main.dart` `_wireProfileTimezoneActions()` | Profile timezone label, settings stream, and save hook for header picker |
| `PlanCategoryLookup` | `shared/categories/presentation/plan_category_lookup.dart` | `main.dart` `_wirePlanCategoryLookup()` | Category color, icon, breadcrumb for plan cards without importing Brain in widgets |
| `CategoryIconAccountSource` | `core/category_icon_system.dart` | `main.dart` `_wireCategorySharedContracts()` | Brain-owned semantic icon capture and exact-key observation, no core-to-Brain import |
| `CategoryTreeSource` / `CategoryPickerActions` | `shared/categories/picker/category_picker_contracts.dart` | `main.dart` `_wireCategorySharedContracts()` | Tree reads + picker create mutation for shared picker/tree/visibility |
| `TagDisplayModeScope` | `core/widgets/tag_display_mode_scope.dart` | `app_shell.dart` | Inherited tag display mode from profile settings |

---

## 3. `lib/` directory map

### 3.1 Entry

| File | Role |
| :--- | :--- |
| `main.dart` | `runApp`, PocketBase bootstrap, auth gate, Wear entry, locale init, shell injection |

**Shell destinations:** 0 Timeline · 1 Plans · 2 Calendar · 3 Lists · 4 Categories · 5 Profile · 6 Paths. Phone/tablet bottom navigation keeps four primary tabs + More; More → Paths selects the same shell-owned index 6 used by desktop side navigation.

### 3.1.1 `lib/app/shell/` — form-factor app shell (Phase 1)

Product sections own section-specific code later; this phase only separates shell chrome by form factor.

| Path | Role |
| :--- | :--- |
| `app/shell/app_shell.dart` | `LifeOSDashboard` composition root + shared shell state contract; lifecycle and responsive chrome are delegated to focused shell parts |
| `app/shell/shared/shell_core.dart` | Core shell date/task-loading state, selected-day coordination and sync-failure UI *(part)* |
| `app/shell/shared/shell_task_actions.dart` | Shell task/record action orchestration, shared record-start retry and source-plan suggestion prompt presentation; preference/matching/link policy lives in Brain *(part)* |
| `app/shell/shared/shell_tab_host.dart` | Timeline/Planning/Calendar/Lists tab composition; depends explicitly on `ShellEditHosts` instead of concrete dashboard casts *(part)* |
| `app/shell/shared/shell_lifecycle.dart` | Shell startup/dispose wiring; delegates Planning baseline to `PlannerStartupService`; no Path migration/governance runs from shell startup *(part)* |
| `app/shell/shared/shell_browser_extension.dart` | Web-only browser-companion bridge: mirrors the canonical running-record projection, consumes start/stop/sync requests after auth bootstrap, dedupes request IDs locally, and delegates all record mutations to Brain *(part)* |
| `app/shell/shared/shell_chrome.dart` | Responsive shell scaffold/chrome: destination pages, app bar, form-factor frame, FAB, bottom navigation, desktop voice shortcuts *(part)* |
| `app/shell/shared/shell_edit_hosts.dart` | Timeline/plan edit modal hosts *(part)* |
| `app/shell/shared/shell_more_menu.dart` | More bottom sheet and shell navigation actions only; Paths opens shell destination 6 *(part)* |
| `app/shell/shared/shell_voice_routing.dart` | Desktop voice command, hotkey/overlay submission and confirmation routing; generic FAB voice input is separate *(part)* |
| `app/shell/shared/shell_voice_integration.dart` | Desktop tray/global-hotkey attachment and reattachment at the shell boundary *(part)* |
| `app/shell/shared/shell_top_status_bars.dart` | Presentation-only top status stack for offline sync, Profile hydration, and unfilled-time notices |
| `app/shell/shared/offline_sync_status_bar.dart` | Shell-owned O1 offline/sync status UI; renders Brain `OfflineSyncController` state and forwards tap-to-retry |
| `app/shell/shared/shell_shared.dart` | Shell-local date helpers |
| `app/shell/shared/shell_form_factor.dart` | Phone / tablet / desktop form-factor resolve from width |
| `core/widgets/app_glass_edge_fade.dart` | Canonical noninteractive frosted edge shared by top Settings header and all mobile bottom nav destinations |
| `features/profile/profile_hydration_status_bar.dart` | Profile-owned hydration error/retry status UI |
| `app/shell/phone/shell_bottom_navigation.dart` | `ShellCompactBottomNav` — equal-column phone-safe bottom tab bar |
| `app/shell/phone/phone_shell_frame.dart` | Phone content frame + bottom nav chrome |
| `app/shell/tablet/tablet_shell_frame.dart` | Tablet frame (currently same compact chrome as phone) |
| `app/shell/desktop/shell_side_navigation.dart` | Desktop/web side navigation rail |
| `app/shell/desktop/desktop_shell_frame.dart` | Desktop wide frame (side nav + content) |

**Canonical mobile navigation (P0):** `ShellCompactBottomNav` is the ONLY primary phone/tablet bottom menu. `AppGlassEdgeFade` is the ONE shared visual edge component for top and bottom. `Scaffold.extendBody` must be true on mobile so content scrolls under the floating capsule, but interactive body actions must not obscure the five navigation buttons. A single noninteractive shell-level `AppGlassEdgeFade(bottom)` feathers the content beneath the dock; no full-width opaque navigation backplate is permitted. `scripts/audit/canonical_navigation_law.py` enforces these conditions in Architecture Guard and Android release CI. No feature-local, settings-specific or duplicate primary navigation implementations are allowed, even upon later design changes unless the canonical law itself is explicitly amended.

Wear shell/layout remains under `lib/features/wear/` (entered from `main.dart`); `app/shell/wear/` is reserved for a later move when Wear chrome is extracted — no dead placeholders.


### 3.2 `lib/data/` — Brain & models

| File / folder | Role |
| :--- | :--- |
| `database_service.dart` | Singleton root: shared state, streams, static helpers; `part` coordinator |
| `ai/viktor_action_contract.dart` | AI action allowlist and schema validation, no direct writes |
| `ai/viktor_date_scope.dart` | Model-independent user-intent date resolver for read/schedule tools; resolves bulk source and target days separately from selected UI date |
| `ai/viktor_plan_category.dart` | Brain's existing title/keyword category recognition adapter for Viktor plan creation; safe active category fallback |
| `ai/viktor_existing_plan.dart` | Conservative existing-plan same-day identity guard before agent creation and conflict tests |
| `ai/viktor_plan_timezone.dart` | DST-aware requested-timezone conversion to the profile-wall planner clock |
| `ai/viktor_voice_error.dart` | Privacy-safe capture/recognition-specific diagnostics for Viktor's speech input |
| `ai/viktor_read_answer.dart` | Reuse Brain read-only observations without repeated-model-read loops and select exact matching plan titles |
| `ai/viktor_agent_capabilities.dart` | Model-independent capability registry, risk labels and approval policy for supported Viktor tools |
| `ai/viktor_domain_tools.dart` | Scoped Brain-backed tool adapters for categories, tags, notes, Paths and safe profile settings; preview/read/execute |

| `ai/viktor_schedule_planner.dart` | Pure plan order/time previews with collision protection |
| `ai/viktor_tag_duration_reflow.dart` | Tagged plan-duration reflow around immutable recurring, completed, and fixed-time event barriers; produces consent-gated atomic patches for flexible plans only |
| `ai/viktor_executor.dart` | Brain-backed approved changes and real schedule checks |
| `ai/viktor_historical_records.dart` | Deterministic past-activity intent routing, authenticated Timeline anchor resolution, collision-safe record interval preview and approved completed-record backfill |
| `ai/viktor_record_tools.dart` | Owner-scoped Timeline reads, completed-record creation and previewed consecutive-record duration changes, with UTC/concurrency/conflict validation |
| `ai/viktor_record_note_tools.dart` | Owner-scoped historical Record note retrieval by actual creation date and content, never raw database writes |
| `ai/viktor_plan_note.dart` | Converts Viktor plan notes into canonical editable NoteDocument headings, dividers, paragraphs and checklist projections |
| `ai/viktor_atomic_bulk_gateway.dart` | Brain-owned authenticated atomic bulk schedule gateway and post-save verification |
| `ai/viktor_atomic_create_gateway.dart` | Owner-scoped atomic multi-plan create gateway with retry-stable IDs and independent read-back |
| `ai/viktor_multi_plan_proposal.dart` | Read-only protected batch-create preview against current scheduled commitments and duplicate titles |
| `ai/viktor_atomic_record_gateway.dart` | Brain-owned transactional two-record Timeline boundary update and independent server readback; no partial PATCH fallback |
| `ai/viktor_conversation_store.dart` | Owner-scoped multiple conversations with per-turn UTC/profile-day/zone, encrypted offline outbox, original main compatibility and dated model context; no provider secrets |
| `ai/viktor_thread_router.dart` | Conservative automatic new-topic routing; preserves short follow-ups and explicit old-task references |
| `ai/viktor_gateway.dart` | Authenticated model-independent provider gateway and scoped per-account cloud BYOK connection, observation context for tools |
| `ai/viktor_voice_recorder.dart` | Real PCM16 microphone capture and WAV encoding, audio-level and duration feedback |
| `ai/viktor_voice_gateway.dart` | Signed-in transient BYOK cloud transcription and returned editable text |
| `db_core.dart` | Bootstrap: `loadInitialData`, lifecycle, foreground sync and flush outboxes *(part)* |
| `db_connectivity.dart` | Optional health telemetry, independent read and confirmed HTTP cooldown, owner-scoped retry sequencing *(part)* |
| `web_startup_recovery.dart` | web startup recovery *(part)* |
| `record_service.dart` | Records coordinator: cache, fetch, upsert, start/stop entry, streams *(part)* |
| `records/record_crud.dart` | Record CRUD, optimistic local edit capture, `writeRecord` / `updateRecord` *(part)* |
| `records/record_stop.dart` | Existing `stopRecord` entry point and stop persistence behavior *(part)* |
| `records/record_pending_projection.dart` | Durable scalar edit capture and exact revision overlays; merge pending creates, handoffs, stops, edits into timeline rows *(part)* |
| `records/record_optimistic.dart` | Optimistic stop overlay, sacred handoff, pending-start map *(part)* |
| `records/record_realtime.dart` | PocketBase records realtime subscribe/unsubscribe *(part)* |
| `realtime/catalog_realtime.dart` | PocketBase realtime subscribe/reconnect for categories, tags, and profile rows *(part)* |
| `records/record_timeline_vm.dart` | Timeline day index, revision-scoped warm/body/render projections, deferred large-history warmup, row VM builders *(part)* |
| `records/record_outbox_helpers.dart` | Record mutation outbox enqueue/flush/replay, Highlander server phase *(part)* |
| `records/record_replay_barriers.dart` | Replay ordering for deferred record identities and parents; validates same-account child metadata edits *(part)* |
| `records/record_overlap_helpers.dart` | Local handoff projection, running cache, overlap probes *(part)* |
| `records/primary_handoff_projection.dart` | Pure local projection for the incoming and adjacent primary intervals |
| `records/record_ghost_cleanup.dart` | 404 deadletter prune against live cache *(part)* |
| `records/record_cache_helpers.dart` | Per-day filter, `recordsStream`, display-time helpers *(part)* |
| `records/unfilled_time_gap_policy.dart` | Pure Timeline-gap detection policy over record intervals |
| `records/unfilled_time_gap_service.dart` | Gap settings/state, periodic/resume refresh, fill-gap action and notification eligibility orchestration |
| `health/health_sleep_policy.dart` | Pure imported-sleep matching and overlap conflict policy |
| `health/health_sleep_sync_service.dart` | Device-health sleep sync state/scheduling/import orchestration across supported source adapters |
| `health/sleep_foreground_reconcile_service.dart` | App-lifecycle sleep ingestion coordinator: device-first then cloud reconciliation on startup/resume; UI does not own sync lifecycle |
| `health/cloud_sleep_sync_service.dart` | Authenticated server-side sleep sync status/connect/sync client for cloud sources |
| `plan_service.dart` | Plans/lists coordinator: cache fetch/realtime and CRUD entry points *(part)* |
| `plans/plan_projection_types.dart` | Time Mode projected DTO, UTC/profile-wall conversion, timezone reproject lifecycle, projection cache signature, wall-day visibility/filtering, projection diagnostics *(part)* |
| `plans/plan_recurrence_helpers.dart` | RRULE JIT expansion, virtual/materialized occurrence identity, durable occurrence materialization and skip, atomic server receipt, recurrence edit/delete scope *(part)* |
| `plans/plan_recurrence_split_helpers.dart` | Future-safe recurring-series split, historical immutability, future exception re-parenting, and split delete semantics *(part)* |
| `plans/plan_time_cascade_helpers.dart` | Duration/snap policy, collision avoidance, sequential Time View cascade, new-plan auto-scheduling, day/category overload evaluation *(part)* |
| `plans/plan_tags_helpers.dart` | Plan/list tag catalog fetch + PB `tags_link` sync *(part)* |
| `plans/plan_cache_helpers.dart` | Plan identity, confirmed-vs-optimistic dedupe, in-memory upsert/remove, backlog filter, scrub, offline day-cache + title link scoring *(part)* |
| `plans/plan_outbox_helpers.dart` | Immediate update/delete network phase, offline enqueue, per-item replay and mutation retry/auth classification *(part)* |
| `plans/plan_outbox_drain.dart` | Independent plan/note journal drain, session checks and acknowledgement *(part)* |
| `plans/plan_snapshot_helpers.dart` | Planning warm snapshots, rendered day bodies, P0t render-snapshot pipeline, disk restore/persist *(part)* |
| `plans/plan_stream_helpers.dart` | Shared Planning day-stream hubs, refresh-event publication, ref-counted lifecycle, cache-first/network-pump coordination, 400ms refresh debounce *(part)* |
| `plans/plan_optimistic_helpers.dart` | Dated/backlog optimistic overlay state, owner-scoped pending create/tombstone boot recovery, apply/clear lifecycle, business-identity cross-day hiding, server/cache overlay merge, timezone rekey *(part)* |
| `plans/plan_order_helpers.dart` | Planning optimistic reorder, atomic write-ahead order staging, rollback, and lifecycle flush *(part)* |
| `plans/plan_record_link_helpers.dart` | Plan↔record linkage, source-plan matching, suggestion preferences/dismissal/auto-link policy, actual-time aggregation and plan-vs-fact day statistics *(part)* |
| `plans/plan_ai_parse_helpers.dart` | AI `parse-task` helpers: `parseTaskViaAiBackend`, `parsePlanningItemsViaAiBackend` *(part)* |
| `plans/plan_alarm_helpers.dart` | Hydrated-cache plan reminder reconciliation and debounced OS alarm bridge *(part)* |
| `plans/notes_brain_helpers.dart` | Notes Brain extension — parse/apply/pin/done + debounced `notes_delta` PATCH *(part)* |
| `plans/daily_routine_service.dart` | Baseline personal recurring Planner series bootstrap and prior-format dedupe; Brain-owned mutation service, not shell UI |
| `plans/planner_startup_service.dart` | Planning-owned startup baseline: category refresh + daily routine ensure only; no Paths migration or scheduling side effects |
| `plans/path_planner_bridge.dart` | Sole Path → Planner boundary: exposes executable actions from the active durable revision; Planner alone owns scheduling/materialization |
| `plans/diagnostics/plan_duplicate_log.dart` | Planning-domain duplicate / stream lifecycle markers inside Brain (not shared diagnostics, not feature UI) |
| `paths/path_models.dart` | Path lifecycle, immutable revision snapshot types, stages/actions, project-independent structure audit |
| `paths/path_repository.dart` | Durable Path revision orchestration; reads active revision pointer and publishes append-only revisions through Brain persistence |
| `paths/path_service.dart` | PocketBase `paths` / `path_revisions` persistence *(part of DatabaseService)* |
| `category_service.dart` | Category coordinator: flatten/PB bridge statics, stats duration helpers, local task prefs helpers *(part)* |
| `categories/category_icon_sync.dart` | Owner-verified semantic icon capture, optimistic overlay and confirmed revisions *(part)* |
| `categories/category_cache_helpers.dart` | Owner-verified category disk/network catalog, stale read generation guard, Web IndexedDB catalog with the same ownership checks, durable optimistic metadata staging, slug reservation, `_loadRulesFromNoco` *(part)* |
| `categories/category_order_helpers.dart` | Category sibling and parent-move optimistic ordering, atomic local journal capture, revision-safe background synchronization, local lifecycle flush *(part)* |
| `categories/category_tree.dart` | Category hierarchy build/sort, pending parent relations, cycle-safe parent/child, subtree record ids *(part)* |
| `categories/category_lookup.dart` | Fuzzy/smart match, path resolution, business id ↔ PB id *(part)* |
| `categories/category_crud.dart` | Category create/update/archive, PB payloads, parent-move delegation *(part)* |
| `categories/category_outbox_drain.dart` | Independent owner-scoped category-edit journal drain and revision acknowledgement *(part)* |
| `categories/category_stats.dart` | Category-scoped stats aggregation, duration rollups *(part)* |
| `categories/category_record_bridge.dart` | Record/category relation repair, REST id resolution, ghost purge *(part)* |
| `categories/category_default_time.dart` | Default plan clock/timezone durable local capture, inherited schedule lookup *(part)* |
| `profile_service.dart` | Profile coordinator: shared Brain state, display label resolver, and owner-scoped read-only export *(part)* |
| `profile/profile_hydration.dart` | Profile fetch/hydration lifecycle, PB map apply, retry *(part)* |
| `profile/profile_settings.dart` | Profile PATCH/save, diff fields, locale sync *(part)* |
| `profile/profile_timezone.dart` | Timezone normalize/offset, projected today, TZ writes *(part)* |
| `profile/profile_cache_helpers.dart` | Device prefs mirror/hydrate for profile settings *(part)* |
| `profile/profile_preferences.dart` | Data region reload hook *(part)* |
| `profile/profile_admin.dart` | Admin role parsing and single-flight verified-owner authority/refresh for existing diagnostics *(part)* |
| `profile/tag_catalog.dart` | Tag catalog fetch/CRUD, sort order, PB `tags_link` id resolution *(part)* |
| `profile/tag_display_settings.dart` | List tag strip visibility prefs, display-mode prefs merge *(part)* |
| `models.dart` | `part` declarations; export surface for all model types |
| `models/_shared.dart` | Shared model helpers *(part)* |
| `models/profile.dart` | `UserSettings`, profile fields *(part)* |
| `models/category.dart` | `CategoryRule` *(part)* |
| `models/record.dart` | `TimelineRecord` *(part)* |
| `models/planning.dart` | `PlanningTask` *(part)* |
| `models/tag.dart` | `Tag`, `TagCatalogScope` *(part)* |
| `models/stats.dart` | Stats aggregates *(part)* |
| `models/note_rich_types.dart` | Notes v2 inline marks, text runs, table/callout/link/reference value objects (pure data) *(part)* |
| `models/note_audio_types.dart` | Persisted Notes audio payload, duration, transcript status/error value object *(part)* |
| `models/note_document.dart` | `NoteDocument` / `NoteBlock` — backward-compatible `lifeos_notes_blocks_v2` envelope in existing `plans.notes_delta` *(part)* |
| `pb_config.dart` | PocketBase URL, collection names, expand constants |
| `auth_bridge.dart` | Session check, OAuth routing |
| `calendar_integrations/calendar_integration_service.dart` | Provider-neutral authenticated client for Microsoft/Google calendar connection status, settings, sync, and disconnect |
| `category_fuzzy_match.dart` | Category name scoring |
| `voice/` | Brain Voice: parser, domain resolver, glossary, contamination gate, command normalize, recognition postprocess, Price Reporter client match, PocketBase cloud STT backend |
| `smart_input_parser.dart` | Natural-language plan/list parse (client + AI backend hook) |
| `recurrence_edit_scope.dart` | `RecurrenceEditScope` enum for recurring plan edit/delete scope |
| `plan_time_sequential_cascade.dart` | Plan time sequential layout math + `computeTimeViewInsertionCascade` |
| `time_view_fixed_time_policy.dart` | Local prefs `time_view_fixed_tag_ids_v1`; `isPlanFixedInTimeView` (schema gap: no PB sync yet) |
| `cache/day_snapshot_window.dart` | Rolling warm day snapshots for date paging |
| `cache/rendered_day_body_cache.dart` | Rendered day-body LRU cache |
| `cache/render_snapshot.dart` | Render snapshot helpers for day strips |
| `local_sync/category_local_journal.dart` | Browser IndexedDB migration of category mutation queues, catalog, icon preferences and confirmed/conflict receipts |
| `local_sync/category_mutation_outbox.dart` | Owner-scoped durable category edit journal; coalesced optimistic changes and revision-safe replay |
| `local_sync/record_mutation_outbox.dart` | Offline queue: record start/stop/update/delete |
| `local_sync/web_record_journal.dart` | Browser record/plan mutation journal, recovery drafts and independent owner-scoped display cache; transactional migration from localStorage |
| `local_sync/indexed_journal_web.dart` / `indexed_journal_stub.dart` | Native exact-key JDB v2 adapter with revision CAS and coexistence with earlier Sembast clients; no full journal materialization or data deletion; unsupported on native clients |
| `local_sync/plan_mutation_outbox.dart` | Offline queue: plan/list create/update/delete |
| `local_sync/offline_sync_state.dart` | Pending count, syncing, auth-paused UI state |
| `local_sync/sync_manager.dart` | Connectivity / resume → flush trigger |
| `web_history.dart` | Web history API conditional export |
| `web_history_stub.dart` | Non-web history stub |
| `web_history_web.dart` | Web history implementation |

### 3.3 `lib/core/` — Foundation

**Root**

| File | Role |
| :--- | :--- |
| `theme.dart` | `ThemeData`, density, input decoration |
| `app_colors.dart` | Color tokens |
| `app_control_tokens.dart` | Global 48px form-control size, radius, typography and adjacent-input spacing tokens |
| `constants.dart` | UI limits, global keys |
| `app_snackbar.dart` | `AppSnack` toasts |
| `app_build_info.dart` | Build metadata |
| `app_icons.dart` | Canonical icon tokens (timezone family, shared glyphs) |
| `category_icon_catalog_generated.g.dart` | Reviewed semantic intersection: 103 concepts available in both Fluent UI and Heroicons (Outline/Fill) |
| `fluent_full_catalog_generated.g.dart` | Generated, pinned Fluent icon catalog shared by all category picker displays |
| `category_icon_system.dart` | Canonical single-glyph category renderer, stable preferences and the complete searchable icon catalog |
| `category_icon_labels.dart` | Reviewed compound Russian labels and localized token aliases for the pinned Fluent library |
| `category_icon_ru_vocabulary.dart` | Offline Russian vocabulary for every distinct pinned Fluent compound token |
| `category_icon_search.dart` | Shared ranked bilingual word/phrase/stem index for both icon galleries |
| `category_icon_svg_catalog.dart` | Generated, pinned genuine regular/filled SVG supplements; a declared outline-only icon never synthesizes Fill |
| `category_color_palette.dart` | Category tile palette |
| `life_color_compat.dart` | Canonical 11-family semantic palette and display-only historical color compatibility |
| `date_pager_settle_gate.dart` | Shared date `PageView` settle coordinator |
| `date_swipe_physics.dart` | Date swipe physics |
| `link_scalar.dart` | Plan link scalar helper |
| `picker_entry_modes.dart` | Platform-aware picker entry (keyboard vs touch) |
| `shell_adaptive.dart` | Side vs bottom navigation breakpoint |
| `shell_layout_state.dart` | `ShellLayoutController` / FAB clearance |
| `tag_contrast.dart` | Tag foreground/background contrast |
| `url_strategy_stub.dart` | Web URL strategy conditional import |
| `web_redirect.dart` | Production web OAuth redirect URI helper |

**`core/navigation/`**

| File | Role |
| :--- | :--- |
| `app_navigator.dart` | `appRootNavigatorKey` — root navigator for desktop overlays when main window is hidden |

**`core/env/`**

| File | Role |
| :--- | :--- |
| `env.dart` | Compile-time environment constants (gitignored copy from example) |

**`core/services/`**

Desktop window/tray infrastructure only. Voice/STT production modules live under `lib/shared/voice/` (Phase 2C).

| File | Role |
| :--- | :--- |
| `desktop_tray_service.dart` | System tray entry (conditional export) |
| `desktop_tray_service_io.dart` | Windows tray implementation |
| `desktop_tray_service_stub.dart` | Non-desktop tray stub |
| `desktop_main_window.dart` | Main Counter desktop window sizing (separate from voice overlay bounds) |

**`core/widgets/`** — canonical shared UI

| File | Role |
| :--- | :--- |
| `app_button.dart` | `AppButton` |
| `app_text_field.dart` | Canonical app text-field input component |
| `app_settings_layout.dart` | `AppSettingsPageBody`, `AppSettingsSectionCard`, settings row helpers |
| `app_settings_breadcrumb_bar.dart` | `AppSettingsBreadcrumbBar` and `AppSettingsBackHeader`: shared parent-labelled back action and canonical frosted chrome for secondary Settings routes |
| `app_icon_button.dart` | `AppIconButton` |
| `app_timezone_icon.dart` | Canonical solid timezone icon family |
| `app_loading.dart` | `AppLoading` |
| `app_state_views.dart` | `AppErrorState`, `AppEmptyState` |
| `confirm_dialog.dart` | `showConfirmDialog` |
| `global_app_header.dart` | Date/time header strip |
| `timezone_quick_picker.dart` | `HeaderTimezoneQuickSwitcher`, profile timezone quick picker |
| `app_bar_live_clock.dart` | Live clock chip |
| `omni_date_time_picker_dialog.dart` | Unified date+time picker |
| `compact_nav_controls.dart` | Compact segmented controls |
| `chip_component.dart` | `TagChip`, `CategoryChip`, tag quick-pick strip |
| `plan_time_task_card.dart` | Compatibility barrel → `plan_time_task_card/` package |
| `plan_time_task_card/plan_time_task_card.dart` | Public `PlanTimeTaskCard` widget |
| `plan_time_task_card/plan_card_metrics.dart` | Time View card height constants, `PlanCardSurface`, duration→px helpers |
| `plan_time_task_card/plan_card_density.dart` | Visual density bands, measure/gesture inset helpers |
| `plan_time_task_card/plan_card_geometry.dart` | Figma geometry, vertical spacing, visual tokens |
| `plan_time_task_card/plan_card_controls.dart` | Checkbox/play/menu/title rail, body tap shell, control rail |
| `plan_time_task_card/plan_card_sections.dart` | Time text, footer, watermark |
| `plan_time_task_card/plan_card_tags.dart` | Time View tag row/stack/pill widgets |
| `plan_time_task_card/plan_card_progress.dart` | Progress slot, invariant body, rail shell |
| `plan_time_task_card/plan_card_layouts.dart` | Time View CardPlan density layout variants |
| `plan_card.dart` | `PlanCard` wrapper |
| `life_card.dart` | Card foundation for Component Lab |
| `day_content_strip.dart` | Day content pager strip |
| `day_window.dart` | Mounted day window |
| `lazy_indexed_stack.dart` | Optional lazy shell tab stack |
| `mouse_drag_scroll_behavior.dart` | Desktop/web drag scroll |
| `tag_display_mode_scope.dart` | Tag display mode inherited widget |
| `radial_menu_viewport.dart` | `RadialMenuViewport` — clamp radial/semi-circle card menus inside the visible viewport |

### 3.35 `lib/shared/time/` — multi-consumer time (Phase 2A)

UTC/wall-clock and timezone catalog code used by Brain plus more than one UI surface. Single-feature time UI stays under the owning feature.

| File | Role |
| :--- | :--- |
| `app_clock.dart` | Injectable wall clock + timezone label |
| `profile_timezone_actions.dart` | Injectable profile timezone read/write hooks (`ProfileTimezoneActions`) |
| `profile_timezone_catalog.dart` | Canonical profile timezone catalog, IANA IDs, DST labels |
| `timezone_quick_preferences.dart` | Per-device auto timezone mode and profile-scoped quick favorites (browser IndexedDB, native SharedPreferences; no IP detection) |
| `web_timezone_quick_store.dart` | Browser-only durable IndexedDB preference storage with migration from earlier localStorage favorites |
| `wall_clock.dart` | UTC ↔ profile wall-clock conversion; supports preset and arbitrary IANA profile zones, never reads the device directly |
| `plan_time_labels.dart` | Plan wall-time label formatting (Brain + Planning + plan cards) |
| `plan_time_visible_window.dart` | Extended Time View day window math (−3..27 h); Brain cascade + Planning |
| `category_timezone_options.dart` | Per-category default plan-time IANA option list |

Shell-selected date helpers stay under `app/shell/shared/`. Settings-only timezone helpers live in `features/settings/timezone_settings.dart`.

### 3.36 `lib/shared/diagnostics/` — runtime logs + kill switches (Phase 2B)

General runtime diagnostics and the compile-time kill-switch registry. Multi-consumer: Brain, shell, core widgets/services, and features. No feature UI and no `database_service` imports.

| File | Role |
| :--- | :--- |
| `runtime_log.dart` | Release-safe runtime markers / uncaught error logging |
| `platform_log.dart` | Platform-specific log sinks |
| `startup_log.dart` | Boot-phase structured logs |
| `performance/runtime_flags.dart` | Shared compile-time kill-switch registry (Brain / shell / features / voice) — kept intact, no split |
| `performance/shell_flags.dart` | Shell + Planning Time View canvas bisect toggles (stays under shared performance; not `app/shell`) |
| `performance/rebuild_metrics.dart` | Rebuild/frame metrics (`--dart-define=PERF_DIAG` gated) |

### 3.38 `lib/shared/categories/` — reusable category UI contracts (Phase 2D)

Multi-feature category presentation, tree, and picker contracts. Brain keeps PocketBase CRUD under `lib/data/categories/`. Settings manager UI lives under `lib/features/settings/categories/`.

Must not import `features/`, `database_service.dart`, or `app/shell/`. Composition root wires `CategoryTreeSource` / `CategoryPickerActions` / `PlanCategoryLookup` from `main.dart`.

| Path | Role |
| :--- | :--- |
| `presentation/plan_category_lookup.dart` | Injected `PlanCategoryLookup` / `PlanCategoryPresentation` for plan cards |
| `tree/category_tree_filter.dart` | Pure search filter + selection-path opacity helpers |
| `tree/category_tree_body.dart` | Reusable `CategoryTreeBody` (picker + settings browse) |
| `picker/category_picker_contracts.dart` | `CategoryTreeSource`, `CategoryPickerActions` |
| `picker/category_picker_models.dart` | Create targets, sheet results, chrome keys/helpers |
| `picker/create_category_from_picker.dart` | Create dialog + submit via injected actions |
| `picker/category_tree_picker.dart` | `showCategoryTreePicker`, `CategoryTreeFormField`, picker sheet |

### 3.37 `lib/shared/voice/` — one Voice system (Phase 2C)

Phone mic, desktop hotkey, web mic, and Wear adapters feed the **same** command interpretation path. Platform adapters may produce transcripts differently; command semantics are not duplicated per activation method.

Must not import `features/`, `data/voice/`, `database_service.dart`, or `app/shell/`. Shell keeps active-tab routing in `lib/app/shell/shared/shell_voice_routing.dart`. Brain wires glossary builder + postprocess hooks from `main.dart`.

#### `commands/` — platform-neutral command / policy contracts

| File | Role |
| :--- | :--- |
| `desktop_voice_transcript_merge.dart` | Transcript hypothesis merge — replace, never concatenate full phrases |
| `desktop_voice_delayed_transcribe.dart` | Delayed helper transcription after cold-start |
| `desktop_voice_capture_ready_policy.dart` | Capture-ready cue + pre-roll / start-trim contracts |
| `desktop_voice_install_smoke_policy.dart` | Pure installed-app smoke / identity check rules |
| `desktop_voice_correction_flow.dart` | Single-instance correction state machine (UI-free) |
| `desktop_voice_engine.dart` | Voice engine IDs / selection types |
| `desktop_stt_engine.dart` | STT engine contract: quality tiers, modes, context, result types |
| `desktop_stt_quality_evaluation.dart` | Raw-transcript quality markers |
| `desktop_voice_command_stt_policy.dart` | Evidence-based command STT primary vs fallback policy |
| `desktop_voice_glossary_pack.dart` | Neutral glossary pack data + `toSttPrompt`; Brain registers live builder |

#### `recognition/` — platform-neutral recognition contracts

| File | Role |
| :--- | :--- |
| `speech_engine_handle.dart` | Speech-to-text engine holder |
| `speech_engine_controller.dart` | Shared SpeechToText instance lifecycle: initialization, readiness/error state, hard reset and locale diagnostics |
| `speech_listen_locale.dart` | STT locale resolution |
| `desktop_voice_recognizer.dart` | Recognizer interface + result types |
| `desktop_voice_recognizer_factory.dart` | Platform-conditional recognizer factory |
| `desktop_voice_recognizer_stub.dart` | Non-IO recognizer stub |
| `desktop_voice_user_error.dart` | Friendly Voice error taxonomy / mapping |

#### `routing/` — acceptance bridge only (not tab state, not command execution)

| File | Role |
| :--- | :--- |
| `desktop_voice_acceptance_bridge.dart` | Acceptance-test hooks (pure callback bridge) |

Command execution (`parse` → `normalize` → `writeRecord`) lives in Brain: `lib/data/voice/desktop_voice_record_submit.dart`.

#### `ui/` — reusable Voice UI

| File | Role |
| :--- | :--- |
| `app_mic_level_bars.dart` | Mic level visualization bars |

#### `platforms/mobile/` — mobile/web audio adapters

| File | Role |
| :--- | :--- |
| `voice_audio_stub.dart` | Non-web voice audio stub |
| `voice_audio_web.dart` | Web voice audio implementation |

#### `platforms/desktop/` — desktop Voice / STT runtime

Desktop-specific hotkey, STT helper, overlay, capture, settings storage, benchmarks, and diagnostics. Filenames may still say `desktop_*`; ownership is desktop-specific behavior, not the prefix alone.

| File | Role |
| :--- | :--- |
| `desktop_hotkey_codec.dart` | Hotkey string encode/decode |
| `desktop_stt_benchmark_harness.dart` | Golden text STT quality gate (no mic) |
| `desktop_stt_cloud_service.dart` | Desktop cloud STT client + DesktopSttCloudBackendHooks injection (no Brain imports) |
| `desktop_stt_diagnostics.dart` | STT helper diagnostics snapshot model |
| `desktop_stt_helper_diagnostics_builder.dart` | Assembles DesktopSttDiagnostics + last-attempt persistence *(part)* |
| `desktop_stt_helper_process_lifecycle.dart` | Spawns/restarts/kills GOLOS helper; resolves helper/model paths *(part)* |
| `desktop_stt_helper_service.dart` | Desktop GOLOS STT helper subprocess and HTTP transcribe |
| `desktop_stt_orchestrator.dart` | STT quality ladder: engine select → transcribe → optional Brain postprocess hook |
| `desktop_voice_attempt_log.dart` | Persisted Voice attempt history for settings UI |
| `desktop_voice_audio_capture.dart` | Mic capture for desktop Voice |
| `desktop_voice_audio_presentation.dart` | Perceptual level meters + calibrated STT gain |
| `desktop_voice_capture_endpoint.dart` | Windows WASAPI / MMDevice capture endpoint selection |
| `desktop_voice_confirmation.dart` | Desktop start/stop confirmation feedback |
| `desktop_voice_confirmation_timer.dart` | Three-second visual commit countdown before writeRecord |
| `desktop_voice_dev_tools.dart` | Release-safe gate for developer / acceptance tooling |
| `desktop_voice_hotkey.dart` | Global/in-app Voice hotkey facade |
| `desktop_voice_hotkey_io.dart` | Windows hotkey registration |
| `desktop_voice_hotkey_markers.dart` | Hotkey self-test / acceptance markers |
| `desktop_voice_hotkey_stub.dart` | Non-desktop hotkey stub |
| `desktop_voice_installed_identity.dart` | Installed-app identity for diagnostics/smoke |
| `desktop_voice_last_attempt_store.dart` | On-disk last attempt diagnostics |
| `desktop_voice_native_overlay.dart` | Native overlay MethodChannel bridge |
| `desktop_voice_overlay_bridge.dart` | Overlay ↔ Flutter bridge markers |
| `desktop_voice_overlay_constants.dart` | Native overlay size/font contracts |
| `desktop_voice_overlay_host.dart` | Overlay host conditional export |
| `desktop_voice_overlay_host_io.dart` | Windows overlay host (window_manager) |
| `desktop_voice_overlay_host_stub.dart` | Non-desktop overlay host stub |
| `desktop_voice_overlay_service.dart` | Native overlay state machine |
| `desktop_voice_overlay_transparency.dart` | Overlay layered color-key / alpha contracts |
| `desktop_voice_ready_cue.dart` | Non-blocking Win32 ready click after capture ready |
| `desktop_voice_recognizer_io.dart` | IO desktop recognizer implementation |
| `desktop_voice_session.dart` | Immutable hotkey session identity + generation |
| `desktop_voice_settings.dart` | Local desktop Voice prefs (SharedPreferences) |
| `desktop_voice_smoke_bridge.dart` | Smoke-test bridge for CI |
| `desktop_voice_stt_processing.dart` | STT-only PCM processing variants for quiet WAVs |
| `desktop_voice_wav_stt_benchmark.dart` | Real WAV → local STT helper benchmark |
| `desktop_voice_windows_audio_diagnostics.dart` | Windows Core Audio capture-endpoint diagnostics |
| `desktop_win_speech_service.dart` | Windows System.Speech fallback adapter |
| `pcm_audio_utils.dart` | PCM/WAV byte helpers (desktop consumers only) |

#### `diagnostics/` — Voice pipeline markers (Phase 2B)

| File | Role |
| :--- | :--- |
| `desktop_voice_log.dart` | `DesktopVoiceLog` — concise pipeline markers (debug/profile only; release quiet) |
| `desktop_voice_pipeline.dart` | Pipeline step helpers built on `DesktopVoiceLog` |

### 3.37b `lib/data/voice/` — Brain Voice (Phase 2C)

Parser, live category/domain resolution, normalization, command execution (`writeRecord`), contamination/postprocess, benchmarks tied to parser results, and PocketBase-backed cloud STT. Brain may import neutral `shared/voice/` contracts. Shared Voice must not import this folder.

| File | Role |
| :--- | :--- |
| `voice_command_parser.dart` | Deterministic voice command parse (`parsePriceReporterVoiceCommand`, `VoiceCommandCategoryIndex`) |
| `voice_domain_resolver.dart` | `VoiceDomainResolver` — fuzzy domain match against live category index *(part)* |
| `price_reporter_client_match.dart` | Price Reporter client-category token guard |
| `desktop_stt_cloud_backend.dart` | PocketBase auth + `/api/ai/transcribe-command` transport |
| `desktop_voice_command_normalize.dart` | Transcript normalization before parse/submit |
| `desktop_voice_glossary.dart` | Live glossary builder from category rules + register hook for shared pack |
| `desktop_voice_contamination_gate.dart` | Pre-confirm multi-client / stale / duplicate gate |
| `desktop_voice_recognition_postprocess.dart` | Glossary-biased postprocess before parser |
| `desktop_voice_record_submit.dart` | Parsed command → normalize → injected `writeRecord` (command execution) |
| `desktop_voice_useful_candidate_evaluator.dart` | Useful-speech evaluation for widget/helper/benchmarks |
| `desktop_stt_benchmark_harness.dart` | Golden text STT quality gate (no mic) |
| `desktop_voice_real_helper_latency_benchmark.dart` | Per-iteration latency trace against installed helper |

### 3.4 `lib/features/` — UI modules

| Folder | Files | Role |
| :--- | :--- | :--- |
| `auth/` | `auth_view.dart`, `auth_screen.dart`, `oauth_session.dart` | Sign-in, register, OAuth, password reset |
| `timeline/` | `timeline_view.dart`, `timeline_continuous_history.dart`, `timeline_header_controls.dart`, `timeline_day_page.dart`, `timeline_record_card.dart`, `timeline_helpers.dart`, `unfilled_time_gap_banner.dart` | Timeline coordinator; continuous history; per-day stats; header controls; record cards; current unfilled-time recovery banner |
| `stats/` | `stats_view.dart`, `stats_visual_overview.dart`, `stats_detail_tree.dart` | Productivity stats (embedded in Timeline): waking-day time tree plus top-level donut distribution and hourly category timeline |
| `planning/` | `planning_view.dart` (barrel), **`planning_page.dart`**, **`planning_quick_add_tags_controller.dart`**, **`planning_quick_add_schedule.dart`**, **`planning_bulk_edit_actions.dart`**, **`planning_page_shell.dart`**, **`planning_sort_mode.dart`**, `plan_time_view_layout.dart`, `plan_time_gesture_contract.dart`, `planning_day_start_prefs.dart`, `bulk_planning_edit_sheet.dart`, `recurrence_scope_dialog.dart`, **`time_view/`**, **`settings/`**, **`widgets/`** | Plans tab: persistent day shell + day-content-only date swipes, fixed quick-add/tag controls, Time View modules, settings, bulk edit |
| `paths/` | `paths_page.dart`, `widgets/path_stage_card.dart` | First-class Paths destination: project list/detail, compact goal header, Variant-2 structured stage/action cards, nested stage/action reorder, progress and completion controls |
| `lists/` | `lists_view.dart`, `lists_inline_note.dart` (new-note editor handoff), `lists_filters.dart`, `lists_bulk_actions.dart`, `lists_empty_state.dart`, `lists_card.dart`, `lists_export.dart`, `category_filter_tree_field.dart` | Lists/backlog coordinator + filter/bulk/empty modules + card + export + Lists-only “All categories” filter field |
| `notes/` | `drawing_canvas_page.dart`, `notes_audio_controller.dart`, `notes_image_tools.dart`, `notes_editor_document_controller.dart`, `notes_current_line_conversion.dart`, `note_editor_format_actions.dart`, `notes_glm_surface.dart`, `notes_visual_tokens.dart`, `notes_figma_tokens.dart`, `note_editor_page.dart`, **`widgets/`** (`notes_library_body.dart`, `notes_library_production_shell.dart`, `notes_category_plus_sheet.dart`, `notes_folder_pane.dart`, `note_card.dart`, `note_editor_block_widgets.dart`, `notes_editor_tools.dart`, `notes_special_block_widgets.dart`, `notes_canonical_components.dart`, `notes_component_text_blocks.dart`, `notes_component_structural_blocks.dart`, `notes_component_media_blocks.dart`, `notes_component_tools.dart`) | Notes library/editor/drawing feature UI; exact roles in §3.4 Notes below |
| `calendar/` | `calendar_view.dart` (orchestrator), `calendar_chrome_header.dart`, `calendar_month_grid.dart`, `calendar_week_grid.dart`, `calendar_day_panel.dart`, `calendar_day_events.dart`, `calendar_helpers.dart`, `calendar_drag_and_reschedule.dart` (shared Time View insertion cascade/persistence), `calendar_week_timeview_drag.dart` (canonical Time View gesture adapter + overlay), `calendar_week_grouping.dart` (pure visual grouping/lane placement), `calendar_task_group_sheet.dart` (interactive category group details) | Calendar tab: click-to-create date/time, separate from global header date; category-based week grouping, month/week grids, focused-day panel |
| `viktor/` | `viktor_chat_page.dart`, `viktor_composer.dart`, `viktor_dialogue_ui_state.dart`, `viktor_chat_layout.dart`, `viktor_threads_ui.dart`, `viktor_duration_review_dialog.dart`, `viktor_duration_conflict_dialog.dart`, `viktor_recovery.dart` | Full-screen AI chat with expandable text and mic composer; separated dialogue history, cloud settings, protected outbox UI state, and grouped bounded two-day duration review and model-assisted read-only recovery after rejected proposals |
| `profile/` | `profile_view.dart` (including morning-start preference), **`settings/`** (account, notification, security sections), `tag_manager_page.dart`, `tag_settings_hub.dart`, `tag_settings_view.dart`, `tag_default_duration_settings_view.dart` | Profile & tag settings |
| `settings/` | `timezone_settings.dart`, **`voice/`** (`desktop_voice_settings_section.dart`, `desktop_voice_settings_desktop.dart`, `desktop_voice_attempt_dialog.dart`), **`categories/`** (`category_list_view.dart`, `category_row_widget.dart`, `category_editor_sheet.dart`, `category_appearance_sheet.dart`, `category_icon_picker.dart`, `category_tag_input_field.dart`, `category_helpers.dart`, `create_category_dialog.dart`, `category_recursive_browse_panel.dart`), **`notifications/`** (`unfilled_time_notifications_section.dart`), **`health/`** (`health_connect_settings_section.dart`) | Settings-owned timezone helpers + Voice settings + Categories manager + unfilled-time notification settings + health/sleep integration settings |
| `voice/` | `desktop_voice_widget.dart`, `desktop_voice_capsule.dart`, `desktop_voice_correction_sheet.dart` | Desktop Flutter Voice overlay UI (GOLOS STT capsule / correction / panel) |
| `dev/` | `component_lab_view.dart`, `component_lab_cards_demo.dart`, `component_lab_notes_demo.dart`, `component_lab_inputs_demo.dart` | Admin-only Component Lab including canonical Notes block/media/tool states |
| `wear/` | `wear_timer_screen.dart`, `wear_main_wrapper.dart`, `wear_platform.dart`, `wear_runtime.dart` | Wear OS companion |
| `shared/` | `shared_widgets.dart` (barrel), `activity_detail_sheet.dart`, `planning_task_edit_sheet.dart`, `timeline_record_edit_sheet.dart`, `empty_state_placeholder.dart`, **`edit_sheet/`** (autosave gate, time helpers/picker, checklist, repeat RRULE helpers, quill toolbar, parallel record panels, **`category_edit_draft.dart`**, **`planning_edit_result_actions.dart`**, **`timeline_edit_result_actions.dart`**, **`record_title_assist.dart`**) | Activity edit sheets, Omni-Picker entry, and plan/record category draft helpers |

**Key symbols:** `ActivityDetailSheet` router → `features/shared/activity_detail_sheet.dart`; `PlanningTaskEditSheet` / `TimelineRecordSheetContent` in dedicated files; `showAppDateTimePicker` / `EditSheetAutosaveGate` in `features/shared/edit_sheet/`; re-exported via `shared_widgets.dart`.

**Production Notes feature + shared editor (exact paths):**

| File | Role |
| :--- | :--- |
| `notes/drawing_canvas_page.dart` | Full-screen drawing canvas for image/drawing blocks (PNG data URL in/out) |
| `notes/notes_audio_controller.dart` | Cross-platform in-memory PCM recorder, WAV codec, byte playback, recorder/transcript modal orchestration |
| `notes/notes_image_tools.dart` | Shared file/gallery/camera picker, crop surface, caption dialog, rich-image clipboard, and save-to-device helpers |
| `notes/notes_editor_document_controller.dart` | Stable-ID local document, selection, conversion, reorder, table/media mutation, and compatibility-preservation controller |
| `notes/notes_current_line_conversion.dart` | Atomic caret-line structural conversion for Android notes without splitting prior Body paragraphs *(part)* |
| `notes/notes_glm_surface.dart` | GLM background + centered library/editor column frames |
| `notes/notes_visual_tokens.dart` | GLM Notes spacing/typography/glass token helpers |
| `notes/notes_figma_tokens.dart` | Executable Figma Notes colors, typography, editor geometry, glass, and exact 350×48 toolbar tokens |
| `notes/note_editor_page.dart` | Full-screen block editor (primary Notes editing experience) |
| `notes/note_editor_format_actions.dart` | Editor formatting/heading focus helpers; stable Android keyboard ownership *(part)* |
| `notes/widgets/note_editor_block_widgets.dart` | Editor block rows + add-block chrome; callbacks only; no Brain ownership |
| `notes/widgets/notes_editor_tools.dart` | Contextual primary toolbar, Aa formatting panel, Insert panel, table/link dialogs |
| `notes/widgets/notes_editor_screen.dart` | Shared responsive Figma production screen shell for mobile/web/desktop: header, title/meta, visible document viewport, desktop glass surface, centered token-capped embedded paper, pinned finite toolbar |
| `notes/widgets/notes_library_body.dart` | Grid/list body of `NoteCard`s for Lists tab |
| `notes/widgets/notes_library_production_shell.dart` | Production Notes shell, physical slanted overlapping folder-edge tabs with fixed All/+ and scrollable category middle on mobile/desktop |
| `notes/widgets/notes_category_plus_sheet.dart` | Explicit Notes + category actions: select existing categories or create and pin a new category via the shared picker |
| `notes/widgets/notes_folder_pane.dart` | Subtle pastel folder paper with 18px inset; compact overlapping 38px folder spines with painted bevel and fixed All/+ around scrollable category rail |
| `notes/widgets/note_card.dart` | Grid/list note card with block preview, pin/done badges |
| `notes/widgets/notes_canonical_components.dart` | Public barrel, shared enums, rich text controller, semantic Notes geometry/helpers |
| `notes/widgets/notes_component_text_blocks.dart` | Canonical responsive Body/H1/H2/H3, list, and checklist block components *(part)* |
| `notes/widgets/notes_component_structural_blocks.dart` | Canonical quote, divider, table, link/reference structural blocks, and parameterized compact/extended table picker *(part)* |
| `notes/widgets/notes_component_media_blocks.dart` | Canonical image/drawing frame and audio block states shared across widths *(part)* |
| `notes/widgets/notes_component_tools.dart` | Canonical toolbar button/toolbar plus heading, formatting, and insert menu surfaces *(part)* |

Every production Notes feature module above must be listed by exact filename (no wildcard substitutes). Test-only GLM capture fixtures live under `test/notes/fixtures/` and `scripts/manual/` — not production `lib/`.

### 3.5 `lib/l10n/`

| File | Role |
| :--- | :--- |
| `dictionary.dart` | Assembles locale maps; exports `t()` and `currentLocale` |
| `app_locales.dart` | Supported locale codes and labels |
| `category_db_display.dart` | Localized category name display |
| `langs/en.dart` | **Canonical English** (`kEnL10n`) — SSOT for EN keys |
| `langs/ru.dart` | **Canonical Russian** (`kRuL10n`) — SSOT for RU keys |
| `langs/ar.dart`, `langs/de.dart`, `langs/es.dart`, `langs/fr.dart`, `langs/it.dart`, `langs/ko.dart`, `langs/zh.dart` | Partial locale maps layered on English |

### 3.6 `lib/services/`

| File | Role |
| :--- | :--- |
| `notification_service.dart` | Local notifications and plan alarms |
| `plan_alarm_schedule.dart` | UI-free plan reminder schedule specifications, wall-time conversion, dedupe, and limits |
| `unfilled_time_notification_service.dart` | OS notification bridge for unfilled Timeline-gap reminders |
| `health_connect/health_connect_sleep_models.dart` | Health Connect sleep-session/value objects shared by platform adapters |
| `health_connect/health_connect_sleep_service.dart` | Conditional export/facade for Health Connect sleep reads and permissions |
| `health_connect/health_connect_sleep_service_io.dart` | Android/IO Health Connect sleep implementation |
| `health_connect/health_connect_sleep_service_stub.dart` | Unsupported-platform Health Connect stub |

---

### 3.2.P People — Settings-owned personal relationship domain

People is an on-demand Settings feature. External address books stay in a hidden source index and never become visible People merely because a contact exists in a provider.

| Path | Role |
| :--- | :--- |
| `lib/data/people/people_models.dart` | Person, Circle, source-contact and integration domain types |
| `lib/data/people/people_service.dart` | On-demand PocketBase CRUD, photo upload, source-index review/link operations, device/Telegram import and bounded birthday reminder reconcile |
| `lib/data/people/people_device_contacts_bridge.dart` | Explicit user-triggered Android/iOS address-book bridge; no startup scan |
| `lib/data/people/people_integration_service.dart` | Client for server-owned Google/Microsoft/VK/Facebook People source connections and sync |
| `lib/features/settings/people/people_settings_page.dart` | Stable export for Settings → Account → People |
| `lib/features/settings/people/people_settings_page_impl.dart` | People / Circles / Sources page composition and Person/Circle list state |
| `lib/features/settings/people/people_avatar.dart` | Person/source avatar renderer with uploaded-photo and source-avatar fallback |
| `lib/features/settings/people/people_person_editor.dart` | Person editor: photo, contact data, relationship, birthday/reminders, circles and notes |
| `lib/features/settings/people/people_sources_section.dart` | Provider cards, sync/import controls and explicit Add / Link / Ignore / Block review flow |
| `lib/features/settings/people/people_strings.dart` | Feature-local EN/RU copy for the People settings surface |

**People source law:** provider records have explicit review, linked, ignored, and blocked states; only an explicit Add/Link action creates or connects a visible Person. Suppression survives later source syncs. Circles are many-to-many and are not task Categories.

## 4. Repository root (non-`lib/`)

| Path | Role | Notes |
| :--- | :--- | :--- |
| `android/` | Android Gradle project | Flutter-generated + app manifest; build outputs under `android/build/` (gitignored) |
| `ios/` | iOS Xcode project | Flutter-generated; `Pods/` gitignored |
| `web/` | Web shell (`index.html`, icons, manifest) | GitHub Pages base-href `/Counter/` |
| `browser_extension/` | Chrome/Edge/Yandex Manifest V3 companion | Current active record + live timer, Start/Stop record actions, Alt+Shift+L popup, context-menu start, and web-app launch; never writes PocketBase directly |
| `windows/`, `linux/`, `macos/` | Desktop embedders | Flutter platform runners |
| `test/` | Unit/widget tests | `flutter test`; perf and domain tests |
| `integration_test/` | Device integration tests | Emulator/device only |
| `scripts/` | Tooling | `audit/architecture_guard.ps1`, `audit/semantic_color_tokens.py` (strict UI accent color guard), `sync_locales.dart`, `manual/td.ps1` (deploy), structure scan/generator, desktop voice smoke scripts |
| `installer/windows/` | Windows packaging | `counter.iss` (Inno Setup) → CI produces `CounterSetup.exe` |
| `docs/` | Governing documents | See `docs/PROJECT_KNOWLEDGE_PACK.md` (14-doc upload list) |
| `pb_migrations/` | PocketBase schema/data migrations | Versioned server migrations; applied before client release |
| `pb_hooks/` | PocketBase server hooks (JS) | Deploy next to PocketBase binary on VPS |
| `android.ps1` | Local Android APK build | `GIT_COMMIT` / `BUILD_TIME` dart-defines for build stamp |
| `build/` | Flutter build output | **Gitignored** — must not be tracked |
| `exports/` | Script output (e.g. Price Reporter CSV) | **Gitignored** — local only |
| `.dart_tool/` | Dart/Flutter tool cache | **Gitignored** — must not be tracked |
| `update.ps1` | Deploy wrapper | Calls `scripts/manual/td.ps1` |
| `.github/workflows/architecture-guard.yml` | CI structure gate | PRs to `main` (+ `workflow_dispatch`): `architecture_guard.ps1 -Strict` + `git diff --check` (no Flutter) |
| `.github/workflows/deploy.yml` | CI web deploy | Push `main` → strict guard → Flutter web → `gh-pages` |
| `.github/workflows/windows-desktop-build.yml` | CI Windows installer | Manual `workflow_dispatch` → strict guard → Flutter/Inno → `CounterSetup.exe` |
| `.github/workflows/android-apk-build.yml` | Canonical Android ARM64 release | PRs compile/test without distributable APK; `main` restores encrypted permanent signing identity v2, verifies that APK certificate matches, then publishes a signed release artifact |
| `pubspec.yaml` | Flutter package manifest | |
| `analysis_options.yaml` | Analyzer rules | |

### PocketBase hooks (`pb_hooks/`)

| File | Role |
| :--- | :--- |
| `plans.materialize.pb.js` | Owner-only transactional creation/skip of one recurring occurrence; stable operation identity and parent exception updated together |
| `records.interval_sanitize.pb.js` | Enforces non-overlapping primary `records` intervals per `user_id` |
| `auth.request_password_reset.pb.js` | Password-reset request hook |
| `viktor.transcribe_yandex.pb.js` | Authenticated Yandex SpeechKit v3 async recognition start/status (BYOK) |
| `viktor_yandex_speech_helpers.js` | Pure auth and adjacent JSON stream parsing loaded through `require` inside isolated Yandex SpeechKit route callbacks |

Copy `pb_hooks/` beside the PocketBase executable on the server. Client Brain code does not import these; behavior is documented in `docs/POCKETBASE_MANIFEST.md`.

### 3.4.1 Structure refactor modules (2026-07-02 — Pass 3 additions)

| File | Role |
| :--- | :--- |
| `planning/time_view/planning_time_view_host.dart` | `PlanningTimeViewHost` callback surface |
| `planning/time_view/planning_time_view_coordinator.dart` | Time View state fields |
| `planning/time_view/planning_time_view.dart` | Time View composition, cascade, edge scroll |
| `planning/time_view/time_view_canvas.dart` | Proportional day timeline canvas |
| `planning/time_view/time_view_hour_grid.dart` | Hour grid + unscheduled strip |
| `planning/time_view/time_view_card_layer.dart` | Scheduled card stack layer |
| `planning/time_view/time_view_drag_controller.dart` | Vertical drag state/helpers |
| `planning/time_view/time_view_resize_controller.dart` | Edge resize state/helpers |
| `planning/time_view/time_view_drop_preview.dart` | Drop intent / cascade preview |
| `planning/time_view/time_view_settings_sheet.dart` | Time View settings + default plan times |
| `planning/time_view/time_view_search_delegate.dart` | Category default-time search UI |
| `timeline/timeline_header_controls.dart` | List/stats text-mode tabs + record input row |
| `timeline/timeline_workspace_day_arrows.dart` | Desktop Timeline day arrows overlay, positioned in navigation-safe workspace gutters without altering PageView or record width |
| `timeline/timeline_morning_start.dart` | Morning Start Day check-in: sleep confirmation + first Timeline record, gated by device-local preference |
| `shared/sleep_record_policy.dart` | Shared Timeline/Stats policy for sleep detection and wake-to-bed day boundaries |
| `timeline/timeline_day_page.dart` | `TimelineDayCardList`, lazy record list |
| `timeline/timeline_record_card.dart` | `TimelineRecordCard` |
| `timeline/timeline_sleep_details.dart` | Detailed sleep-stage presentation opened from Timeline sleep records |
| `timeline/timeline_helpers.dart` | Shared timeline time/duration helpers |
| `lists/lists_filters.dart` | Tag/category filter chips, chip bar, settings sheet |
| `lists/lists_bulk_actions.dart` | Select-mode header + bulk action bottom bar |
| `lists/lists_empty_state.dart` | Loading / filtered / no-category empty panels |
| `lists/lists_card.dart` | `BacklogPlanCard`, filter chips, semicircle menu |
| `lists/lists_export.dart` | Export visible list as clipboard text |
| `app/shell/app_shell.dart` | Shell dashboard entry/composition root (see §3.1.1) |
| `app/shell/shared/shell_core.dart` | Core shell date/task-loading state *(part)* |
| `app/shell/shared/shell_task_actions.dart` | Shell task/record action orchestration *(part)* |
| `app/shell/shared/shell_edit_hosts.dart` | Timeline/Planning edit-sheet hosts *(part)* |
| `app/shell/shared/shell_tab_host.dart` | Feature tab composition; depends on edit hosts *(part)* |
| `app/shell/shared/shell_more_menu.dart` | More navigation actions *(part)* |
| `app/shell/shared/shell_voice_routing.dart` | Desktop voice command/hotkey/overlay routing *(part)* |
| `app/shell/shared/shell_voice_integration.dart` | Desktop tray/global-hotkey attachment *(part)* |
| `app/shell/shared/shell_lifecycle.dart` | Shell startup/dispose wiring *(part)* |
| `app/shell/shared/shell_chrome.dart` | Responsive shell scaffold/chrome *(part)* |
| `app/shell/shared/shell_top_status_bars.dart` | Top status stack for sync/Profile/time-gap notices |
| `app/shell/shared/offline_sync_status_bar.dart` | O1 offline/sync tap-to-retry status bar |
| `app/shell/shared/shell_shared.dart` | Shell shared helpers |
| `app/shell/shared/shell_form_factor.dart` | Form-factor width resolve |
| `app/shell/phone/shell_bottom_navigation.dart` | `ShellCompactBottomNav` — equal-column phone-safe bottom tab bar |
| `app/shell/phone/phone_shell_frame.dart` | Phone shell frame |
| `app/shell/tablet/tablet_shell_frame.dart` | Tablet shell frame (compact chrome) |
| `app/shell/desktop/shell_side_navigation.dart` | Desktop side navigation |
| `app/shell/desktop/desktop_shell_frame.dart` | Desktop shell frame |
| `plan_time_task_card/plan_card_tags.dart` | Time View tag row/stack/pill widgets |
| `plan_time_task_card/plan_card_layouts.dart` | Time View CardPlan layout variants |
| `plan_time_task_card/plan_card_progress.dart` | Progress/invariant card shells |
| `plan_time_task_card/plan_card_density.dart` | Density bands + measure helpers |

### 3.4.2 Structure refactor modules (2026-07-02 — Pass 1–2)

Explicit manifest entries for `architecture_guard.ps1 -Strict`:

| File | Role |
| :--- | :--- |
| `planning/time_view/time_view_interaction_block.dart` | Time View card pointer/drag/resize zones |
| `planning/time_view/time_view_drag_state.dart` | `TimelineResizeEdge`, gesture phase enums |
| `planning/time_view/time_view_fixed_time_settings.dart` | Fixed-time tag chip settings block |
| `planning/settings/planning_timeline_bounds_sheet.dart` | Visible hour range slider sheet |
| `planning/settings/plan_record_link_settings.dart` | Record→plan suggestion prefs |
| `planning/settings/planning_no_tags_settings.dart` | Synthetic “No Tags” chip prefs |
| `planning/settings/default_plan_category_search.dart` | Default plan category search delegate |
| `planning/settings/default_plan_times_settings_block.dart` | Canonical inline category start-time and timezone editor used in Settings and Time View |
| `planning/settings/default_plan_timezone_search.dart` | Default plan TZ search delegate |
| `planning/widgets/planning_menu_overlay.dart` | Semicircle plan card radial menu |
| `planning/widgets/planning_day_card_list_keep_alive.dart` | List keep-alive wrapper |
| `planning/widgets/plan_card_reorder_settle.dart` | Done-card reorder slide settle |
| `planning/planning_page.dart` | `PlanningPage` + day body state (quick-add tags via controller; Time View via coordinator) |
| `planning/planning_bulk_edit_actions.dart` | Bulk multi-select calendar+time placement, source order, duration preservation and destination-day collision cascade |
| `planning/planning_quick_add_schedule.dart` | Quick-add placement logic (private PlanningPageState part; bounded workday rollover) |
| `planning/planning_quick_add_tags_controller.dart` | Quick-add tag strip state: catalog merge, “No Tags” prefs, creation selection, reorder persistence |
| `planning/planning_page_shell.dart` | Persistent single-day `PlanningSwipeWrapper`, full-width Planning page without side-arrow rails (no full-page PageView) |
| `planning/planning_sort_mode.dart` | `PlanSortMode` + persist index helpers |
| `planning/widgets/planning_bulk_bar.dart` | Bulk selection bottom bar |
| `planning/widgets/planning_filter_controls.dart` | Sort-mode text tabs and settings action |
| `planning/widgets/planning_empty_states.dart` | Planning empty-state widgets |
| `planning/widgets/planning_day_swipe_region.dart` | Native finger-following horizontal PageView of Planning day body, cache-only neighbor previews and settle-only date commits; fixed controls remain outside the pager |
| `planning/widgets/planning_quick_add_strip.dart` | Quick-add tag strip above inline task field |
| `planning/widgets/planning_list_helpers.dart` | Reorder list proxy decorator |
| `planning/widgets/planning_list_grouping.dart` | Category/tag sort grouping helpers |
| `planning/widgets/planning_frozen_day_list.dart` | Offscreen frozen day plan card list |
| `planning/widgets/planning_select_mode_header.dart` | Bulk selection mode header chrome |
| `planning/widgets/planning_category_grouped_list.dart` | Category-sort grouped plan list |
| `planning/widgets/planning_tag_grouped_list.dart` | Tags-sort grouped plan list |
| `planning/widgets/planning_group_section.dart` | Shared grouped-list section widgets |
| `profile/settings/account_settings_section.dart` | Shared `ProfileNameEditor`, signed-in identity and logout action |
| `profile/calendar_integrations/calendar_integrations_section.dart` | In-app Microsoft/Google calendar connection, calendar selection, sync, and per-calendar fallback-category settings |
| `profile/settings/notification_settings_section.dart` | OS notification permission block |
| `profile/settings/security_settings_section.dart` | Authenticated password change, recovery and capability-gated biometric lock |
| `shared/activity_detail_sheet.dart` | Edit sheet router (`ActivityDetailKind`) |
| `shared/planning_task_edit_sheet.dart` | Plan/list task edit sheet |
| `shared/timeline_record_edit_sheet.dart` | Timeline record edit sheet |
| `shared/empty_state_placeholder.dart` | Shared empty-state placeholder |
| `shared/edit_sheet/sheet_autosave_gate.dart` | Debounced edit-sheet autosave gate |
| `shared/edit_sheet/sheet_time_helpers.dart` | UTC/display time format helpers |
| `shared/edit_sheet/sheet_time_picker.dart` | `showAppDateTimePicker`, `AppEditSheetTimeButton` |
| `shared/edit_sheet/checklist_helpers.dart` | Checklist row sync/partition helpers |
| `shared/edit_sheet/plan_repeat_helpers.dart` | RRULE ↔ UI repeat preset helpers |
| `shared/edit_sheet/quill_link_launcher.dart` | Quill note external URL launcher |
| `shared/edit_sheet/quill_toolbar_config.dart` | Planning edit Quill toolbar config |
| `shared/edit_sheet/parallel_record_panels.dart` | Backlog sub-items + parallel child panels |
| `shared/edit_sheet/record_edit_save_policy.dart` | `validateRecordEditSave` / `RecordEditSaveMode` — Timeline record edit Save classify/validate policy |
| `shared/edit_sheet/record_title_assist.dart` | Debounced record title category matcher; keeps Gboard input responsive *(part)* |
| `shared/edit_sheet/record_stopped_time_edit.dart` | Shared stopped-record exact UTC draft resolution and local cache acknowledgement *(part)* |
| `shared/edit_sheet/category_edit_draft.dart` | Plan/record category draft resolve + plan PATCH category relation gate |
| `shared/categories/picker/create_category_from_picker.dart` | `showCreateCategoryFromPickerDialog` — explicit-parent create flow from category picker |

---

## 5. Governing documents

| Document | Purpose |
| :--- | :--- |
| `docs/APP_STRUCTURE.md` | This file — concise canonical structure |
| `docs/APP_STRUCTURE_DETAILED.md` | Bilingual file-by-file guide (EN/RU) |
| `docs/PROJECT_KNOWLEDGE_PACK.md` | Upload checklist for Project Knowledge (not architecture law) |
| `docs/ARCHITECTURE.md` | Data flow, iron laws, optimistic UI, performance |
| `docs/DATA_MAP.md` | PocketBase field names and business IDs |
| `docs/POCKETBASE_MANIFEST.md` | URLs, collections, server hooks |
| `docs/UX_CONTRACT.md` | Tap/save/loading/offline behavior |
| `docs/DESIGN_SYSTEM.md` | Figma → Flutter canonical components |
| `docs/DEPLOY.md` | GitHub Pages deploy + Windows installer |
| `docs/ROADMAP.md` | Current work plan |

---

## 6. Structure audit

Run from repo root:

```powershell
.\scripts\audit\architecture_guard.ps1           # warnings, exit 0
.\scripts\audit\architecture_guard.ps1 -Strict   # fail on any violation
.\scripts\manual\structure_scan.ps1              # optional tree snapshot to docs/reports/
```

**CI:** PRs to `main` run `.github/workflows/architecture-guard.yml` (`Architecture Guard` / `strict-structure`). Web deploy and manual Windows installer workflows also run `-Strict` after checkout, before Flutter. Policy remains `scripts/audit/architecture_guard.ps1` only.

---

## 7. Structure Growth Law

**Permanent rule:** new features integrate into the existing layer map above — no parallel architecture, no duplicate canonical homes.

### Integration

- Pick **one owner layer** per new file: Entry/Shell · Brain/Data · Core/Foundation · Feature UI · Services · l10n · Platform · Tests · Scripts · Docs.
- Extend existing Brain coordinators and focused domains (`records/*`, `plans/*`, `paths/*`, …) instead of new PocketBase I/O paths.
- Compose **canonical** core widgets (`AppButton`, `PlanTimeTaskCard`, `AppLoading`, …) — see `docs/DESIGN_SYSTEM.md`.
- Platform folders stay embedder/config only; product logic stays in `lib/data/` and `lib/features/`.

### File size / decomposition

Split **early** when responsibilities mix or size grows:

| Signal | Action |
| :--- | :--- |
| Feature screen **>1000 lines** | Split shell / widgets / sheets / helpers (see Pass 3 pattern) |
| Brain domain `part` **>1500 lines** | Further domain split under `records/*`, `plans/*`, etc. |
| Mixed domains in one file | Split regardless of line count |
| Generated doc (`APP_STRUCTURE_DETAILED`) | Regenerate; do not hand-edit body |

Full law text: **`docs/ARCHITECTURE.md` §11**.

### New-feature checklist

Before implementation, answer: **owner layer?** · **extends which module?** · **canonical components?** · **DATA_MAP/PB schema?** · **file-size risk?** · **docs/tests update?**

---

## 8. Do not split further without product reason

| Area | Why leave as-is |
| :--- | :--- |
| `plan_service.dart` coordinator | Shared plan cache, streams, wall-time reprojection, CRUD entry — tightly coupled |
| `planning_page.dart` | Day body orchestrator + Time View host; quick-add tags extracted to `planning_quick_add_tags_controller.dart` |
| `database_service.dart` root | Singleton host only (~720 lines); domain logic already in `part` files |
| `record_service.dart` / `category_service.dart` / `profile_service.dart` coordinators | Cross-domain static bridges and shared Brain state |
| Platform folders (`android/`, `ios/`, …) | Flutter-generated runners — not product logic |

One-off Pass 3/Pass 2 extraction scripts (`scripts/pass3_*`, `scripts/extract_*`, `scripts/split_planning_page.py`) were **removed** 2026-07-03 after decomposition shipped. See `docs/reports/FINAL_STRUCTURE_PARITY_AND_DOC_CLEANUP_2026-07-03.md` for acceptance summary.
| `features/paths/widgets/path_edit_sheet.dart` | Path / stage / action editor sheets, item mini-checklist + description editor, and Options-as-delayed-reorder control |

## Unified menu icon ownership (2026-11-05)

- `lib/core/widgets/app_menu_icons.dart` — canonical app menu icon roles mapped to the existing Flutter Material Symbols collection. All navigation and settings menu screens consume these roles. The final icon library can be selected separately without rewriting menu screens.

## Unified menu navigation (2026-11-05)

- `lib/features/profile/menu/life_os_menu_page.dart` — app-wide searchable, grouped settings navigation for compact and wide shells; all destinations delegate to feature-owned screens.
- `lib/features/profile/menu/life_os_settings_tabs_page.dart` — native tabbed Settings page for desktop and mobile; uses canonical AppSettings components, app color families, and feature-owned preference stores.
- `lib/features/profile/menu/life_os_locale_timezone_section.dart` — inline searchable app language and auto/manual timezone controls; favorite timezones for the header picker, device-local preferences, profile Brain saves.

- `lib/features/profile/menu/life_os_planning_settings_page.dart` — full Planning preference screen sharing Time View preference storage and existing controls.
- `lib/features/profile/menu/life_os_sync_status_page.dart` — live PocketBase outbox status and retry screen; also hosts the Settings export controls and local file generation.

- `lib/features/lists/notes_library_preferences.dart` — canonical Notes library view preference and in-memory change notification shared between settings and Notes.
- `lib/features/profile/menu/life_os_notes_settings_page.dart` — real Notes/List settings, backed by the existing preferences and profile fields.


## Category icon families — first implementation phase (2026-11-05, PR #417)

- `lib/core/category_icon_system.dart` renders stable semantic IDs in the pinned Fluent icon system with licensed missing-subject supplements. A new user's Favorites use the curated starter set; previously saved favorites (including an empty collection) remain unchanged. The earlier Heroicons intersection audit is historical only.
- `lib/core/category_icon_catalog_generated.g.dart` retains stable aliases for curated Fluent concepts. Previously saved unsupported identifiers remain stored but display as a neutral folder, not a misleading substitute. See `test/category_icon_pack_test.dart`. Current artwork licenses are bundled in `assets/licenses/category-icons.txt`.

- `lib/features/settings/categories/category_icon_collection_preference.dart` opens on the user's saved Favorites for bulk collection editing, with all icons available via the full catalog and global bilingual search. Adding or removing icons persists locally; the category picker opens on All by default.
- `lib/features/settings/categories/category_icon_picker.dart` is the responsive shared selector used by `category_appearance_sheet.dart` and `category_editor_sheet.dart`, with the full everyday-first catalog selected by default, Favorites with a star, global bilingual search, preview, Outline/Fill switch, and confirmation/cancel. Saved favorites remain device-local; stable category icons sync via the owner-verified revisioned endpoint.
- Existing `icon_code_point` data is not modified by icon picker choices. **Current SVG key/style storage is device-local SharedPreferences**. This is intentionally not marked as fully released: migration of PocketBase category schema, offline outbox and cross-device synchronization is still required; likewise full-app icon renderer adoption beyond the category tree, and catalog expansion beyond the verified starter 14 keys.
- Dedicated GitHub Actions `.github/workflows/icon-packs-qa.yml` uses the **same Flutter 3.41.6 as production** to gate Flutter tests, analyzer errors and a web build. All new native icon registries must compile and their independent catalogs pass tests before publication.

### Context awareness (Android location + Timeline inference)

| File | Role |
| :--- | :--- |
| `lib/data/context/context_awareness_policy.dart` | Pure event parser, home-bound title safety policy and coarse travel label rules. |
| `lib/data/context/context_awareness_coordinator.dart` | Post-auth foreground replay of native events via canonical optimistic record Brain / outbox. |
| `lib/features/profile/settings/context_awareness_settings_section.dart` | Android opt-in, permission state, home anchor and Stop settings UI. |

Native entry: `android/app/src/main/kotlin/com/example/counter/ContextAwarenessBridge.kt` plus MainActivity MethodChannel; no new PocketBase schema. Off unless the user explicitly enables it.

### Shared record and plan editor chrome

`lib/features/shared/edit_sheet/editor_v45_chrome.dart` — shared B1 time card, inline title using canonical `AppTextField`, category metadata, contextual note chrome and feathered actions; host sheets retain domain mutations.

### Shared notes

- `lib/data/plans/shared_note_service.dart` — owner-scoped link management and base-document encoding for shared note edits.
- `web/shared-editor.html` — standalone account-free Web guest entrypoint; release-matched bootstrap with a fallback to the live build marker.
- `lib/data/plans/shared_note_guest_session.dart` — isolated capability-only document read/merge transport, no private Brain state.
- `lib/features/notes/shared_note_guest_app.dart` — guest route hosting the canonical Notes editor; no private account bootstrap.
- `lib/features/notes/note_editor_guest.dart` — guest-only canonical editor persistence and refresh lifecycle.
- `lib/features/notes/note_editor_screen_composition.dart` — common production canvas, block list and toolbar composition for owner and guest.
- `lib/features/notes/widgets/notes_editor_navigation_header.dart` — canonical Notes navigation header and scoped guest status/actions.
- `lib/features/notes/shared_note_guest_unload.dart` — guest-only browser unsaved-draft guard.
- `lib/features/notes/shared_note_guest_unload_stub.dart` — native no-op unload guard.
- `lib/features/notes/shared_note_guest_unload_web.dart` — only the guest draft warning for browser navigation.
- `lib/features/notes/widgets/notes_share_dialog.dart` — existing Notes menu's link copy and revoke dialog, using canonical app controls.
- `lib/l10n/langs/notes_sharing.dart` — shared Notes tools and link-dialog strings, composed into canonical EN/RU maps.

- `test/plan_outbox_read_cooldown_test.dart` covers Android plan read/write delivery despite optional health timeout, confirmed server throttle retention, and independent foreground reads/writes and retry sequencing. Browser journal regressions include the same independent read path and late journal recovery.
