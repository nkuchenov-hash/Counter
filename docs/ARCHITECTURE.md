# LIFE OS: Architecture (PocketBase)

**Runtime law:** The app’s primary backend is **PocketBase** (`pocketbase` Dart SDK). URL, collection names, auth, and **record → category** relations (`category_id`, `category_link` + expand) are defined in **`POCKETBASE_MANIFEST.md`**. **`docs/DATA_MAP.md`** remains the vocabulary for **field names** and business IDs (`user_id`, `record_id`, `plan_id`, `categories.category_id`, etc.).

---

## 1. File hierarchy

| Vault | Responsibility | Rule |
| :--- | :--- | :--- |
| `lib/data/models.dart` | **Data DNA** | Pure data classes. No DB/UI imports. |
| `lib/data/database_service.dart` | **The Brain** | PocketBase SDK coordinator for profiles, categories, records, plans, Paths, and other app-owned collections; focused `part of` modules own domain persistence while this library remains the server-I/O boundary. |
| `lib/data/auth_bridge.dart` | **The Gate** | PocketBase `authWithPassword`, session + secure storage. |
| `lib/shared/time/` | **Shared time** | UTC ↔ profile wall-clock, timezone catalog, `AppClock` / `ProfileTimezoneActions`. No feature or Brain I/O imports. |
| `lib/shared/diagnostics/` | **Shared diagnostics** | Runtime logs (`runtime_log`, `platform_log`, `startup_log`) + kill switches / metrics under `performance/` (`runtime_flags`, `shell_flags`, `rebuild_metrics`). No feature or Brain I/O imports. |
| `lib/shared/voice/` | **Shared Voice (one system)** | Commands, recognition, acceptance routing bridge, reusable UI, platform adapters (`platforms/desktop`, `platforms/mobile`), and diagnostics. Phone/desktop/web/Wear activation paths converge on the same command interpretation. Must not import `features/`, `data/voice/`, `database_service.dart`, or shell tab-state ownership. |
| `lib/shared/categories/` | **Shared Categories** | Presentation lookup, tree helpers/body, picker sheet/form/create dialog, local visibility prefs. Narrow injected contracts only — no `database_service` / `features` / shell imports. |
| `lib/data/voice/` | **Brain Voice** | Parser, domain resolution, normalize, record-submit / command execution, glossary builder, contamination/postprocess, PocketBase cloud STT backend, parser-tied benchmarks. |
| `lib/features/voice/` | **Desktop Voice UI** | Flutter desktop overlay widget, capsule, and correction sheet. |
| `lib/features/settings/voice/` | **Voice settings UI** | Microphone / hotkey / recognizer / diagnostics settings pages. |
| `lib/features/settings/categories/` | **Categories manager UI** | More → Categories band grid, editor/appearance sheets, create dialog, browse panel. |
| `lib/data/plans/diagnostics/` | **Brain plans diagnostics** | Planning-domain duplicate / stream lifecycle log (`plan_duplicate_log.dart`). Lives inside Brain; not shared diagnostics and not feature UI. |
| `lib/data/paths/` | **Path domain** | Durable Path models/revisions + repository; PocketBase I/O is `path_service.dart` as a DatabaseService part. No project-specific templates, Planner scheduling, or marker parsing. |
| `lib/features/paths/` | **Paths UI** | First-class Paths destination. Displays/edits Path domain data only; no project bootstrap, migration, or Planner generation on page open. |
| `pb_hooks/sleep_sync.pb.js`, `pb_hooks/xiaomi_sleep_runtime.js`, `pb_hooks/xiaomi_sleep_bridge.py` | **Server sleep runtime** | Xiaomi Cloud is primary. Server scheduling/import/dedupe must work with every client closed. Governing contract: `docs/SERVER_SLEEP_SYNC_DEPLOY.md`. |
| `lib/app/shell/app_shell.dart` | **The Navigator** | Thin entry re-export; canonical shell under `lib/app/shell/`. |
| `lib/main.dart` | **The ignition** | Calls `ensurePocketBaseReady()`, then restores session and loads profile. |

---

## 2. IDs

- **PocketBase row id:** string primary key on each collection (used in `update` / `delete`).
- **Ownership vs business IDs:** child-collection `user_id` is a PocketBase Relation to 15-char `profiles.id`. Domain business identifiers such as `record_id`, `plan_id`, and `categories.category_id` remain separate application identifiers. **Record REST category payloads** use 15-char `categories.id`, not the category business key.
- **Timeline PATCH/DELETE:** Prefer PB row id from cache (`_pb_record_id` / `id`); resolve business `record_id` to row id when needed.

---

## 3. Core contracts

### P0 — OPTIMISTIC_UI_FIRST (highest interaction priority)

**Optimistic UI is the first execution priority for every supported user mutation.** This is a correctness law, not a performance optimization or a feature flag. It applies equally to Records, Plans, Lists, and shared entry/edit surfaces (Timeline, Planning, Calendar, Voice, and browser extension): create, start, stop, update, delete, completion toggle, reorder, and bulk operations.

1. **Visible intent first (target ≤100 ms):** After immediate validation and any required destructive confirmation, update the canonical in-memory Brain state and *active live UI* synchronously; show a local-action acknowledgment when appropriate. Never wait for PocketBase, id resolution, forced refetch, network retry, outbox flush, diagnostics, expensive projection, or a previous SnackBar animation before the visible state changes. An operation that only updates an invisible cache is **not** optimistic UI.
2. **Durable intent without false success:** Stage the mutation through the existing local write-ahead/outbox path before its server request. Local visual feedback may precede asynchronous device persistence, but the app must not discard the only editable draft, claim durable acceptance, or lose an operation if device staging fails. Restore a recoverable draft/visible state and display one actionable error when local persistence fails. A local-action acknowledgment is **not** a claim of successful server sync.
3. **Server and reconciliation later:** Dispatch PocketBase writes in the background; keep local state and pending-sync indication through ordinary network failure/retry. Preserve auth-pause and stable business IDs for duplicate-safe replay. For non-retriable failures reconcile or restore the affected entity precisely, with one error; keep recoverable failed capture payloads per the lossless-record law. Server remains authoritative for ownership, PocketBase relations, and Singleton Timeline overlap integrity.
4. **No regressions allowed:** Do not move record/plan UI updates behind `await`, re-fetch whole collections after each small mutation, replace active streams with stale snapshots, or let post-sync notifications overwrite a newer optimistic revision. Animations, cache strategies, design, refactors, and preload experiments must yield to this rule. Integrity and recoverability remain mandatory; neither a fast false success nor data loss is acceptable.
5. **Acceptance tests:** With simulated slow/offline PocketBase, verify local visible response and feedback within ~100 ms for create/edit/delete/stop/toggle on Web and Android; verify the data survives restart when staged, eventual sync, idempotency, auth-pause, non-retriable recovery, and no full refresh/flicker. Treat any violation as a P0 blocker under `PERFORMANCE_KILL_SWITCH_LAW`.

- **ACTIVE_STATUS_LAW:** A running interval has `end_time` null and `status == running` (UI also treats any row with `end_time` as closed where noted in code).
- **SINGLETON TIMELINE / NO OVERLAP (Iron Rule):** All primary records form half-open UTC intervals `[start,end)`; two may touch exactly, including equal displayed minutes, but never occupy the same instant. A new start immediately caps its chronological predecessor at the new start (even a longer saved end), and is itself capped at a later known start. Earlier valid gaps, start timestamps, child records and unrelated history are preserved. Completed captures, late legacy stops and server provider imports share chronological placement; manual moves that would introduce a conflict fail atomically. The final SQLite INSERT/UPDATE barrier rejects new overlaps even outside application hooks, using owner-scoped open/end indexes. A legacy-corrupt interval may only contract without growing its overlap; repair previously corrupt history separately with a reviewed backup and guarded exact boundaries. Normal starts never run a history repair scan. The global Stop action and restored stop journal cap each row at its own successor, not a common wall-clock end. `pb_migrations/1797800002_primary_interval_barrier.js`, `pb_hooks/records.interval_sanitize_helpers.js`, `lib/data/records/primary_handoff_projection.dart` and the real PocketBase integration suite are the executable contract.
- **OWNERSHIP:** Every query filters by current user, e.g. `user_id = "<uuid>"` in PB filter strings.
- **RECURRENCE_HISTORY_IMMUTABILITY:** Recurring-plan bulk edits/deletes never rewrite occurrences before the selected boundary. “This and following” is implemented by splitting recurrence history at that occurrence; there is no user-facing whole-series retroactive mutation.
- **INSTANT_PURGE_PROTOCOL:** After confirmation, remove the affected record/plan from active UI immediately, before awaiting PocketBase or a collection refetch. Reconcile/recover only on unrecoverable local staging or non-retriable server failures; ordinary offline failures remain pending.
- **LAW_OF_OPTIMISTIC_UI (Shadow State):** See **P0 — OPTIMISTIC_UI_FIRST** above. All record/plan/list creates, starts, stops, edits, deletes, toggles, and reorders reflect in the active UI within **~100 ms** before remote requests. A local write-ahead failure must not produce false durable success; normal network failures keep pending optimistic state, while non-retriable failures require targeted recovery. Notification timing follows local acceptance, never server latency.
- **OFFLINE-FIRST / LOCAL MUTATION QUEUE LAW:** Record creates (primary, child, and completed, including the past-interval detail editor with Notes/checklist) stage a durable local write-ahead outbox operation *before* any PocketBase POST, after an immediate optimistic shadow; explicit record stops likewise stage the captured UTC end and local-only auth owner before the conditional `POST /api/lifeos/record-handoff/stop` and restore the pending stop after restart. A verified canonical response acknowledges the stop; delayed retries never overwrite a manual boundary, and there is no unconditional PATCH fallback; each intentional create has its own stable business UUID. Completed plan-linked records resolve their uncached plan category during replay, not before durable capture, and authoritative plan reads require the captured owner. Network failures never discard staged input, and server replay checks for that UUID before POST to avoid duplicates after uncertain responses. A primary-start replay with a unique owned UUID already committed is acknowledged using the current canonical row, even after a later explicit time edit; an old start request cannot restore the original time, stop neighbors again or block subsequent queued operations merely because the start changed. Mutation queue writes and individual operation acknowledgements are serialized so an in-flight flush cannot erase newer user actions. Permanent server validation errors retain the failed create and its payload for diagnosis/correction instead of silently dropping it. Other retriable network/backoff failures enqueue local mutations and keep the optimistic UI. Do **not** roll back on normal internet loss; roll back only on non-retriable validation/schema errors for mutations without durable create recovery. Pending mutations drain on boot, reconnect, app resume, login/session restore, and tap-to-retry. 401/403 pauses sync until valid auth/session is restored. The server remains final authority for Singleton Timeline Law and overlap cleanup. Anchors: `lib/data/local_sync/record_mutation_outbox.dart`, `lib/data/local_sync/plan_mutation_outbox.dart`, `lib/data/local_sync/offline_sync_state.dart`, `lib/data/local_sync/sync_manager.dart`, `DbCoreExtension.flushPendingLocalMutations`, `RecordServiceExtension.flushPendingRecordMutations`, `PlanServiceExtension.flushPendingPlanMutations`, and shell presentation `lib/app/shell/shared/offline_sync_status_bar.dart`.
- Record scalar edits (metadata, notes/checklist, time, category, linked plan) use the same write-ahead contract: apply the verified owner's local row, save an exact coalesced journal revision before any PATCH, and signal Save only after local acceptance. The remote replay resolves a missing plan category/REST id in the background, retains rejected payloads, and acknowledges only a verified canonical record row. Pending edits overlay boot/refetch and earlier acknowledgements; valid interval and owner checks remain mandatory. A rejected local journal write restores an unchanged optimistic row, not a newer edit. Local edit revision stamps drive stream updates without serializing rich note content on timeline ticks. Time drafts are marked accepted only on a durable receipt; both Close and X retain the editor on a local journal failure so the exact interval can be retried. Record replay does not await aggregate pending-count reads of unrelated journals.
- **Timeline day projection:** warm snapshots, rendered bodies and render-ready row VMs are invalidated on record cache mutation, not merely when row count changes. Same-day reads reuse the current projection; the wider warm window waits behind the deferred history index and non-critical bodies yield between dates. Never eagerly rebuild the whole warm range on a mutation. Disk warm rows are derived, owner-scoped data, not a second authority over the flat records and journal; they cannot be treated as current until reprojected. Session changes cancel pending warm work.
- Category sibling reorders paint the tree immediately and capture the complete sibling ordering in one owner-scoped category outbox write. A cross-parent move captures the exact parent relation and both sibling orderings in one local journal write; undo uses the same path. Other sibling groups and newer undo revisions survive an in-flight older PATCH. Pending parent/order fields overlay boot/refetch before connecting the tree. Cyclic incoming relations are made visible locally without automatic server edits. A verified PATCH updates an existing cached row before its exact journal revision is acknowledged. Remote rows are replayed individually (not a server-side transaction); locally rejected stages restore the last accepted ordering. Lifecycle flush waits only for local capture. Passive reads assign missing orders locally, without writing stale server snapshots back.
- **Sync session isolation:** Connectivity probes, retry timers, and queue-count snapshots are scoped to the current session generation. On sign-out invalidate volatile diagnostics and outstanding callbacks; never delete durable journals. Counts use one captured owner/alias set across independent journal reads and only publish an unsuperseded snapshot.
- **Record create receipts:** A plain create may acknowledge its durable intent only after a response or exact business-UUID lookup proves the captured authenticated owner and valid system row ID. A duplicate/ambiguous lookup or mismatched response remains queued; bounded requests use the captured session token and cannot insert data into a replacement account. The server independently serializes same-owner UUID creation.
- **Interactive plan creation:** Planner quick-add and the new-plan editor accept the durable local write before waiting for a server row. Category/tag relation resolution can be deferred to the existing journal worker; an unverified relation is never sent as a system ID. A pending card becomes eligible for local edits, order, completion, drag and resize once its owned UUID create is durably staged, not after the remote POST. The quick-add completion can acknowledge the local gesture immediately while awaiting its staging future, without mistaking a painted placeholder for a saved plan. Calendar and Lists use the same local eligibility; the Brain owns rollback of the edits rather than feature code preapplying them. Server delivery remains separately pending. At boot, pending owned creates and their queued scalar updates are reprojected from the journal, not from stale warm snapshots. Existing-row scalar and batch edits also capture a local-only, identity-checked recovery projection in the same journal transaction; it is never sent as a PATCH field. Older metadata-free edits remain replayable but cannot reconstruct an evicted base row. Gesture cleanup cannot remove an unsynced overlay before its receipt is acknowledged. Overlay identity wins over a confirmed row with the same business id until the exact journal receipt is acknowledged.
- **Today's automatic plan placement:** New dated plans without an explicit clock use the earliest fitting slot at or after the current profile-wall time (rounded forward to the existing five-minute grid). Both nearest-slot and after-last modes honor this floor; explicit times, other selected dates, existing plans and the existing full-duration workday rollover are unchanged.
- **Time View scalar cascade:** non-virtual drag, resize and automatic overlap normalization use the same local atomic schedule batch as bulk editing. A not-yet-durable linked quick-add must finish staging before the whole gesture is accepted; stale automatic projections are ignored. The Brain paints and journals the changed block once, rolls the unchanged optimistic rows back if staging fails, and does not send individual competing PATCHes. Mixed virtual recurrence materialization remains a separate path and is not atomic with the scalar batch.
- **Plan reorder durability:** Every completed Planner or Lists reorder stages its changed scalar order fields in one local journal transaction immediately after the optimistic projection. Only remote replay is coalesced; there is no pre-journal debounce. A failed stage restores only unchanged optimistic rows.
- **Record-to-plan picker:** the link picker opens from the Brain's local day projection before any remote refresh; existing relation choices remain usable while fresh options load in the same modal. The refresh is scheduled after the first frame and ignored when the record editor, wall day or profile changes. Only materialized PocketBase relation IDs are selectable; this is not a guarantee of remote mutation acceptance.
- **Plan edits and Notes draft durability:** Normal plan updates stage the captured owner-scoped mutation, then request the single in-process outbox drain rather than dispatching a competing direct PATCH. Scalar schedule/order/completion batches project together and commit all local journal rows atomically; failed staging rolls back only unchanged optimistic rows. The worker resolves one exact owned plan identity and acknowledges only a matching PATCH receipt. Interactive actions accept durable local staging; dependent Viktor writes explicitly wait for a bounded server confirmation. Notes save only the editor-owned title and document, retain dirty revisions through a failed journal write, and guard normal Done/back/note switches before leaving. Session generations isolate editor counters during sign-out. This does not impose cross-device version ordering or guarantee a draft survives abrupt termination before its debounce. PocketBase failure logging records bounded structural diagnostics rather than complete request bodies, filters, auth IDs or response text.
- **Notes and plan deletion:** Empty-note creation on all platforms uses the local backlog order and opens only after the stable business-ID create is durably staged; typed Lists input remains until acceptance. Timestamp hydration is scoped to the current authenticated session, and blank document edits explicitly clear the plain-text mirror while preserving their document metadata. Visual overlay cleanup never cancels a journal entry. Non-virtual plan/list/note deletions hide rows immediately, stage an owner-scoped business-ID deletion before server resolution, and restore pending tombstones on boot. Replay requires one exact owned row, pins authorization, retains ambiguous/absent identities rather than falsely acknowledging cancellation, and clears the hide only after the receipt is durably acknowledged (validation rejections restore visibility). Recurrence exceptions continue through the existing virtual path. Untouched plan creates in another client may still require an atomic server cancellation protocol; a missing row alone is not proof.
- **Parallel record editor:** the visible child-activities tab reads one owner-scoped Brain projection of running and completed children, including pending local stops and legacy parent keys. It reacts to canonical timeline events instead of independent 60-second polling reads; hidden kept-alive tabs skip the projection and catch up on activation. No direct server query is needed to render or refresh the lists.
- **Global stop bridge:** Browser extension and Wear fallback stage the known owner's running primary rows before discovering further server rows. All targets share the captured UTC stop intent but each end is capped at its own chronological successor; starts after the captured instant are excluded and the bounded stale-row scope is retained. A failed discovery is not an authoritative empty result. Browser early acknowledgement describes durable local acceptance; the temporary page waits for a drain attempt, and offline work remains in the existing journal.
- **Record delete durability:** Known record deletions hide the targeted row immediately (including the active timer resolver), but report local acceptance only after the owner-scoped delete intent is staged. Rebuild the hide from the journal after cache reload; the drain confirms server deletion before acknowledgement. A stale system ID is rechecked against the owned business identity on 404. Confirmed absence protects concurrent snapshots; definitive validation rejection restores visibility and retains the failed journal entry for diagnosis. An unresolved local-create cancellation remains queued rather than being silently acknowledged without a proven server identity.
- **Plan journal isolation/replay:** New plan creates, edits and deletes store the original PocketBase auth row ID as local-only `owner_id`; the active profile business UUID is not the auth ID. Legacy create payloads and explicitly marked Android note drafts retain their original ownership. Unknown/conflicting legacy ownership and damaged journals are retained without replay, reassignment, or destructive coalescing; the existing sync indicator shows a journal issue rather than false success. A rejected or unresolved replay remains in the journal; only confirmed writes (including an idempotent DELETE 404 with a known row ID) are acknowledged. Later operations of the same plan and explicit dependent parent relations wait, while unrelated owned operations may proceed until session/auth or transport backoff stops the pass.
- **Journal failure isolation:** Record, plan and current-owner category journal counts are refreshed independently. An unreadable journal retains its last known count and keeps the existing sync-error indicator active even when the known total is zero. Category envelopes must be valid; failed parsing never authorizes overwrite. A rejected category PATCH remains durable while other independent category rows can proceed; account/session changes, authorization and transport failures stop the pass, with existing bounded retry. Missing category row resolution refreshes the catalog at most once per pass. Record captures and newly staged stops with an explicit different auth owner are preserved but excluded from the active profile’s pending count; unowned capture payloads keep the journal-error indicator active, and legacy edits/stops/deletes without captured ownership remain visible for recovery.

- **SERVER_SLEEP_SYNC_LAW:** Completed sleep ingestion is server-owned. **Xiaomi Health cloud is the primary production source**; Flutter foreground reconciliation is convenience/refresh only and must never be required for correctness. The server uses the current Xiaomi `/app/v1/relatives/...` aggregate/raw/latest endpoint family; historical `/app/v1/data/...` endpoints are fallback only. If the current profile-local day has no Xiaomi sleep, the server retries every **15 minutes regardless of configured morning time**, and performs the same self-heal on PocketBase bootstrap. Xiaomi may revise one night’s boundaries and therefore external id; strongly overlapping Xiaomi intervals (≥60% of the shorter interval) are deduped while separate naps remain. Imported sleep is authoritative over a preceding root record that crosses `sleep.start_time`, which must be closed at that boundary. Full operational contract: `docs/SERVER_SLEEP_SYNC_DEPLOY.md`; schema: `docs/POCKETBASE_MANIFEST.md`; field vocabulary: `docs/DATA_MAP.md`.
- **LAW_OF_THE_MAIN_THREAD (Iron Rules):**
  - **~100ms visual feedback:** User gestures must reflect in the UI within about **100ms** (optimistic/shadow first).
  - **Zero-await UI:** Do not `await` network, DB writes, or Wear sync **before** the UI updates for that action; use **`unawaited`** background sync with rollback on failure.
  - **Heavy work off the hot path:** Large JSON parsing, big list scans, and expensive filters should yield or run in a **background isolate** when they would stall frames.
  - **No blocking init on record path:** STT prewarm, ghost cleanup, plan outbox flush, and optional realtime **must not** block start/stop of a record.
  - **Wear:** Phone↔watch `MethodChannel` lives in `lib/features/wear/`; `DatabaseService` only has a **Wear-lite** bootstrap that avoids awaiting non-essential work (e.g. records realtime on watch).
- **PERFORMANCE_KILL_SWITCH_LAW (Iron Rule — P0V):** Performance, responsiveness, and stability are **sacred**. The app must **never** become slower, crashier, less responsive, or less immediately reactive because of a preload/cache/render/design experiment. **Worst failure ≠ imperfect UI; worst failure = damaged speed, stability, instant feedback, or basic usability.**

  **Hard-stop conditions** — if any change causes any of the following, work **stops immediately** (no feature/design/preload continuation until fixed):
  - Slower startup
  - App freeze or crash
  - Swipe jank regression or broken short swipe
  - UI action not reflecting immediately (~100ms)
  - Record/plan create not appearing instantly without refresh
  - Optimistic UI broken; active stream disconnected from live data
  - Visible loader replacing already loaded content
  - Partial card render before full card render
  - Massive console/log spam
  - Massive projection/rebuild of invisible data
  - Mounted widget explosion / OOM risk or significant memory growth
  - Background work on gesture hot path
  - Network wait before local UI update

  **Required emergency response:**
  1. Disable the offending experiment **by default**.
  2. Restore last known stable behavior.
  3. Restore instant optimistic/local UI.
  4. Remove hot-path overload.
  5. Only then continue with smaller scoped fixes.

  **Preload rule:** Preloading is allowed only if it makes the app **faster** without increasing crash risk or blocking startup. A preload that slows startup, causes memory pressure, breaks optimistic UI, or creates stale screens is **worse than no preload** and must be disabled.

  **Snapshot/cache rule:** Snapshots and render DTOs are helpers only. They must **never** replace active live optimistic sources; **never** suppress active Timeline/Plans updates; **never** force refresh to see newly created data.

  **Logging rule:** Verbose diagnostics must be gated. Release web/APK must **never** flood console/logcat with per-row/per-card/per-plan spam. Batch summary logs are debug/profile only.

  **Hot path rule:** Swipe, startup, text entry, record create/start/stop, plan create/update, tab switch, Flutter `build()`, sort comparators, painters, layout callbacks, gesture-update callbacks, high-frequency listeners, and periodic visual timers are hot paths. No full-history scan, full-plan projection, repeated full-list transformation, cache/database traversal, network wait, logging storm, or heavy rebuild may run **synchronously** on these paths.

  **Reactive UI hot-path law (added after the 2026-08-25 Plans > Time View CPU incident):**
  - **Compute once, reuse many times.** Expensive derived values such as timezone projections must be calculated once per item per rebuild/input revision and reused. Calling an expensive projection from a sort comparator is forbidden because comparator execution multiplies cost to `O(N log N)` comparisons.
  - **No duplicate full passes without proof.** A rebuild must not sort/project/normalize the same collection and then repeat the same full pass later in the same render path unless the second pass is unavoidable, documented, and covered by a regression test/budget.
  - **Offscreen pages are operationally idle.** `PageView`, `IndexedStack`, keep-alive, and prefetched pages may preserve UI state, but invisible pages must not perform domain refreshes, expensive projections, global-stream reactions, periodic timers, or resource loading unless that background behavior is explicitly required. Heavy listeners/work must be gated on active/visible state.
  - **Invalidate the smallest visual scope.** Clock/now-line/progress updates should rebuild/repaint only the local visual owner. A periodic timer must not trigger a full-page rebuild merely to move a local line. Timers, tickers, and subscriptions must be cancelled in `dispose()`.
  - **Release diagnostics stay off hot paths.** Per-plan/per-row lifecycle diagnostics default OFF in release and must not become part of normal render cost.
  - **Performance bugs become executable contracts.** Every confirmed hot-path regression must add a regression test or measurable budget preventing the same shape from returning. Plans > Time View is guarded by `test/plans_time_performance_contract_test.dart`: no projection inside the sort comparator, no duplicate projection/sort across the main hour-grid rebuild, active-page-only background work, bounded timer cadence, and release diagnostics disabled.
  - **Compilation is not performance proof.** Changes touching Time View projection/sorting, Planning lifecycle/listeners, PageView day mounting, periodic timers, or performance flags must run the focused performance contract plus relevant Time View tests and the normal architecture guard before merge.

  **Code anchors:** `lib/shared/diagnostics/performance/runtime_flags.dart`, `lib/shared/diagnostics/performance/shell_flags.dart`, `test/plans_time_performance_contract_test.dart`. Experimental preload/render paths default **off** until proven stable on **web and Android**.
- **STATE_RECONCILIATION:** 404 → purge ghost rows / revert optimistic state.
- **PATH_DOMAIN_OWNERSHIP:** Paths is a first-class domain: feature UI lives in `lib/features/paths/`; models/revision orchestration live in `lib/data/paths/`; PocketBase I/O stays in the DatabaseService part `paths/path_service.dart`; shell owns navigation only. Runtime marker parsing and project-specific Path templates are forbidden.
- **PATH_OPEN_IS_READ_ONLY:** Opening or switching to Paths must never create, migrate, retire, canonicalize, publish, or schedule data. Repair/migration/publish/Planner generation are explicit actions/services.
- **ACTIVE_PATH_GATE:** `paths.active_revision_link` is the sole executable revision relation. Planner may consume only that revision through `PathPlannerBridge`; draft/review/unreferenced published revisions never leak into the schedule.
- **AI_PATH_TOOL_BOUNDARY:** AI never receives SQL, PocketBase-admin, shell, filesystem, or arbitrary write access. Future AI Path editing must produce validated proposals through app-owned Path tools; sensitive publish/delete/bulk operations require explicit approval plus audit/undo.

---

### Viktor direct action routing and auto-fill boundary (2026-11-17)

User-asserted "move yesterday's incomplete plans to today" is a typed, provider-independent request handled by `ViktorDateScope.directYesterdayCarryForward`, the usual Brain read/preview, user approval, and existing owner-scoped atomic commit. Fixed-category source clocks no longer veto a deliberately selected day transfer; unrelated fixed target blocks remain immutable. Qualifiers, exclusions, and alternate dates are not silently widened.

`ViktorMultiPlanProposal` supports both exact explicit clocks and sequential first-fit placement for user-unspecified clocks, with one optional last `fill_remaining` plan bounded by the next commitment or 23:59. The request-local profile clock anchor is frozen across preview and apply, and the server still validates concrete UTC intervals atomically. An actionable user request with no valid tool result cannot be treated as an answer: the model gets one bounded tool repair/observation, otherwise a short factual no-write message replaces speculative menus. Compound Record+Plan transactions remain separate domains and must not fake atomic success.

### Viktor atomic multi-plan and carry-forward boundary (2026-11-17)

New timed plans in a single approved request use `ViktorMultiPlanProposal` (read-only scope and collision preview) and `ViktorAtomicCreateGateway` (single authenticated `POST /api/viktor/schedule/create`). The PocketBase hook owns a transaction over all creates, validates plan/category ownership, rejects overlaps, and recognizes an exact replay by deterministic per-item business UUID. It returns IDs for independent client read-back. **No fallback to independent `addPlanningTask` calls or partial success** after an ambiguous response. Only explicit user-approved multi-create is eligible. The model cannot pass raw rows directly to PocketBase.

Existing-plan moves remain under `ViktorAtomicBulkGateway` and `POST /api/viktor/schedule/commit`, never the creation endpoint. An omitted target clock means first-fit placement by the Brain around existing commitments, after today's current profile-wall time. Explicit hours stay fixed. The source fingerprint is rechecked before saving; no outbox/optimistic start/stop, schema, time zone or unrelated app paths change.

### Viktor recovery boundary

Viktor's model may propose a different application action after a **pre-write** validation failure, with at most two additional non-mutating read observations before finalizing a different proposal. A changed proposal is always previewed against fresh Brain state and explicitly approved before execution, even if the ordinary one-action policy would auto-apply it. If the attempt still fails for a **schedule command**, Flutter reports the concrete failure and no-write/uncertain-write state without asking repetitive arbitrary-option questions. The `advice_only` provider path remains available for non-schedule domains, server-forces `actions: []`, `continue: false`, and Flutter ignores returned actions. No write replay after a commit has started because the outcome may be uncertain. Existing PocketBase ownership, fixed-time, recurrence, timezone, offline-first, and optimistic UI laws remain intact.

## 4. API shape

- **No Noco `fields` wrapper.** Requests use flat JSON maps. Checklist / long JSON fields are stringified where the schema expects strings.
- **Relations:** `records.category_id` and `records.category_link` → `categories.id` (15-char in POST/PATCH body); list with `expand: category_link` to hydrate timeline category data. Business slug (`categories.category_id`) is **not** valid in record relation fields.

---

## 5. Planetary time

- **STORAGE:** UTC ISO8601 in DB.
- **OFFSET:** `timezone_offset` + `preferred_timezone` from profile drive wall-clock grouping (see existing Brain helpers).
- **Optional device-auto mode (2026-11-18):** `TimezoneQuickPreferenceStore` stores auto/manual mode and starred quick zones locally per account/device, not in PocketBase. Only when explicitly enabled, the OS IANA time zone (`flutter_timezone`) is reconciled into the canonical profile timezone after the first app frame and on app resume. IP/VPN geolocation is never used. No `DateTime.toLocal()` for persisted day keys; UTC storage and Brain projections are unchanged. Any valid IANA profile zone, including zones outside the five historical presets, must project with DST-aware `timezone` rules.
- **BANNED:** `DateTime.now().toLocal()` for **persisted** grid keys; use profile offset patterns already in the codebase.

---

## 6. Categories & planning

- Category names, colors, localized names, keywords and default plan clocks paint locally and use the owner-scoped mutation journal; Save closes only after the local receipt, not a PocketBase response. Time-only edits preserve the independent timezone rule. Rejected local storage restores the previously accepted metadata. Explicit `profile` and fixed IANA rules remain distinct from inheritance. Server schema rejection remains pending and visible through sync-error state.

- Category catalog snapshots are eligible only when every returned row proves the verified auth/profile owner or its explicit legacy business alias. Scoped and legacy disk files are read with per-row ownership validation; unverified rows are retained on disk, never displayed for another account. Full-catalog refresh alone writes the active+archived boot cache; owner/session changes and older concurrent catalog read generations cannot publish stale results. A transient empty response does not erase the known active-owner catalog.
- **Record category API law:** POST/PATCH on `records` must send the **15-char** `categories.id` in **both** `category_id` and `category_link`. The Brain may hold business slugs in cache/UI but normalizes before network I/O (`_normalizeRecordCategoryFieldsForPbApi` / `_mapCategoryIdToLinkForPb`). Sending a business slug (e.g. `"life"`) causes PocketBase **400** `validation_missing_rel_records`.
- **WORD_MATCH_LAW:** Whole-word matching on `title.split` for auto-category (no substring fuzzy).
- **Planning tasks:** Loaded from PocketBase `plans` collection with expands as implemented in `database_service.dart` (not a separate Dart `Plan` model — use `PlanningTask` / record maps).
- **Recurring virtual occurrence edit:** Editing/completing a virtual instance stages an owner-scoped local create with a unique, durable business UUID. PocketBase atomically creates the materialized row and adds the parent exception; a retry must prove the same business UUID and both rows, never substitute an independently edited occurrence. Virtual delete/cancellation stages a separate durable skip; the same transaction suppresses the occurrence and cancels an explicitly selected pending materialization, without recreating prior skips. Single-occurrence edits of existing materialized rows use the normal local update journal. Series split remains a separate operation.

### 6.1 Paths → Planner

- A Path describes **why/where** a project is going; Planner owns **when** executable actions occur.
- Path structure is project-agnostic: goal, ordered stages, stage completion criteria, concrete actions, expected results, dependencies/constraints/risks/decisions as those fields become durable.
- Durable project identity lives in PocketBase `paths`; append-only snapshots live in `path_revisions`. `plans` is not Path storage.
- `paths.active_revision_link` relates the project to one executable revision; editing an active Path writes a new revision before switching the pointer.
- Opening Paths is read-only. User edits publish explicit revisions; schema/data migration is server-owned under `pb_migrations/`; scheduling is Planner-owned.
- Every Path → Planner flow must enter through `lib/data/plans/path_planner_bridge.dart`, whose source tuple is `path_id + revision_id + action_id`; direct Path scheduling elsewhere is forbidden.
- Project names/content are data, never runtime architecture. No KADR/GOLOS/Игропоиск/etc. bootstrap profiles may live in `lib/data/paths/`.

---

## 7. Tags & many-to-many

- Implemented via PocketBase relations / junction as in the Brain (`tags_link`, etc.). Follow `POCKETBASE_MANIFEST.md` and `database_service.dart` for the live schema.

---

## 8. Web / hardware

- **Voice / STT:** Immutable rules in **§9 Voice Input Protocol** — do not “clean up” without preserving bilingual toggle, session persistence, and web BCP-47 bypass semantics.
- **Biometrics and other capabilities:** guard with `kIsWeb` and platform capabilities as in `app_shell` / services.
- **Records realtime:** After a valid session, the Brain subscribes to `records` (`subscribe('*', …)`) so **Web and mobile** share the same in-memory cache updates from server pushes; login flows must re-arm this subscription if init ran before auth. A full-list response must not overwrite REST or SSE confirmations received after that GET began; compare available server `updated` revisions, preserve confirmed deletion tombstones during concurrent reads, and discard responses from previous auth sessions. This requires no extra network requests.
- **Server sleep:** Xiaomi sleep ingestion is not a client/hardware feature path; it is a PocketBase server subsystem governed by **SERVER_SLEEP_SYNC_LAW** and `docs/SERVER_SLEEP_SYNC_DEPLOY.md`. Client lifecycle hooks may refresh/reconcile presentation but cannot become the primary scheduler.

### 8.1 Omni-Picker (UI Iron Rule)

- **Omni-Picker Law:** Date and Time selection must always happen simultaneously within a single unified dialog or sheet. Never chain `showDatePicker` and `showTimePicker` consecutively.
- **Implementation:** `lib/core/widgets/omni_date_time_picker_dialog.dart` is the canonical selector for all surfaces. Combined date/time uses one near-full-height bottom sheet, or a full-screen route on short phone viewports. Explicit date-only and time-only selectors use content-sized bottom sheets. Each applicable field accepts manual input and is synchronized with its calendar or minute-precision wheel. The `showAppDateTimePicker` entry point in `lib/features/shared/edit_sheet/sheet_time_picker.dart` supplies profile-wall values; never infer a timezone conversion inside the picker.

---

## 9. Voice Input Protocol (Immutable)

Voice Input Protocol (Immutable):

Bilingual Toggle: STT operates on a strict [App Primary Language] <-> English toggle.

Session Persistence: Switching languages mid-dictation MUST preserve the existing transcript, restart the session with the new localeId, and append new text.

Web vs. Mobile STT: Web (kIsWeb) MUST use strict BCP-47 tags (e.g., ru-RU) bypassing the plugin's empty locale list. The UI toggle visibility depends ONLY on the app's currentLocale state, never on the STT plugin's initialized locales.

---

## 10. Cross-references

| Document | Role |
| :--- | :--- |
| **POCKETBASE_MANIFEST.md** | PB URL, collections, `category_id` / `category_link`, auth. |
| **DATA_MAP.md** | Field naming reference (legacy Noco table UIDs are historical only). |
| **APP_STRUCTURE.md** | Layer map, import boundaries, Structure Growth Law. |
| **SERVER_SLEEP_SYNC_DEPLOY.md** | Xiaomi Cloud server sleep architecture, freshness, cadence, dedupe, fallback and production verification. |

---

## 11. Structure Growth Law

New features must integrate into the **existing** architecture — not parallel folders, duplicate Brain paths, or feature-local “mini frameworks.” Every new file must have **one clear owner layer**: Entry/Shell, Brain/Data, Core/Foundation, Feature UI, Services, l10n, Platform, Tests, Scripts, or Docs. Under `lib/`, the only top-level owner directories are `app/`, `core/`, `data/`, `features/`, `l10n/`, `services/`, and `shared/`; introducing another top-level runtime layer is an architecture violation, not a convenience.

**Integration rules:**

- Extend the canonical screen, service, Brain module, or shared widget that already owns the domain.
- Do **not** create duplicate local components, duplicate PocketBase constants, duplicate offline/outbox paths, or duplicate timezone/date helpers when a canonical home exists (see `docs/APP_STRUCTURE.md`, `docs/DESIGN_SYSTEM.md`).
- PocketBase schema or field-name changes require **`docs/DATA_MAP.md`** and **`docs/POCKETBASE_MANIFEST.md`** updates before client behavior ships.
- Server sleep behavior changes require `docs/SERVER_SLEEP_SYNC_DEPLOY.md` plus the executable checks in `scripts/audit/deployment_contract.py`; changing only code is an architecture violation.

### File size / decomposition law

Large files must **not** grow without bound. When a file mixes responsibilities or approaches risky size, **split early** into focused modules:

| Layer | Split pattern |
| :--- | :--- |
| **Feature UI** | Screen shell · widgets · controllers/helpers · sheets |
| **Brain/Data** | Domain parts under `records/*`, `plans/*`, `paths/*`, `categories/*`, `profile/*`, `local_sync/*`; keep coordinators thin |
| **Core widgets** | One canonical component per file; small private layout helpers only |
| **Platform** | Native/runner/config only — **never** absorb product logic |
| **Docs/scripts** | Generated or reference material may be large if clearly marked generated/reference |

**Growth thresholds and CI ratchet:** Dart UI/coordinator files have a **1000-line** structural threshold; focused Brain domain parts have a **1500-line** threshold. These are not commands to split an existing file merely because of line count, but `scripts/audit/repository_hygiene.py` prevents new files from starting above the applicable threshold, prevents a file from crossing it, and prevents an already-oversized grandfathered file from growing further. A file mixing unrelated responsibilities must still be split regardless of line count. The same ratchet rejects newly added developer-workstation absolute paths in runtime/build/tooling code.

### New-feature checklist (required before implementation)

Every new feature prompt must answer:

1. Which **existing layer** owns this feature?
2. Which **existing screen / service / Brain module** does it extend?
3. Which **canonical components** does it use (`AppButton`, `PlanTimeTaskCard`, Omni-Picker, offline banner, etc.)?
4. Does it need **PocketBase schema / DATA_MAP** changes?
5. Does it create a **file-size or mixed-responsibility** risk?
6. Do **docs / tests / APP_STRUCTURE_DETAILED** need updates?

Run `.\scripts\audit\architecture_guard.ps1 -Strict`, `python scripts/audit/repository_hygiene.py`, and `python scripts/audit/documentation_parity.py` after structural edits. Regenerate `docs/APP_STRUCTURE_DETAILED.md` after tree changes.


## Browser companion boundary

The Manifest V3 companion under `browser_extension/` is a projection/action client for the authenticated LIFE OS web app, never a PocketBase client. It must not copy PocketBase auth tokens, credentials, collection logic, or direct row mutations into extension code.

The canonical current-record state is resolved by Brain from the primary running record and reduced to a bounded browser projection (active flag, title, category path/color, start time, record id, theme/locale metadata). The authenticated web shell mirrors that projection to browser-local storage for the extension to read. The elapsed timer is rendered locally from the canonical start timestamp; timer ticks never cause backend polling.

Browser-local and open-tab snapshots are presentation caches only. They may render immediately, but they are never proof of freshness: each popup open starts a canonical `bridge_sync`, and an already open popup periodically requests the same Brain-backed refresh. Refresh calls are de-duplicated in the service worker so overlapping polls do not boot multiple bridge tabs.

Start/Stop commands are one-shot requests handled by `lib/app/shell/shared/shell_browser_extension.dart`. Start delegates to the existing `DatabaseService.startTimer` / primary Highlander path; Stop delegates to the existing Brain stop path. When no LIFE OS tab is open, the service worker may create an inactive same-origin bridge tab, but it must wait for Brain confirmation (including the primary network chain for Start) before closing it. Request IDs remain locally deduped.

This boundary preserves single PocketBase ownership, category inference, singleton-running semantics, optimistic/offline behavior, timezone rules, and the performance kill-switch contract.

## Viktor integrated AI (draft BYOK beta, 2026-10-20)

One Viktor full-screen UI (`lib/features/viktor/viktor_chat_page.dart`) replaces the legacy floating microphone and Smart Plan sheet. The server route `POST /api/viktor/propose` returns **untrusted proposals only**; model output passes `lib/data/ai/viktor_action_contract.dart`. `ViktorExecutor` resolves objects against the signed-in Brain, checks freshness, previews actual times and requires confirmation. Recurring instances and pinned plans cannot be moved by a cascade. Mixed independent writes are blocked to prevent partially successful batches. **BYOK** is available to authenticated Free/Pro accounts; the user provides a transient provider key. Hosted mode is disabled until production quotas, billing and metering are implemented. Beta gates: `docs/VIKTOR_BETA_RELEASE_CHECKLIST.md`.


### Viktor cloud speech input (2026-10-20)

`ViktorVoiceRecorder` (`lib/data/ai/viktor_voice_recorder.dart`) uses existing platform `record` package with streamed PCM16, live amplitude/time feedback and WAV wrapping. `ViktorVoiceGateway` is the Brain-owned authenticated transport for `/api/viktor/transcribe` (PocketBase hook). It only submits captured WAV plus an ephemeral personal provider key. The backend restricts provider URLs to OpenAI, Groq or Gemini; OpenRouter text users supply a separate speech-provider API key. No browser native speech service, no phone-local dependencies, no unmetered hosted provider keys. The editable transcript remains in the Viktor input until the user sends it; model action mutations retain preview/confirmation.


### Viktor two-card swaps and Russian LLM adapters (2026-10-20 candidate)

`swap_plan_positions` is a new strict model-independent action. `ViktorSchedulePlanner` exchanges the ordinal positions of two saved non-recurring, nonfixed cards and reflows from the first affected clock slot. It refuses when a fixed or recurring plan would need shifting; executor applies only after freshness/ownership checks via the canonical bulk Brain path. A swap skips extra confirmation only when both full names are stated or exactly the same two cards were selected in Planning. YandexGPT/GigaChat receive only day-safe IDs and never execute app tools. See `docs/VIKTOR_RUSSIAN_AI_AND_SWAPS.md`.
