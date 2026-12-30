## [2026-12-30] — Durable category icon choices and favorites

- Web category icon and favorite saves no longer depend on localStorage capacity. Preserve legacy choices and device favorites through additive IndexedDB migration. Sync stable icon keys and fill across current Web and Android clients with owner-scoped durable replay, idempotent revisions and archived stale conflicts; keep the legacy codepoint. The picker opens on All with an everyday-first catalog and a Fluent Favorites star. Exactly eighteen approved supplementary concepts are optically harmonized: eight Material Rounded pairs from the pinned variable font, six Phosphor Light and three Health Icons genuine outline/fill variants, and the original outline-only Hugeicons sink. Stable IDs and the four Fluent supplement artworks remain unchanged.

## [2026-12-30] — Bilingual category icon chooser

- Show the chosen category glyph, saved fill and tint directly in the existing editor button. Search the entire icon catalog offline from both the icon chooser and My icons settings in Russian and English, including cases, whole-word aliases, ё/е and multiword concepts; exact everyday subjects take priority. Add 22 verified missing everyday SVG concepts (21 real outline/filled pairs and one honest outline-only sink), preserve all previous font artwork and stable keys, and remove technical counts/build text from the picker. No database or synchronization change.

## [2026-12-30] — One secondary page header

- Reuse the canonical glass Back arrow and single title across ordinary nested screens; preserve their original right-hand actions. Remove duplicate tag management and Notes settings titles. Categories and Paths retain their desktop root layouts; on phone, system Back returns to the Settings parent only while the corresponding destination is active. Search, date navigation, and explicit editor Close/Cancel behavior remain unchanged.

## [2026-12-27] — Single-layer category icon rendering

- Remove the synthetic stroked text overlay that caused double outlines. Render the original Fluent category glyph once in all screens; preserve selected icon keys, fill preferences, tint, sizes and layout.

## [2026-12-27] — Record title time, adaptive date/time pickers and record category rows

- New completed Record drafts recognize exact time phrases like Plans on the selected profile-wall day. Use one canonical adaptive date/time route with manual controls synchronized to the calendar and wheel, including date-only and time-only. Keep Record action buttons in a non-overlapping footer when the title keyboard is open. Show the saved category glyph and color beside a record breadcrumb with no pill. Preserve existing record timeline/overlap rules and Notes scroll ownership.

## [2026-12-25] — Canonical shared note editor and link preview

- Shared note links open the existing Flutter Notes editor in isolated guest mode instead of a parallel HTML editor. Preserve H1–H3, inline formatting and checklist interactions, distinguish view-only and edit capabilities, merge scoped document edits with the original note, and keep private category/tag/profile and pin state hidden. Improve crawler preview with structured headings, list summary, check progress and public LIFE OS icon. Private Notes layout unchanged; existing links remain valid.

## [2026-12-24] — Move both dates when rescheduling a plan

- Changing an existing plan endpoint’s calendar date moves its other endpoint by the same number of profile-wall calendar days. Clock values and overnight span are retained; the edited endpoint’s explicit clock change remains independent. Save the actual end date and invalidate stale UTC projections whenever the interval changes. No layout or record changes.

## [2026-12-24] — Recover sync after local restore and network route changes

- Count the native owner’s durable record, plan and category queues immediately after local restoration, before server auth/reads. An actual online route transition re-arms owner-scoped incoming catch-up even with no queued writes; suppress duplicated route events and stale initial connectivity samples. Retry an old route’s transport-only read failure without bypassing a confirmed HTTP throttle; late auth-refresh errors cannot act on a different session. No UI, admin access, overlap or schema changes.

## [2026-12-24] — Recover stale records and optional health checks

- An optional health timeout no longer gates authenticated reads or writes. Foreground auth verification has a bounded 12s deadline on both platforms. Failed bulk reads arm an owner-scoped retry after active work finishes; record expansion retries only explicit validation errors. Repair only missing realtime bridges so unrelated catalog reconnects do not tear down the records subscription or schedule duplicate full pulls. A later Web journal failure re-enters existing read-only recovery while preserving pending data. No-response outgoing retries cap at 15s, while confirmed semantic/auth failures retain their previous limits. Foreground resumes pending work without bypassing server throttles or authorization.

## [2026-12-24] — Restore Android admin diagnostics and build identity

- About reacts to the authenticated owner’s freshly verified admin role. A bounded profile retry is independent of bulk reads and optional health probes; late profile responses cannot cross account transitions. No new controls or layout changes. Android release APK embeds and verifies its actual source SHA, UTC build timestamp and versionCode.

## [2026-12-24] — Shared note structure operations

- Add atomic, capability-scoped insert/move/group operations for standard text blocks. Group checklist items under ordinary H2 headings without rewriting existing blocks. Compare exact ordered IDs; unchanged retries are no-ops, conflicts fail closed. No UI or access expansion.

## [2026-12-24] — Isolate Android outgoing sync from read-only cooldown

- Slow health or bulk catalog reads without HTTP responses no longer pause durable plan/list or category writes. Confirmed HTTP throttling and authorization guards remain. Foreground plan/category sends start independently without changing record handoff ordering; plan create acknowledgements do not wait for passive tag reads. Full-plan reads have a bounded timeout and avoid duplicate transport retries.

## [2026-12-24] — Centered desktop Notes canvas

- Center the embedded Notes paper in the available detail pane, capped at its canonical 960 logical px surface width; preserve the document rail, toolbar, scroll and mobile layout.

## [2026-12-24] — Shared text and checklist notes

- Share from the existing Notes more menu: separate view/edit links, reversible access, scoped browser editing and Telegram-readable preview. Guest item mutations preserve the original note; owner merges retain unrelated guest edits. No changes to private note layout.

## [2026-12-24] — Independent incoming Plans synchronization

- Android foreground reads Plans alongside Records, not after full history. A missed or late Plans realtime registration retries after HTTP cooldown and catches up independently with a verified server snapshot. Session guards prevent late work from crossing accounts; queued Web mutations are preserved. No visual or scheduling changes.

## [2026-12-24] — Today's automatic plan placement

- Untimed new plans for today start in the first eligible free slot at or after the current profile clock, rounded forward, never in an elapsed gap. Preserve placement preference, manual times, other days, existing plans and workday rollover.

## [2026-12-23] — Web capture journal and incoming record recovery [verification pending]

- Open the existing JDB v2 IndexedDB journal directly by indexed key, preserving old rows, metadata, optimistic queue CAS and old Sembast tab revision notifications; no journal reset or cross-account migration. The separate display DB also uses indexed reads.
- Authenticated read-only records subscribe while either original durable queue is recovering. Update warm displays from newer GET/SSE responses, retain known pending shadows and project adjacent running handoffs without server writes. Do not lose a late local snapshot to a first-paint deadline. Writes remain blocked until the original queue has been read and applied, never falsely acknowledged.
- Browser tests cover interoperability with the pinned Sembast implementation, large legacy rows, contention, rollback, warm reload and synthetic authenticated incoming records. No UI restyling; Android and Windows code unchanged.

## [2026-12-22] — Primary Timeline interval integrity [verification pending deployment]

- Enforce the half-open UTC interval invariant in PocketBase and SQLite, including completed offline captures, delayed stops, explicit time edits and provider revisions. Exact touching is valid. Prevent direct storage writes from introducing overlap; preserve valid gaps and unrelated history.
- Local pending start and stop projection uses the same chronological boundaries; global stops never extend older activities to one common end through a known successor. Existing corruption needs a separately reviewed repair, not a background archive rewrite.
- Real PocketBase regression suite covers both devices, legacy REST, direct SQLite writes, provider reconciliation, ownership, replay and the indexed long archive. No visual restyling.

## [2026-11-25] — Viktor forwarded appointment reliability [pending verification]

- Recognize standalone Russian appointment and booking messages with explicit dates and clocks before provider inference; preserve source details as plan notes and require a preview for the tentative 30-minute duration. Persist single-plan preparation notes as canonical NoteDocument blocks with heading, divider and interactive checklist mirrors. Normalize equivalent provider clock/duration representations before the strict action contract; retain existing Brain conflict, category, deduplication and write verification.

## [2026-12-03] - Tag catalog local-first reliability [pending verification]

* Restore account-scoped catalog snapshots, keep tags on failed or ambiguous reads, and show task editor tags immediately. Reuse catalog realtime, preserve both tag domains on reorder, and refuse partial relation writes. Verification pending.

## [2026-11-30] — Category-zone text plan input [proposed; verification pending]

- Apply inherited category source clock to explicit Planning quick-add and voice-plan times; project UTC into the profile, keep the same instant through optimistic and PocketBase create when collision-free, and separate timezone display-date changes from postponement. Category rules independently inherit fixed IANA zones or explicitly override with profile time; one-time legacy data backfill preserves the New York setting, without name-specific runtime logic. Settings support timezone-only rules and independent removal of the default hour. Exact text/voice times and an explicit zone override are strict, not collision-shifted. Viktor single/batch creation resolves the category clock when unspecified; batch checks the projected destination day and uses category default time for untimed placement. Single exact creation verifies the persisted interval. Remove recognized leading HH:mm/range from nonempty titles. Add targeted regression cases; no schema or existing-plan migration.

## [2026-11-27] - Reliability audit batch 1 (proposed)

* Browser companion 0.2.6 uses the canonical production PocketBase origin and matching host/CSP permissions.
* Preserve valid sessions on transient HTTP failures; route timeout and rate-limit failures through existing connectivity backoff.
* Align Viktor client wait with existing server authorization/generation budget; keep Wear active-record subscription stable across UI ticks.
* Android contacts read phone, email and birthday data in bulk on the existing worker thread; reject concurrent imports. Windows diagnostic file writes are ordered and asynchronous.
* Sleep foreground catch-up reads the cached snapshot and lightweight status first, with a five-minute fallback pull; canonical Xiaomi server import, manual sync, realtime and Timeline/editor data paths are unchanged.
* Add focused origin, auth classification and latency contracts. Critical release approval and native build verification required.

## [2026-11-25] - Xiaomi endpoint failover and verified-route memory (proposed)

* Add the live-verified Russian alternative to the built-in routing candidates; remember a verified route, temporarily defer unreachable routes, preserve historical gaps from queried regions, and distinguish transport/auth failures from empty sleep responses. Add isolated credential-free regression tests. Critical release approval and production verification required.

## [2026-11-25] - Owner-controlled critical release gate

* Lock critical runtime content by fingerprint; reject unapproved edits, additions and deletions in architecture and release workflows. Add CODEOWNERS and explicit owner-approval policy. Repository-level branch protection and independent identity enforcement require administrator configuration. No runtime functionality changed.

## [2026-11-25] - Preserve legacy Xiaomi requests and tolerate slow cloud responses

* Restore the pre-incident flat request format alongside newer envelopes, run independent requests concurrently within the existing process deadline, follow a bounded raw cursor, and diagnose DNS/TCP/TLS separately. Add regression cases for legacy and paged results. Real production recovery remains unverified.

## [2026-11-25] - Xiaomi international endpoint and GET alternative

* Add international regional host and alternate encrypted GET query when self-account POST does not yield fresh sleep; test GET recovery and diagnose both request methods. Production proof pending.

## [2026-11-25] - Device sleep recovery during Xiaomi cloud outage

* Restore an opt-in Health Connect / Apple Health recovery control; preserve existing sleep and completed activities, retry a 14-day window, and count only new locally accepted records. Server Xiaomi remains primary. Real-device validation pending.

## [2026-11-25] - Xiaomi cloud response normalization and source diagnostics

* Extend normalization to explicit completed sleep boundaries in nested and encoded responses; reject stage-only and non-sleep records. Add mocked regression cases and production schema/count diagnostics for successful unparsed responses. Live import remains to be verified.

## [2026-11-23] — Center Tags and Style settings and unify list actions [verification pending]
- Removed rectangular tab hover background and increased Style preview label/section typography for legibility.


- Repaired Tags settings body-width regression: Tags and Style now use a shared, testable readable-width tab frame aligned to header/tabs; Duration retains the canonical Settings page body.
- Tags CRUD now displays grouped white rows and dividers within the settings column, with neutral delete icons and the New Tag action next to the list, including when the catalog is empty. Preserved reorder, edit/delete, domains and PocketBase storage.
- Added UI and source regression coverage for desktop width, centered alignment, and persistence of Add/reorder controls. CI and publication pending.

## [2026-11-25] - Xiaomi sleep ingestion compatibility

* Correct self-account request envelope and timestamp units; normalize both raw whole-sleep intervals and daily-report segments without importing individual stages. Regional fallback uses profile-local midnight instead of a rolling 36-hour freshness window. Production import verification pending.

## [2026-11-24] - Settings organization and density

- Consolidate external integrations, remove empty intermediary tabs and duplicate headings, and align desktop settings content and controls without changing persisted preferences or the established palette.

## [2026-11-24] - Default plan times layout correction

- Remove duplicate nested titles and root navigation on the rule detail screen; use a compact, left-aligned list and a single add-rule action. Preserve canonical colors, typography, controls and persisted category schedules.

## [2026-11-24] - Settings organization and profile consistency

- Preserve desktop tabs and mobile styling; move About to its own section, remove ordinary sync diagnostics and duplicate integration links, and use the existing Glassy back/title component consistently in settings. Share the explicit-save display-name editor and roll back failed name updates. Sync queues and automatic replay remain unchanged.
- Add authenticated password change, separate recovery, generic password-reset responses and biometric preference persistence; prevent sign-out while unsent changes remain.

## [2026-11-23] — Align visible-day range and Schedule settings [verification pending]

- Renamed Schedule's “Duration of day” to “Visible day range” / «Отображаемый период дня» to clarify that it controls displayed timeline hours, not actual day length.
- Aligned the inline two-thumb slider with normal Settings text/icon columns using the canonical ListTile layout; matched grouped switch row padding and all Schedule dividers.
- Replaced oversized solid-gray Settings row hover with a subtle theme-derived neutral tint. Preserved all existing range values and persistence.
- Expanded the control regression test to assert title x-coordinate parity across range, navigation and switch rows. Architecture Guard and deployment pending.

## [2026-11-23] — Restore approved glass Settings back arrow [verification pending]

- Replaced the incorrectly introduced two-row text breadcrumb with the existing circular, translucent, 48 dp `AppIconButtonVariant.frosted` Back control next to the screen title.
- Kept the actual origin in the control's tooltip/accessibility label; Back still returns to the originating Plans or Settings route. Applied consistently to secondary Settings pages and tag tabs.
- Added UI regression assertions for the approved component, single-row geometry, and Back navigation. Web deployment pending.

## [2026-11-23] — Restore day-range handles and compact secondary settings [verification pending]

- Restored the original two-thumb Duration of Day RangeSlider directly in Schedule, with displayed hours and overnight labels; discarded recently introduced dropdown pickers. Existing normalized stored bounds remain unchanged.
- Desktop single-purpose Planning editors now open centered content-sized dialogs instead of oversized 82%-height bottom drawers; mobile keeps touch-friendly sheets.
- Tag default-duration rows now follow canonical Settings content width and grouped separators. The duration popup and Tags tabs are compact/aligned, with correct Planning-origin breadcrumb.
- Added a regression widget test protecting the original slider. Verification and web release pending.

## [2026-11-23] — Planning first-screen day controls and breadcrumb alignment [CI pending]

- Restored the Start and End dropdowns directly on the first Planning Settings screen; selecting an hour persists through the existing extended-day normalized range instead of requiring a separate slider modal.
- Kept Schedule controls together in one canonical grouped Settings card using a non-hover inline header slot; no duplicate isolated controls or mixed layouts.
- The gear-origin breadcrumb now reads Plan and goes back to Plans; the header is horizontally aligned with the Settings content, with a stronger back arrow and readable text. The default-times detail retains its proper parent.
- Added UI regression coverage for header/body alignment and localized back navigation. Verification and deployment pending.

## [2026-11-23] — Remove duplicate oversized Planning settings sheet [verification pending]

- The Plans toolbar gear now opens the existing canonical Planning Settings screen instead of a full-width, 84%-height miscellaneous modal.
- Reused the Settings layout and groups, removed the redundant large in-body heading, and dropped the separate 780 px wrapper so the shared Settings max-width rule is respected.
- Preserved the synthetic No Tags chip visibility/color controls in the canonical Additional group (same SharedPreferences keys); return to Planning refreshes visible timeline bounds, fixed-tag IDs and the tag strip.
- Added a widget test asserting the toolbar gear navigates to the Settings page, not a bottom sheet. Release checks and web deploy pending.

## [2026-11-23] — Planning unified alignment and text-only hover [CI pending]

- Removed the desktop toolbar's fixed width subtraction and replaced it with the same centered max-width + horizontal gutter as quick entry; the view tabs remain scrollable beside full-size settings and Viktor buttons, anchored to the right edge.
- Replaced rectangular InkWell tab hover with a local MouseRegion/GestureDetector: inactive tab text darkens on hover, with no fill or ripple and no full-day rebuild.
- Corrected Time View's nested desktop gutter so card right edges align with the quick entry. Added a widget regression test covering header/input alignment and text-only hover.
- Verification and web deployment pending.

## [2026-11-23] — Planning text tabs and consolidated view actions [verification pending]

- Replaced the four filled Planning view segments with a lightweight text selector: muted inactive labels and a bottom underline under the active view. Persisted view mapping (Category, Time, Tags, Custom) is unchanged.
- Moved Planning settings and Viktor actions from the quick-add/tag row into the view-switching toolbar on web and mobile. Quick-add and the tag strip remain in place, with no date-swipe, plan or PocketBase behavior changes.
- Flutter analysis, form-factor smoke tests and web deployment remain pending; do not treat the branch as live.

## [2026-11-20] — Browser timezone favorites, clean header picker, Language/Time grouping [CI pending]

- Web quick timezone favorites and automatic-mode choice now persist in IndexedDB, independent of quota-limited legacy SharedPreferences/localStorage; first read migrates existing profile-scoped favorites without overwriting a newer IndexedDB choice. Android/Windows keep their native SharedPreferences.
- Profile hydration is required before loading/changing favorites; a transient anonymous first frame cannot create an empty-profile write or misleading selected chip. Rapid user selections remain serialized.
- The header quick timezone picker shows *only chosen city/time zones* on desktop and mobile. Automatic detection is configured exclusively in Settings; selecting a city turns automatic mode off.
- Interface Settings now has separate **Language** and **Time** cards using the canonical static settings card; hovering a label or empty area cannot highlight the entire group. Quick switching remains under Time.
- Added widget and browser IndexedDB persistence regression tests, plus Chrome CI gates for web and Android release flows.

## [2026-11-19] — Price Reporter New York default scheduling and timezone favorites [verification pending]

- Interpret each category default plan time in its own configured IANA zone before free-slot/cascade comparisons. Price Reporter legacy 09:00 defaults without an explicit zone inherit America/New_York rather than the active profile zone. Project to profile wall time for display and persist UTC once; honor New York DST and workday rollover across profile midnight.
- Show the effective category timezone in the default-time editor; explicit configured category zones continue to take precedence.
- Canonicalize Moscow/New York favorite IDs, serialize rapid device-local multi-select writes, and use the same profile key in Settings and the header. Show specific save errors rather than silently dropping selections.
- Added regression cases for two simultaneous favorites, legacy IDs, and 09:00 New York → Moscow winter/summer projection. No PocketBase schema change; real web/Android build and live data checks remain required.

## [2026-11-19] — Notes local-first draft sessions [verification pending]

- Both Notes editors keep keystrokes entirely in memory: standalone Notes defer Brain/PocketBase sync until 15 seconds of inactivity; Record Notes hand off the latest document snapshot immediately to the host without serializing it or refreshing Timeline.
- Record Notes now defer full-record autosave to 15 seconds of inactivity, flush when leaving the Notes tab, and retain the existing explicit Save/close flush. Both editor hosts flush pending drafts on app background/hidden/detached to reduce unsaved-data exposure.
- Embedded Plan Notes also use a 15-second inactivity delay; the other Plan/Record fields retain their 1500 ms autosave. Plan lifecycle flush avoids Android IME's transient inactive state. No schema or navigation changes.
- Expanded Android regression coverage to check idle-delay coalescing, the immediate local Record handoff and exactly-once flush. Device frame-time profiling is still required to confirm the subjective stutter is eliminated.

## [2026-11-19] — Android month Calendar cell padding and right-edge cleanup

- Kept the month grid full width while giving each day cell responsive horizontal content padding (6–10 logical px, based on available column width), replacing the former fixed 5 px. Hours and date numbers no longer hug the separators.
- Hid only the outer right border on compact calendar Sundays; internal day dividers remain. Desktop retains its previous margins and border treatment.
- Added narrow-phone and standard-phone widget layout regression checks. No PocketBase, date semantics, navigation or data changes.

## [2026-11-19] — Notes typing hot-path optimization [CI verification pending]

- Cached visible Notes blocks and id-to-index lookups across text edits, invalidating both correctly after structural operations and Undo. Replaced repeated backward numbered-list scans with a single document-revision ordinal pass.
- Cached rich-text run concatenation in the editing controller; removed quadratic StringBuffer-to-String conversion during large Notes plain-text projection.
- Embedded Timeline Record autosave reuses one serialized Notes snapshot; the Record update path skips a second local optimistic Timeline notification when the sheet has already applied the identical draft (default record behavior unchanged). Keyboard composition and existing debounce/flush rules remain unchanged.
- Extended the existing Android Record Notes regression suite with 300-block projection invalidation, Undo and 400-line plain-text equivalence; Android CI runs it alongside Gboard/keyboard tests. No schema, auth, navigation or gesture changes.

## [2026-11-19] — Phone Calendar full-width layout

- Removed the extra 20 px horizontal gutters from Calendar year/month/week grids and the focused-week strip on compact phone layouts, allowing all seven weekday columns to fill the available Android screen width. Kept Events list readability gutters, desktop spacing, day cells, navigation and gesture behavior unchanged.
- No Brain, PocketBase, time projection or sync changes. Android release verification runs through the canonical signed APK workflow.

## [2026-11-18] — Android APK signing compatibility fix

- Confirmed the 2026-11-18 distributed APK was signed with a fresh per-run Android Debug certificate, so Android correctly rejected updating the installed `com.example.counter` application.
- Removed the incorrectly introduced public-release workflow; retired the alternative GitHub Pages publisher and its PR fallback. Use only `.github/workflows/android-apk-build.yml`, which restores permanent encrypted signing identity v2 from the private draft backup for `main` builds.
- Added a fail-closed Gradle release guard: debug-signed release compilation is allowed only for explicitly flagged, non-distributable PR CI, and never for production/public APKs. Verify package and certificate fingerprint against the permanent v2 keystore before upload. Preserve installed app and local data; APKs signed with a different historical key cannot update in place.

## [2026-11-18] — Inline language, opt-in device timezone, quick favorites [verification pending]

- Settings → Interface now contains a searchable list of every registered UI language, in-place (no language radio buttons and no navigation to a separate time/language page).
- Added auto/manual timezone settings with optional OS IANA detection via existing `flutter_timezone`; no VPN/IP inference. Valid non-preset IANA zones now use DST-aware wall-clock projection.
- Header quick timezone menu shows checked favorites and a separate Automatic option; preferences are device-local and keyed by profile. Auto reconciliation runs after first frame and on app resume, never in hot gesture/startup paths.
- Added preference isolation and non-preset IANA DST tests. No PocketBase schema migration. CI/web/Android verification outstanding.

## [2026-11-17] — Viktor abbreviated remaining-time scheduling and action repair

- Fixed the real 13:59 New York screenshot regression: the last chore "обустройство электрики в спальне оставшееся" must be recognized as a remaining-time Plan without requiring the extra word "время". The entire future chore list goes through one reviewed atomic batch, never a fifth independent `create_plan`.
- Supports "оставшееся", "оставшееся время", "на оставшееся время", "остаток дня" and related final-slot phrasing. Earlier completed Timeline activities are not silently re-created as future Plans; missing evidence for Timeline changes remains explicit.
- Model contract and one bounded schema-repair response now instruct all providers to use `create_plans_batch` for multiple duration-only tasks without inventing start times. Internal `Action N: Tool create_plan` schema failures no longer leak into the user-facing message.
- Regression tests cover the exact failed screenshot and representative remaining-time variants. No schema migrations.

## [2026-11-17] — Viktor direct commands, short responses, and auto-fit chores [release verification pending]

- Exact "yesterday unfinished plans → today" voice/text request bypasses model commentary, runs the real Brain preview and commits with approval. Explicitly selected source default-time plans can transfer without moving unrelated target commitments; recurring/unsynced rows remain protected.
- Provider output with only workaround suggestions no longer satisfies an actionable scheduling request. Run a bounded action repair and optional real read, then show a concise factual failure if no safe tool exists. No repetitive choice menus.
- Atomic grouped Plan creation now accepts unspecified clock times, places sequenced chores after the current local time in available slots, and permits only the final item to consume the remaining contiguous available interval. Concrete slots are revalidated before saving, including request-stable time anchors.
- Added regression tests for fresh chats, carry-forward intent routing, protected destination commitments and auto-placement contract. The mixed Timeline Record + Planning batch remains a separate non-atomic capability and is not represented as a successful combined save.

## [2026-11-17] — Viktor atomic multi-plan creation and unfinished-plan carry-forward [verification pending]

- **Viktor:** Added consent-gated `create_plans_batch` (2–12 timed plans), with real-day collision checks and an owner-scoped PocketBase transaction under `/api/viktor/schedule/create`. Retry-stable per-item business UUIDs, server-level rollback and authenticated post-commit verification avoid independent partial saves.
- **Viktor:** An unfinished-plan move with no specified clock now searches destination free intervals, beginning after the current profile-wall time for today, without moving existing commitments. Explicit clocks still fail on conflicts; fixed, recurring and invalid source rows remain protected.
- **Viktor:** Replaced repetitive speculative schedule-recovery questions with the actual rejection reason. Corrected model instruction distinguishing an explicitly requested saved multi-plan batch from a hypothetical draft; legacy multiple timed create proposals safely fold into one transaction.
- **Quality gate:** Added atomic-create, idempotency/ownership/rollback, missing-clock carry-forward and mixed-domain safety tests. Web/Android builds, production server deployment and real-account behavior require green CI and post-deployment verification. No PocketBase schema fields changed.

## [2026-11-17] — Mobile translucent navigation and Android Notes IME stabilization [verification pending]

- Shell now places one canonical noninteractive bottom fade behind the floating navigation on all compact destinations; no opaque full-width nav backplate.
- Mobile Notes search floats over the scrollable card pane rather than reserving an opaque footer; mobile grid/list scroll end clearance keeps the final note accessible.
- Android standalone and embedded Notes use direct editable text, native text selection and a lightweight scrolling list during editing. Avoid redundant caret/focus updates and rewriting active Gboard composition.
- Non-paragraph Android Enter block splitting is debounced until composition has committed; while composition is active, preserve the input text rather than detaching the focused field. Localize Russian block placeholders.
- No PocketBase schema changes. Static and Android IME/device tests remain required before claiming the regression is resolved.

## [2026-11-16] — Default plan-time rule navigation and rollover visibility [CI pending]

- Default plan-time rules now use one canonical Settings editor with search, category inheritance, time/timezone editing, and the same PocketBase category schedule API; remove the visible F2C legacy marker and duplicated editor UI.
- Keep the Planning Settings tab and its back navigation when opening the rule editor. Direct Menu entry no longer switches into the Planning timeline.
- For quick-add plans shifted to a future day by the bounded category work window, display the target date/time immediately and navigate to that scheduled day only after the create is accepted and no newer draft has taken over.
- No PocketBase schema or category field changes. CI Flutter analyze/build and live-account plan persistence still require verification.

## [2026-11-15] — Android Notes Enter semantics, first-tap focus, compact phone nav [verification pending]

- Android embedded Record Notes: pressing Enter in a heading creates an independent Body paragraph after the active IME frame. Editing the following paragraph's style no longer changes the previous H1. Lists and quotes also get separate structural blocks on Enter; plain paragraph multiline typing remains mounted for stable Gboard composition.
- Render embedded Android editable blocks as TextFields from the outset instead of replacing non-editing RichText after the first tap. Skip competing drag-recognizer attachment while typing; retain unchanged desktop and standalone selection/reordering behavior.
- Phone shell: remove the screen-wide blurred/gradient lower navigation backplate, shrink the 80dp row to 66dp, retain five working destination buttons and selected indicator; no additional full-width blur render pass.
- Regression tests check independent heading/body formatting, real embedded Android tap/Enter behavior, and unblurred phone navigation. Device touch/IME/frame-time verification remains necessary before claiming zero glitches.

## [2026-11-15] — Android Record Notes typing performance (device verification pending)

- Keep the existing Notes editor and its current mobile styling. Embedded Record Notes now batches 180 ms document notifications instead of synchronously forwarding the full document to the Record host for every Gboard keystroke; standalone Notes keep their existing 650 ms save gate.
- Preserve native Android caret/IME ownership, stable multiline editing, one scroll owner, and forced flush of pending draft on editor disposal. The Record host retains its existing 1500 ms optimistic/network save debounce; no schema or background polling changes.
- Add rapid-typing coalescing and last-edit-on-close regression coverage. Physical-device smoothness and frame times have not been measured; do not claim zero jank until device-tested.

## [2026-11-14] — Android Notes native reference layout (CI/device verification pending)

- Android handset Notes editor now follows the supplied reference screenshots: 26dp text inset, 28sp title, relaxed paragraph spacing, tighter list rows, and defined gaps between paragraph/list types. The same canonical blocks render in standalone Notes and embedded Record Notes.
- Native touch toolbar uses a 58dp rounded capsule, 48dp touch targets, 26dp icons, horizontal scrolling for additional tools, and an opaque surface instead of an expensive live blur. The keyboard and edit body still have one scroll owner; no extra focus/scroll animation was introduced.
- Standalone Android editor header now groups its functional Undo/More controls in a capsule, with separate rounded Back and Done actions. Existing actions remain wired; no decorative or non-working buttons.
- Added mobile widget coverage for reference geometry, tool sizing/scrolling, menu controls, and preserved dark/desktop styles. Physical Android device smoke required before claiming fully native smoothness.

## [2026-11-14] — Embedded Android Record Notes multiline input and marker [CI pending]

- Fix Android Gboard record-note typing jank: keep Enter/newline edits in the same mounted EditableText instead of splitting the document into new NoteBlocks in an active IME transaction; keep standalone editor block splitting unchanged.
- Prevent selection-only caret transitions from rebuilding the entire embedded Notes canvas during Gboard typing.
- Anchor the active block indicator to the first text line and clamp its height to the actual font size, including multi-line paragraphs, lists, and headings.
- Add regression tests for editing through lines 3 and 4 with stable block identity and no forced rebuild/focus handoff, plus a real widget check of indicator height. Device validation pending.

## [2026-11-14] — Android embedded Record Notes typing stability [PR verification pending]

- Preserve compact Record edit-sheet layout through transient Gboard IME/selection focus changes; restore metadata only when Notes focus and keyboard are both gone. Avoid keyboard-height/layout oscillation during typing.
- Let Android EditableText handle native caret visibility in embedded Notes: disable competing custom list-scroll animation. Skip full Notes canvas redraw for transient selection changes during IME composition.
- Added regression checks for keyboard session handoff, unrelated editor focus, and IME-specific scroll/render guard. This targets typing lag/jumping, not note persistence; Android device smoke remains required.

## [2026-11-14] — Durable embedded record notes autosave [verification pending]

- Record edit sheet now commits the latest structured Notes document, checklist, and plain text to the optimistic Timeline cache on its debounce and before close; the network writes continue in the background.
- Network PATCH updates for the same record are serialized to preserve successive note revisions instead of racing on PocketBase.
- Notes-only autosaves skip unchanged start/end times, preventing a metadata edit from reasserting `status=running` after a timer has stopped. Intentional stopped-interval edits still send both endpoints.
- Prevent stale checklist projections from duplicating the same structured Notes item after a checked-state change; legacy `isDone` is parsed correctly.
- Added targeted tests for unchanged running/stopped intervals, changed intervals, invalid draft times, and legacy checklist state. No schema or design-system changes; Android and web verification required before release.

## [2026-11-14] — Viktor adjacent Timeline record resizing [candidate; verification pending]

* Added model-approved `resize_adjacent_records` tool, exact server-owned Record IDs in `read_day_records`, strict typed proposal contract, preview/approval and two-boundary atomic PocketBase route `/api/viktor/records/resize-adjacent`. First record shortens, second starts at released time without changing its end; client verifies server results.
* Added unfinished-write-reply repair for commands such as "Сейчас проверю..." and a bounded same-turn read-to-write continuation.
* Added Node transaction tests (ownership, stale revisions, overlap, failed second save rollback and double replay), Dart contract tests, and PR-only Flutter web/Android verification. No changes to existing user records or PocketBase schema.

## 2026-11-11 — Timeline desktop workspace date arrows

- Add the same desktop left/right day arrows as Planning to the Timeline day body; the canonical APP_STRUCTURE_DETAILED has been regenerated for the two new tracked files. Each sits in its own spare workspace gutter outside record cards and outside the fixed left navigation.
- Arrows invoke the pre-existing Timeline PageView with a 200ms ease-out step. No extra date streams, new timeline pages, rerender loop or altered records, cards, scroll geometry, quick entry, header, mobile gestures or optimistic data.
- Add desktop sidebar, full record-frame width, day navigation and phone visibility regression tests.

## 2026-11-11 — Keep Planning arrows outside the permanent left navigation

- Fix desktop left day arrow placed in the sidebar: root-overlay placement now measures the usable gutter from the permanent navigation right edge (272 logical px) to the Planning canvas, not from browser x=0.
- Preserve right-side gutter positioning, existing arrow sizes, full card width/content, fast day paging, and optimistic live interaction. Add regression for a 1641px desktop screenshot-sized viewport with a 272px sidebar and 905px Planning canvas.

## 2026-11-10 — Planning swipe full-card rendering performance [CI pending]

- Use Flutter's native adjacent-page viewport cache to prepare the complete (not simplified) Time View pages before pointer movement. Preserve a single interactive Planning day, server stream, and vertical scroll controller; neighboring previews remain read-only and locally sourced.
- Memoize only adjacent-day immutable projection and duration geometry when task objects, extended visible hours and profile timezone revision are unchanged. Recompute instantly when an optimistic plan object changes, and always read fresh record progress during rendering.
- Regression verifies neighboring days exist before horizontal dragging and day activation still occurs at page midpoint. No card fields, height, width, tags, overlays or progress display have been removed.

## 2026-11-10 — Move Planning date arrows into the outer screen gutters [verification pending]

- Moved previous/next day arrows out of the constrained day canvas and into a linked root overlay. On wide desktop screens they sit in the empty left/right margins between the day canvas and viewport edges, as shown by the Nov 10 screenshot, without narrowing or covering plan cards.
- Retain the same native day pager, early optimistic activation, vertical scroll, and disabled state during date lock. Keep arrows at the pane edges only where no outer gutter exists.
- Added a 1536px viewport / 1140px canvas widget regression confirming outer-gutter placement, unchanged canvas width, and functional arrow taps.

## 2026-11-10 — Restore side date arrows and optimistic Planning pager

- Returned previous/next arrows to the **left/right edges of Planning's day body**, not the top selector; stationary overlay leaves day/card width intact. Buttons remain visible but disabled during date locks; mobile continues native horizontal swipe.
- Promote the next Planning day at the native PageView's page-center transition instead of waiting for ScrollEndNotification; the selected day is interactive from locally cached plans without waiting for PocketBase.
- Adjacent Time View renders the same production `PlanCard` content, labels, tags, metadata, and progress components as the live page.
- Added widget regressions for edge placement, arrows, full width, locked/mobile layout, early interactive promotion, and touch swipe.

## 2026-11-10 — Viktor investigates rejected actions and honours three-day durations [PR verification]

- Extended the duration-from-tag repair scope from only today/tomorrow to **yesterday/today/tomorrow** when explicitly requested; the original day scope is preserved through partial preview and fresh-state atomic commit. Completed, recurring and fixed-time plans remain protected.
- After a rejected AI action, Viktor can perform up to two read-only observations to gather real data, re-propose a different solution, and show a new consent-gated preview. A failed or unavailable provider yields plain-language next options instead of a technical exception wall.
- Added three-day and year-boundary regression tests, as well as read-only recovery contract assertions. PR checks and production deployment remain separate.

## 2026-11-10 — Viktor conversational recovery after failed plan changes [PR pending]

- After a pre-write scheduling rejection, Viktor asks the configured AI provider for one different proposal and runs the Brain preview again; recovered proposals always require confirmation.
- If no valid proposal fits, a strict read-only AI response explains the obstacle, proposes grounded alternatives, and asks what to try next. Server forcibly strips generated actions and tool continuations from recovery replies.
- A duration-overflow discussion now supports a subsequent explicit "покажи частичный вариант" follow-up, recomputing the verified subset before the normal approval dialog.
- No automatic replay after uncertain writes; fixed/recurring plans, permissions and PocketBase schema unchanged. Added server-hook and duration-follow-up regressions; production release not yet verified.

## 2026-11-10 — Prevent the first Time View hour marker from clipping after date swipe

- Correct the remaining visual clipping shown in the refreshed Nov 10 screenshot: the first `09:00` hour label and rail dot used to be drawn at negative Y inside a clipped `Stack`. Both live and cached date-swipe Time View canvases now clamp marker positions to the visible canvas top using one shared geometry function.
- Preserve canonical card geometry and native horizontal swipe unchanged. Add regression coverage for first and subsequent hour-marker positions in both rendering paths.

## 2026-11-10 — Fix top clipping after Planning Time View horizontal date swipe

- Correct the first-hour label/dot clipped by negative top placement: live and cached Time View canvases now share 12px safe top inset beyond 8px normal padding.
- Reset and disable restoration of a previous day's Time View vertical scroll offset whenever the selected date changes, keeping one live scroll controller and unchanged native horizontal swipe physics.
- Cancel delayed auto-scroll-to-now callbacks if the selected date has changed, preventing the outgoing day's scroll command from moving the incoming day.
- Add regression tests for changing dates after scrolling vertically, preserving the fixed tags, and matching live/preview first-hour inset.

## 2026-11-10 — Restore minimal calendar surface [verification pending]

- Removed unrequested gray backgrounds from weekend and neighboring-month day cells. Every cell now shares the calendar's original neutral canvas; date numerals still distinguish adjacent months.
- Kept thin, semantic day boundaries, correct DST-safe date positions, task previews, selected-date badge, and day-to-Plans navigation. Added a no-gray-fill regression assertion. No plan data or backend changes.

## 2026-11-09 — Calendar DST correction and day-to-Plans navigation [verification pending]

- Replaced 24-hour day offsets in month/week calendar grids, calendar range bounds, and date paging with civil-day calculations. November 2026 now places November 1 on Sunday once, November 2 on Monday, November 9 on Monday, and November 30 on Monday.
- Calendar day taps route to the selected date in the existing Plans tab; implicit new-plan editor was removed from day clicks. Explicit Add actions and existing task edit interactions remain available.
- Added visible month-cell borders/weekend tint, larger readable event pills with full-title tooltips, and overflow-aware task-count sizing. Added DST/date/navigation regression tests. No PocketBase or plan/record data changes. Flutter/CI and production screenshot verification pending.

## 2026-11-10 — Planning day visibility and canonical Time View swipe previews [CI pending]

- Fixed a potential data-visibility regression after the native pager redesign: while the complete PocketBase catalog is unverified or unavailable, the Planning stream preserves previously restored populated day snapshots instead of overwriting them with an unsuccessful empty refresh. A successfully fetched empty catalog remains authoritative.
- Removed the visually inconsistent 152px/hour grey placeholder Time View. Adjacent-day Time previews now render cached plans through the same timezone projections, piecewise hour scale, collision lanes and `PlanTimeTaskCard` components as the live Time View, without mounting an extra active plan stream or sharing its ScrollController.
- Added regression tests that traverse November 9, 10 and 11 while verifying that the newly selected day's live body replaces its inert preview, and enforce canonical Time View neighbor geometry.
- Live account-side PocketBase plan counts and browser frame-time measurements are not verified by these automated tests.

## 2026-11-10 — Planning real finger-following date pager [CI and browser profiling pending]

- Replaced the previous post-release fake day slide with a real `PageView.builder` using Timeline's `FeatherDateSwipePhysics`: the selected Planning day follows horizontal mouse/touch motion continuously, with native page spring/settle.
- Kept Planning sort selector, tags and quick-add **outside** the pager; the full-width body alone moves. Date selection commits only when the scroll settles. Stationary date arrows animate the same PageController.
- Pager neighbors use read-only local cache snapshots, without extra active Planning pages, Planning stream subscriptions or network requests; Time View neighbors show a lightweight static proportional rail rather than mounting multiple heavy interactive hour grids/ScrollControllers.
- Updated regression coverage for finger-position tracking, stable top controls and live canvas, vertical scrolling, page-settle callbacks, arrow motion and a single Time View scroll attachment. Real-browser frame-time verification is still required.

## 2026-11-10 — Fixed Timeline controls and full-width Planning swipe [CI and browser profiling pending]

- Timeline now retains its existing native horizontal `PageView.builder` and `FeatherDateSwipePhysics`, but mounts `TimelineHeaderControls` once above the pager. The list/stats switch and record quick-entry no longer slide with days.
- Planning replaces the virtually invisible 18px arrival with one 200ms, full-viewport two-surface directional slide of the expanded day body only; quick-entry, tags, sort controls and shell remain fixed. Existing 12px drag threshold, vertical scrolling and card edit locks are unchanged.
- To avoid a new Time View performance failure, Time mode does **not** mount an outgoing grid with the same shared ScrollController. List modes retain the previous view only during the 200ms settle. No additional Planning streams or adjacent network fetches are introduced.
- Added widget regression checks for full-width forward/backward motion, stationary chrome, no per-animation card rebuilds, single Time View scroll-controller attachment, and Timeline header ownership. Target-browser profiling and release verification are still required.

## 2026-11-10 — Planning single-pass directional arrival motion [PR verification]

- Reintroduced a 170ms directional arrival animation for the **day content only**, keyed on real date changes. Uses an 18px GPU-composited translation outside the day RepaintBoundary, rather than the original 60px drag-time rubber band or 150ms follow-up slide.
- Horizontal drags still update only a numeric accumulator and commit a single date; fixed tags, quick-entry and sort controls never move. Date pager gestures are disabled during deliberate Time View drag/resize.
- Added widget regression for forward/backward arrival, stationary fixed controls and no day-card rebuilds during the animation; corrected arrow breakpoints to use constrained panel width (including sidebar and narrow layouts) after CI caught a 32px overflow. The source guard allows only bounded post-commit motion.
- Removed redundant day-stream REST fetches and duplicate renders while a fully fetched plans catalog remains fresh for the same user (30s TTL). Coalesced concurrent stale-catalog GETs across rapid swipes; skipped unnecessary day-scoped fallback GETs during ordinary swipe streams while retaining them for explicit reads. Account changes and partial caches still force refresh, and explicit refresh/realtime remain intact. Added TTL, parallel-request and owner-isolation tests.
- No preloaded adjacent day pages, animations during drag, opacity saveLayers, backend schema or optimistic/offline mutation changes. Actual browser/device smoothness remains subject to profile validation.

## 2026-11-09 — Planning full-width date controls [CI and device performance unverified]

- Removed 96px date-navigation side rails on both sides of the persistent Planning page, restoring the full day viewport.
- Matched desktop Planning list-card max width to the responsive Timeline record-card width, and mobile Planning list/card gutters to Timeline's 12px gutters across Custom, Category and Tags modes.
- Moved previous/next day actions into the stationary Planning sort/control row (40px away from the segmented selector); compact phones keep content-only date swipe. Date buttons remain mounted but disabled during Time View drag/resize.
- Avoided synchronous per-day record-duration aggregation when navigating into an empty Planning day.
- Extended the existing Planning content-only swipe regression suite with fixed-navigation, lock-state, breakpoint and card-width checks; retained the current PR CI step. No new full-page animation or per-pointer day repaint was introduced: smoothness and CPU usage still require Chrome/Android profiling before introducing real two-day sliding.


## 2026-11-09 — Viktor explains schedule overflow and offers feasible alternatives [verification pending]

- Replaced blind failure when the two-day tag-duration repair exceeds available space with a user choice dialog identifying the conflicting plan/date/duration and explaining possible resolutions.
- Implemented one fully actionable alternative: compute a fresh, safe subset that skips only selected expansions required to fit; user reviews omitted duration changes and all resulting moves before the existing atomic save. No protected event is patched.
- Alternatives requiring separate decisions (another date, revised task duration or an earlier start) are offered as discussion options, not silently executed. Added calculation and mobile dialog regressions.

## 2026-11-09 — Planning swipe paint reduction and arrow spacing [verification pending]

- Removed the fake 60px drag translation and 150ms incoming-day slide that made the timeline snap and caused expensive whole-canvas repaints during horizontal pointer motion.
- Date swipe now accumulates direction without rebuilding or repainting day content during the drag and commits exactly one day change on release. Vertical scrolling and card drag/resize gesture handling remain unchanged.
- Expanded independent side arrow rails from 64px to 96px: each large 48px arrow is separated by 40px of empty space from the Planning content.
- Added a widget regression asserting stable day position/build count through 20 pointer updates. No backend or data-model changes; profile-mode performance measurement still pending.

## 2026-11-09 — Viktor preserves fixed meetings and recurring events during tag duration repair [verification pending]

- Protected-tag detection also uses existing Time View fixed-tag preferences on the current device; preview signatures include those selections.
- When restoring today's and tomorrow's plan durations, fixed-time meetings and recurring occurrences remain immovable anchors, along with completed and virtual plans.
- Flexible tasks are reflowed around these intervals, rather than aborting the entire request on the first protected event. Existing preview, fresh data verification and atomic write safeguards are preserved.
- Added anchored-reflow tests (fixed meeting, recurring and completed barriers, independent before/after changes, insufficient free time), wired into Android and Windows CI.

## 2026-11-09 — Planning day-content-only swipe and reduced transition work [verification pending]

- Replaced the full-page Planning `PageView` (which translated quick-add, tags, and sort controls, and mounted multiple heavy day pages) with one persistent `PlanningPage`.
- Horizontal swipes are now owned only by the expanded day content; drag visual feedback is capped at 60px without rebuilding the tag chrome. Vertical scrolling and deliberate card move/resize retain their own gesture ownership.
- Date transitions use a short paint-only slide of the day canvas, keep the selected sort mode, and ignore retained waiting snapshots from the previous day without remounting the quick-entry controls.
- Added dedicated widget regression tests for fixed controls, horizontal date navigation, vertical scroll, and jitter; added them to Windows CI. No PocketBase schema changes. Final web verification pending.

## 2026-11-09 — Correct live Onest placeholder AND typed optical center [CI and visual QA pending]

- User's published screenshot proves the native hint from PR #448 is shifted about 4 physical pixels below the center of the 44px capsule at browser DPR 1.5. Chrome widget-test fallback fonts masked the real Onest ink bias.
- Adjusted the **entire** canonical single-line native editor by −8/3 logical px on Web, so the placeholder, typed text, caret and selection remain exactly together. Kept one native text renderer, 44px pill, full hitbox and tab focus continuity; no native offset.
- Updated Chrome geometry/pixel-parity expectations to distinguish fallback-font measurements from production Onest. Deployment and real screenshot visual acceptance remain separate gates.

## 2026-11-09 — Planning dense-card day swipes, hour-range stability and day arrows [verification pending]

- Fixed a Planning Time View gesture conflict: pointer-down no longer locks the date pager; deliberate vertical drag or resize owns the gesture only after directional intent is established. Horizontal drags across cards and resize edges remain available for day paging.
- Loads the saved timeline hour range before the first page is mounted and shares it across adjacent days, preventing the interim default 06:00 range.
- Added large, accessible previous/next-day buttons in independent side rails on Planning layouts at least 800 logical pixels wide, with 190 ms animated navigation. Narrow layouts retain swipe.
- Touch/stylus gestures on wide screens now preserve vertical scrolling and require a hold to edit a card; immediate mouse edits remain available. Added CI regression coverage. No PocketBase or data-schema changes. Flutter analyze, dense-day web/Android interaction checks, and real-device performance verification are pending; do not claim this is deployed.

## 2026-11-09 — Canonical input baseline parity correction [CI pending]

- Removed the independent visible placeholder `Text` overlay and web-only typed-text translation in the canonical single-line `AppTextField`. Placeholder and typed text now use Flutter's same native TextField paint path, style line height and 21px centered editor within the 44px capsule.
- Added screenshot pixel comparison of identical Latin and Cyrillic placeholder/typed text, with sub-pixel baseline parity tolerance at browser DPR 1.5. Preserved prior Timeline focus hitbox/tab reactivation regressions. Build and production Onest visual acceptance still require confirmation.


## 2026-11-09 — Viktor 30-plan duration save and review UI [CI / production verification pending]

- Fixed PocketBase plan projection dropping top-level row `updated` (and `created`) metadata; the missing revision caused every two-day tag-duration commit to fail after preview with "Не получена полная версия исходного плана". Preserves recurrence instance metadata as well.
- Atomic Viktor commit can rehydrate a missing cached row revision from authenticated server data only after comparing original title, completion, exact timestamps, and tag IDs; changed rows abort safely. Existing transaction, collision, ownership and post-commit readback checks remain.
- Replaced the long unstructured confirmation with a height-constrained, day-grouped, scrollable list showing each affected plan, previous/new clock ranges, and actual duration changes versus timing-only shifts. Header and buttons stay fixed, including on mobile.
- Added regression tests for plan revision mapping and the 30-plan mobile review dialog. No schema changes; no schedule writes during deployment.


## 2026-11-09 — Correct the visible quick-entry glyph baseline [pixel verification pending]

- Customer screenshot of the published 44 logical px Timeline capsule shows Latin typed glyph ink about four **screen** pixels below its vertical center at 1.5 device pixel ratio. Existing geometry-only tests did not reject that offset.
- In Flutter Web only, move the editable glyphs and caret up by 1.5 logical pixels within the existing 21 px one-line editor. The already-centered controller-reactive hint and native renderers retain their prior typographic geometry; the 44 px capsule, full-surface hit target and focus logic remain unchanged.
- Preserve native Onest raster tests and Chrome fallback-font raster checks at DPR 1.5 (<=1.5 logical px). Chrome widget-test FontLoader hangs, so actual production Onest alignment must additionally be checked in a live screenshot. Added repeated-tab-return focus regression.
- Do not claim the live product fixed until Chrome CI, deployed SHA, and visible screenshot acceptance pass.

## 2026-11-09 — Viktor tag-duration repair and malformed read handling [verification pending]

- Added an explicitly scoped two-day command path for restoring existing plan durations from the owner's saved plan-tag defaults, without depending on an LLM proposal. Ambiguous defaults, completed/recurring/fixed-time plans, and unsafe cascades are not changed.
- Approval preview is mandatory; subsequent fresh-day/tag revalidation and existing atomic PocketBase transaction enforce all-or-nothing writes, owner checks, collision rejection and post-commit verification.
- Repeated AI continuations with no read tool now stop cleanly instead of looping through an internal StateError. Genuine provider content-filter refusals remain blocked.
- Scope: Viktor only; no startup data scan, profile/timezone contract changes, or PocketBase schema updates.

## 2026-11-09 — Timeline quick entry focus, hit target and 44 px canonical controls [CI / live verification pending]

- Corrected Timeline's shared quick-entry focus ownership: neighboring day pages no longer attach the same FocusNode, and inactive Timeline tabs cannot capture keyboard focus. Return to Timeline restores focus only when the draft had focus before leaving.
- Made the entire quick-entry capsule a tap target (not just its narrow editor line), while keeping the existing controller, draft persistence, start/plan behavior, and zero-await record creation unchanged.
- Increased canonical single-line field and adjacent medium button height from 40 to 44 logical pixels while retaining the existing proven centered text/hint line box and full pill radius.
- Extended canonical control widget tests for full-height tapping and active-only FocusNode ownership. Web/Chrome widget execution and deployed-screen acceptance remain pending.

## 2026-11-07 — Use Xiaomi Cloud sleep sync on Android and Web [verification pending]

- Replaced the Android Health Connect-first settings toggle with the same server-owned Xiaomi Cloud/Mi Fitness connection used by Web; no local Health Connect permission required to enable cloud sync.
- Settings now show connection/authentication progress, automatic sync toggle, manual sync, last server check, discovered/imported session counts, actionable missing-sleep and error messages, and safe disconnect.
- Cloud connector now calls the canonical Xiaomi endpoint and accepts a server status response for a previously authorized account (instead of requiring a new OAuth URL). It continues to refresh PocketBase Timeline after explicit import.
- Added sleep settings regression coverage to the Android CI checks. Do not claim production sleep delivery until the real Xiaomi account and signed Android APK are verified.

## 2026-11-06 — Timeline scrollbar at screen edge and shared 40 px pill geometry

- Timeline no longer constrains its whole scrolling page to the Settings readable-column width. Its ListView fills the available viewport; cards and header are independently centered in the shared readable frame.
- Timeline divider is horizontally inset to match the exact edges of its entry row and record cards; alternate continuous-history cards use the same framing.
- The canonical AppTextField and neighboring AppButton.m are now globally 40 logical px high with matching 20 px pill radius, retaining centered 16 px text and an 8 px adjacent gap.
- Added widget and source contract regressions to verify full scroll viewport width, aligned divider, centered header and shared sizing. Does not modify timer, records or synchronization.

## 2026-11-06 — Enforce canonical input contract in deployed GitHub Pages workflow

- Synchronized the default branch `gh-pages/.github/workflows/deploy.yml` with `main`: web publishing now includes both Flutter widget rendering checks and Chrome renderer checks for compact pill geometry, actual typed text and hint alignment in Timeline and Settings.
- Strict architecture guard bans independently painted ordinary `TextField` / `TextFormField` across all application layers. Only audited specialized editors retain native internal text-editing widgets. Ordinary inputs use `AppTextField` and global `AppControlTokens`.
- The deployed web build must be verified by exact `lifeos-build.txt` SHA; build success alone does not guarantee user-visible acceptance.

## 2026-11-06 — Center rendered hints in every canonical single-line field

- Fixed the remaining inconsistency visible between Timeline and Settings: InputDecorator had different hint glyph placement even with shared outer dimensions. A single controller-reactive hint overlay inside `AppTextField` now owns the visible text baseline, independently of the surrounding screen/theme.
- Added pixel-level regression coverage mounting Timeline quick entry alongside Settings search through `AppSettingsPageBody` and `settingsNeutralTheme`; both hint glyph bounding boxes must be centered within three logical pixels. No record, planning, persistence or backend logic modified.

## 2026-11-06 — Restore compact pill geometry for all canonical inputs

- Corrected a design regression: previously an oversized Start button drove the input to an equally large, nearly square 48 px / 14 px radius shape. The desired design is the opposite: one compact 36 px-tall pill, 18 px fully rounded ends, centered 16 px text, optional leading search icon, and a matching adjacent action. No separate Timeline form widget.
- A single `AppControlTokens` change drives `AppTextField`, `AppButton.m`, `AppQuickEntryRow`, settings search and other canonical field users. Medium action horizontal padding is 14 px.
- Added visual geometry regression assertions for capsule radius, editor alignment, and search icon centering in addition to the existing pixel-bound tests. Web build and visual acceptance are still necessary before claiming release completion.

## 2026-11-06 — Quick-entry visual geometry regression correction

- Screenshot evidence showed the Timeline field at ~46 physical px while its neighboring Start action painted ~72 px; prior unit tests measured widget rectangles instead of actual pixels. This was not an acceptable verified result.
- The canonical `AppQuickEntryRow` now imposes one tight 48 logical px line, stretches both standard components to it and clips the painted edges to the identical 14 px radius. Planning and Timeline both consume the fix.
- Added raster-bound tests at DPR 1.0, 1.5 and 2.0 that compare field and button *painted pixels* rather than only widget sizes. No record/plan action logic, sync, database, timer or startup path modified.

## 2026-11-06 — Shared input variants and form migration [CI and visual verification pending]

- Extended `AppTextField` for search, email, number, password, multiline and validation; standard one-line input and adjacent `AppButton.m` geometry is owned by `AppControlTokens` (48 px height, 14 px radius).
- Replaced raw simple inputs in authentication, profile display name, category creation, People editor and shared form dialogs; Settings search uses the search variant.
- Added a regression assertion on the painted Timeline/Planning field and button geometry. Data, PocketBase, timers, optimistic UI and synchronization logic remain unchanged. Web and Android release verification is pending.

## 2026-11-06 — Shared canvas, stable Menu hover and desktop work width [pending verification]

- Reuse one global light-theme canvas `AppColors.appBackground` (#F7F7F7) across screens; Menu settings theme inherits the existing shared semantic palette. Removed the Plans Time View secondary gray overlay.
- Move Menu scrolling outside the centered content column so native scrollbar is at the far-right page edge. Replace layered animated hover/dividers with one static row hover using the existing neutral token; the divider blends without flicker.
- Align **only desktop Timeline and Plans** to Menu's centered maximum content width. Other section widths, all navigation, date swipes, scheduling, PocketBase and bundled Onest remain unchanged.
- Added tests for viewport scroll width, row hover paint, shared palette and scoped width. CI and rendered verification remain required.

## 2026-11-05 — Menu card rhythm and neutral contrast [pending CI and visual acceptance]

- Fixed the cramped grouped Menu layout with 74 px minimum row height, 24 px icon-to-card edge spacing and reduced unused intergroup whitespace; each row remains one full-width hit/hover target.
- Restored a lighter pure-gray canvas (#F7F7F7), sidebar (#F4F4F4), crisp Onest text, subtle 1 px dividers (#F0F0F0) and darker row-only hover (#E8E8E8) that dissolves adjacent dividers. Borderless white cards and single LIFE OS header brand are unchanged.
- Updated canonical Menu UX/design contracts and widget regression assertions. No routes, PocketBase, local queues, plan/timeline behavior or font families changed. Release remains blocked pending checks and rendered-screen review.

## 2026-11-05 — Fluent UI / Heroicons category icons

- Added a complete icon picker for both independent families: 2,244 Fluent UI 24-pixel Regular/Filled pairs and all 324 Heroicons Outline/Solid pairs.
- Switch icon family under Profile → Appearance; select icons from the searchable picker in category editing. Both the Categories manager and Notes categories use the shared glyph renderer.
- Retained the old Material codepoint and the original 14-key fallback for backward compatibility. New per-category icon choices are currently local to the device; PocketBase cross-device sync is a separate migration.

## 2026-11-05 — Unify Menu, Profile and Settings navigation [pending verification]

- Removed the parallel desktop settings tab hub from Profile: Profile now renders an account/details destination through the same canonical settings surface used by Menu.
- Menu categories now consistently open their own detail lists. Removed duplicated desktop quick shortcuts and workspace launch rows; mobile retains necessary Paths, People and Viktor links.
- Added Categories to the desktop sidebar. Profile stays in the shell instead of opening a second settings route, and Menu actions route notification, morning, appearance, and language preferences to their specific existing owners.
- Standardized Menu/settings content width via `AppSettingsPageBody`; removed redundant desktop brand text and ambiguous “Profile & settings” heading. No PocketBase schema or setting persistence changes.
- Added source-contract and layout regression tests. Flutter analyze/build and live visual acceptance remain required before release.

## 2026-10-29 — P0: date-scoped recovery for plans missing from Planner [CI pending]

- Selected-day reads now independently query authenticated PocketBase by `initial_date_key` if the cached all-plan projection is empty. This also protects Viktor from re-creating an existing day-only plan because a global list query failed.
- Full plan list retries without tags expansion if the relation expansion fails; tag catalog failure no longer prevents fetching plan rows. All-list failures now log an explicit diagnostic instead of being silently swallowed.
- Server-confirmed new plans remain visible across later stale/empty full-list responses until the authoritative list includes their business ID; the owner guard prevents cross-account cache retention.
- Added functional stale-snapshot test and source contract coverage. Does not modify existing user plans or fabricate scheduling times.

## 2026-10-29 — Viktor: verify server day visibility, survive late REST snapshots [awaiting CI]

- A PocketBase create response alone is no longer a sufficient Viktor success receipt: verify the owned plan by plan_id and requested day, then project it into Planning before replying.
- Recover missing `initial_date_key` for a newly created date-only row by patching the owned PocketBase row, without inventing a time.
- Retain locally confirmed creations if a previously started full-list GET returns a stale snapshot; preserve existing newer server/realtime rows.
- Add date-only stale-snapshot regression coverage. Pending/uncertain readback is reported as unconfirmed, never as a successful save.

## 2026-10-29 — Viktor: prevent duplicate POST/replay and remove AI settings gate [verification pending]

- Guard direct plan POSTs against simultaneous automatic outbox replay by business plan id; release the guard after every success or failure so retries still run.
- Standalone explicit day-only plan commands no longer wait for AI settings hydration; date-only duplicate detection now excludes appointments with a start clock but no end time.
- Added functional idempotency coverage and source-level persistence-race regression checks. No PocketBase schema or live account data changed.

## [2026-10-28] — Global header opens inline calendar immediately

## 2026-10-29 — Mobile Notes edge-to-edge and shared sleep refresh [pending verification]

- Android Notes: the category-tinted folder paper fills the available screen width; note cards have one 12px gutter instead of stacked outer/inner card margins. Search/new-note controls now sit in a separate neutral bottom footer, not over folder paper.
- Notes folder tabs: compact text-only 68px “All / Все” tab; removed the detached white top-edge glint and strengthened selected-tab separation. Existing category colors, stable tab order, selection, scroll and add actions remain unchanged.
- Sleep: on every authenticated app start/resume, refresh canonical PocketBase records before optional Health Connect reads; local device failures no longer prevent the server-side read. Xiaomi Cloud remains the server-owned primary source. Pending CI and physical Android verification; no production claim until the APK is tested.

## 2026-10-28 — Viktor one-plan fast execution after failing 16:26 screenshot

- Single explicit day-only plan commands use one direct authenticated Brain operation rather than `describe` + `apply` + repeated schedule reads. Exactly one duplicate lookup is kept to avoid duplicate creates.
- Stop rejecting the user's locally loaded category just because its PocketBase record id has not yet been loaded. The existing async relation repair resolves the ID as part of the write.
- Preserve write-ahead durability and honest pending-vs-saved response. Add regression coverage for the 2026-11-02 LS Screening scenario and redundant round trips.
- Live authenticated account creation/readback remains a separate acceptance requirement.

## 2026-10-28 — Date-only plans visible on their assigned day

- Show date-only plans (no start clock) in their requested Planning day using the stored date key, without inventing a start time.
- Persist new date-only plans without a fabricated midnight start; restore their day from the original date anchor when the server has no start clock.
- Keep timezone-projected timed plans unchanged and add a regression for Viktor's November 2 LS Screening request.


## 2026-10-28 — Viktor cannot create one November 2 plan: category relation and durable error handling

- Use the validated PocketBase relation ID for creating a plan; never fall back to obsolete Noco numeric IDs or category business slugs.
- Viktor chooses only categories that can be saved, and automatically refreshes stale category rules once if no valid candidate is available.
- Server-rejected create attempts retain their durable local operation instead of acknowledging and deleting it; status remains pending, not falsely completed.
- Explicitly fail if saving the local outbox returns false. Tests protect the category fallback, retained queued write, and truthful pending receipt.
- Release acceptance still requires a real-account creation-and-readback check. Do not assume the earlier November 2 request succeeded.


- Ported the October 16 header date-picker fix into current `main` through a scoped merge. Global date navigation opens a single calendar plus DD.MM.YYYY field on all platforms; clicking a day applies immediately without OK or entry-mode switching.
- Added localized invalid-date feedback and regression widget tests for calendar selection and manual entry. No PocketBase, plan, record, or timezone mutation logic changed.

## [2026-10-28] — Reliable automatic delivery and honest Viktor responses

- Start the shared offline mutation drain whenever the authenticated LIFE OS shell starts. Pending plans are replayed automatically without asking the user to manage storage.
- A Plan create is aborted if the write-ahead outbox could not be durably saved; a failed remote write can no longer be mistaken for safely queued work.
- Rejected create replays remain in the durable outbox (including validation errors), instead of being silently acknowledged and lost. Stalled attempts use bounded retry backoff.
- Viktor confirms the requested date only after an acknowledged create. If delivery has not yet been verified, it reports a short automatic-in-progress status without exposing the database or a manual sync workflow.
- Updated onboarding: straightforward commands execute immediately; complex changes ask for approval. Added durable plan regression assertions.
- A queued plan from a prior app version can only be recovered if its local outbox still exists; successful CI is not proof of a specific user's saved plan.
- The separate header/calendar locale guard fix (`9211f0c`) is already on `main`; its translations are retained. This release does not require changing or suppressing the structure guard.

## [2026-10-28] — Stop independent November 2 plan from reviving older itineraries

- A standalone explicit dated plan (EN/RU, e.g. "November 2 - new plan ...") is now parsed as **one** untimed Plan with the correct profile-calendar date, without passing the previous conversation's itinerary through AI.
- Fresh single-plan requests open their own Viktor thread even if an old conversation's history is still syncing. Records and unrelated future plans are not mixed into this action.
- Added regressions for the screenshot command, date year rollover, invalid dates, clock-bearing and compound requests. This is a focused fix; real-account verification and general language understanding remain separate acceptance gates.

## [2026-10-28] — Viktor relative day and dated follow-up regression fix

- Resolved explicit "сегодня", "вчера", "завтра" and nearby relative days against current **profile day**, never a stale open calendar tab.
- Referential follow-ups such as "Добавь эти записи тоже" inherit the original user message's dated request, even after midnight; explicit new dates always win. Legacy messages with no date are not assigned a fabricated date.
- Added focused Flutter regression tests for the reported 28 October six-record scenario, date overrides and missing legacy timestamps. Acceptance still requires live authenticated multi-turn verification.
- Improved conservative auto-thread routing: a declarative morning activity can start a separate topic from an old itinerary, while a cross-domain request referring to **these** existing items stays in the source conversation.

## [2026-10-28] — Viktor dated conversations and isolated task context

- Added owner-scoped multiple Viktor conversations, with a shared legacy **Общий чат** and new auto/manual topic threads. Existing messages remain untouched and stay in their original conversation.
- Persist exact per-turn UTC submission time, profile-calendar day and timezone. The model receives historical message timestamps and must anchor quoted "today" to the original message, not the current date.
- Added responsive conversation navigation (desktop sidebar, mobile drawer), date separators and visible message times.
- Preserved the encrypted per-owner offline outbox, now with a stable conversation ID per pending turn, and server owner rules for thread metadata.
- Added migration and regression tests for date anchoring, automatic conservative topic separation, and legacy outbox compatibility. Live data and AI comprehension acceptance remain separate gates.

## [2026-10-28] — Viktor composable record tools, architecture foundation

- Added owner-scoped `read_day_records` and `create_completed_records` primitives. AI can inspect actual Timeline entries and propose 1–12 explicit UTC completed-record intervals, without a hardcoded "between X and Y" command.
- Multi-read observations combine owned Records with other read tools before a separate confirmed write. Brain checks profile day, interval validity, collisions and duplicates, and preserves the existing durable Record outbox.
- Added strict contract/provider/regression tests and the Android release gate. The older specialized backfill remains as compatibility until real-account testing proves generic coverage. Other LIFE OS domains have not yet been generalized.

## [2026-10-28] — Viktor past Records vs Plans refusal fix

- Fixed date-only `create_plan` rejecting an irrelevant timezone field; the authenticated action validator now safely discards timezone when no clock is supplied.
- Added `create_completed_records_between`: Timeline record backfill between actual existing record anchors, safe chronological draft, overlap check, explicit confirmation, and durable Brain writes.
- Added deterministic follow-up routing for the reported 'Между просыпанием и Atozed Clients ... Добавь эти записи тоже' case, avoiding model's previous mistaken Plan creation. YandexGPT also receives the scoped completed-record tool and instruction to distinguish past Records from future Plans.
- Added action-contract, intent, interval, and regression tests; physical account acceptance still requires authenticated user data and confirmation.

## [2026-10-26] — PocketBase instant cross-device reconciliation hardening

- Preserved realtime plan/record create, update and delete events that arrive during an older full-list REST refresh. The full snapshot replays those newer deltas, so a late HTTP response cannot visibly revert a newer SSE change.
- Serialized PocketBase reconnect catch-up; if reconnect happens while the foreground refresh is running, a second authoritative pull now follows the in-flight refresh, and new gaps during reconciliation get another bounded retry.
- Retained push-first SSE and existing optimistic local writes. No periodic polling, schema changes or new manual sync button.
- Added regression contract tests; real-device latency still depends on connectivity and is not guaranteed to be zero.

## [2026-10-26] — Viktor bounded voice recognition

- Changed Yandex SpeechKit operation polling from 40 requests with individual 20-second timeouts to an elapsed-time budget of 45 seconds including upload, server processing and retries. Fast initial polling now checks every 600 ms and backs off to 1100 ms.
- The chat composer shows upload and elapsed recognition progress; a slow SpeechKit operation now ends with a bounded error instead of an indefinite spinner.
- Added deterministic polling-budget regressions. Live SpeechKit latency and physical-device voice quality still require an authenticated production check.

## [2026-10-24] — Viktor independent date-only creation

- Fixed a standalone 'add plan' request after an old itinerary being misrouted into draft revision and repeated time-zone checks.
- Relative days are resolved from profile today, never the selected tab or a previous draft. October 24 plus two weeks means November 7.
- Date-only plan actions omit start and duration; a simple independent request bypasses YandexGPT and uses typed Brain-backed validation, duplicate checks and receipts.
- Provider context now includes a live clock and actual user/assistant dialogue roles, retaining separate app state.
- Added regression tests for these cases. Flutter and Android CI are required before production acceptance.

## [2026-10-24] — Viktor user-context timezone rules

- Replaced city-specific conversational matching with explicit IANA timezone handling and contextual Russian phrases, including Perm `Asia/Yekaterinburg`. No universal Moscow override.
- Kept profile timezone as daily default and passed OS timezone as a separate, non-geolocating hint rather than substituting it for the user's home location. Named event location and explicit dialogue zone are distinct from account defaults.
- Updated server prompt to forbid IP-derived residence and invented geographic timezones; validated server responses for user profile Perm despite device Moscow.
- Added Flutter and PocketBase regression tests for explicit Perm/Moscow, non-timezone mentions of cities, and non-persistence of dialogue zone changes.

## [2026-10-23] — Viktor saved-plan clocks in requested timezone

- Projected saved UTC plan instants into the dialogue's explicitly chosen IANA timezone, collecting neighboring profile days to avoid losing events near midnight. Model context distinguishes the projected plan clock from the persistent profile clock; unknown-source instants are flagged as uncertain.
- Verified 13:00 New York = 20:00 Moscow on October 24, 2026, and overnight day rollover without changing saved plans.

## [2026-10-23] — Viktor complete itinerary, sticky timezone and read loop

- Raised provider reply limit from 1000 to 8000 characters and preserved up to 6000 characters of detailed previous assistant drafts and up to 3000 of substantive user briefs; pinned the original weekend request, latest timed draft and explicit timezone selection through repeated failed turns.
- Carried forward the last explicitly chosen user timezone (e.g. Moscow) even when the profile is New York. Rejected responses that attach a conflicting timezone label to timed rows.
- Resolved the explicit itinerary date independent of the open calendar tab so the correct saved-day plans are fetched; follow-up draft edits inherit the original day, not the next-day sleep date.
- Draft critiques and edits skip unnecessary read-tool loops and require a full read-only revised timetable, with one bounded model correction and no unintended writes.
- Added regression tests for Moscow versus New York, long plans, original errands, follow-up critique, date scopes and server reply lengths.

## [2026-10-23] — Viktor send visibility, inline errors, safe draft revisions

- Increased send disc to 42px within a 48px hit target, maintaining equal 10px optical gaps from the capsule top, right and bottom.
- Moved retry action from a floating composer banner into the failed assistant message; replaced raw internal action errors with clearer explanations.
- Corrections to unconfirmed schedules, including a later wake-up time, now request a complete read-only replacement draft and reject accidental mutation actions and status-only answers before any writes.
- Added layout and draft intent regression tests.

## [2026-10-23] — Viktor send circle optical inset

- Corrected oversized Send control: previous filled circular wrapper painted the entire canonical icon button's padded touch surface and nearly met the top/right/bottom capsule edges.
- Replaced the nested filled action wrapper with a 34px circular surface inside a separate 44px tappable/accessible InkWell. Matched capsule padding and optical spacing: 15px painted margins on three sides at idle.
- Added widget regressions for exact circle and tap dimensions, vertical centering and optical margins across desktop/mobile widths. No AI or persistence changes.

## [2026-10-23] — Viktor dialogue completion and composer geometry

- Fixed repetitive timezone-correction conversations: an explicit Moscow correction of a past uncommitted timetable restores the full assistant draft and corrects its erroneous New York zone label without converting intended wall-clock hours or saving any plans.
- Provider status-only replies such as "Сейчас проверю" are never displayed as finished itineraries: bounded repair or an explicit failure instead of a conversation loop. Relevant past detailed drafts remain within bounded conversation context after repeated incomplete turns.
- Standardized a shared 840px message/composer grid with 16px matching column insets, a symmetric inner control row and 14px visible right inset for the Send circle.
- Added unit and widget regression tests; no PocketBase schema, permission or automatic plan write changes.

## [2026-10-23] — Viktor composer contrast and alignment

- Aligned the chat input with the full 760px conversation column instead of the previous 660px limit, with matched message gutters.
- Added elevated contrast, a visible soft shadow, and a subtle outline while keeping the TextField transparent (no rectangular inset).
- Vertically centered text and microphone/send controls in the idle row. Added a high-contrast circular send action (including a visible neutral disabled state) using the canonical app icon button.
- Extended tests for width, vertical baseline, shadow and circular action. No changes to AI action execution, voice, persistence or timezone behavior.

## [2026-10-23] — Viktor chat inset and scrollbar visual parity

- Removed white rectangular background inherited by the composer TextField from the app-wide InputDecorationTheme; the rounded chat capsule is now the only painted input surface.
- Moved message scrolling to a full-window viewport, keeping conversation messages centered at 760px and the thin, auto-hidden 3px scrollbar at the far right edge of the window. Disabled duplicate Viktor-local automatic desktop scrollbars while preserving standard wheel/touchpad/touch scrolling. Added Windows-theme and full-width viewport regression tests with a deliberately white global input background.
- No changes to PocketBase, assistant reasoning, voice recording or plan actions.

## [2026-10-23] — Viktor compact ChatGPT-style composer

- Refined `lib/features/viktor/viktor_composer.dart` after direct screenshot comparison: replaced the always-two-row, wide input with a centered compact inline editor + mic + send surface, width capped at 660 logical px. Multiline content still grows and scrolls without changing Viktor's voice or command processing.
- Strengthened `test/viktor_chat_layout_test.dart` with compactness, inline alignment and responsive width regression tests for phone/desktop plus long pasted messages. No changes to PocketBase, AI logic, or plan writes.

## [2026-10-23] — Viktor natural-language timezone and itinerary follow-ups

- Removed example-city bias from AI prompts; a user-named timezone takes precedence over the profile setting and local event times stay wall-clock unless a real conversion is requested.
- Correcting an earlier itinerary uses the full earlier draft from conversation history, preserves fixed events, and puts after-midnight events on the following calendar day.
- If an AI provider repeats an already-completed read instead of answering, Viktor makes one bounded model correction using the observations and existing dialogue. Any write proposed during this recovery requires explicit approval.
- Added provider-contract regressions for timezone override and existing-conversation continuity. No PocketBase schema changes.

## [2026-10-23] — Viktor history persistence and replay regression

- Fixed chat history becoming inaccessible when web encrypted local storage is unavailable or full: previously protected outbox writes blocked even healthy PocketBase remote writes. Now remote persistence is attempted in that case, while unsynced in-memory turns show an explicit durability warning.
- Fixed history reload deadlock: when the local pending queue is empty but initial history fetch failed, Viktor retries reading the actual server history, not just resending pending rows. The reconciliation retains on-screen unsent turns without duplicating matching history.
- Fixed "Повторить последнюю команду" being sent to the model as literal user intent. Retry resolves the last actual earlier user instruction, or clearly reports that the previous instruction cannot be recovered; no action is run from a missing instruction.
- Added store/UI contract and Flutter regression tests. No PocketBase migration or destructive changes.

## [2026-10-23] — Viktor Saturday itinerary and dialogue retry safety

- Prevent planning an entire Saturday from failing with an internal mixed-schedule/timer error: YandexGPT and other providers now present multi-activity itineraries as conversational drafts with no writes.
- Even if a model returns multiple `create_plan` actions or improperly mixes a plan with a record timer, show a dated, chronological read-only draft with overlap warnings; never perform partial database writes or start/stop records.
- Pending conversation turns automatically retry owner-scoped encrypted PocketBase synchronization every 20 seconds while Viktor is open, without duplicate concurrent flushes, and cancel retries on exit or success.
- Failed dictated requests can be resent from the conversation without repeating the recording; stale 'executing' voice status is cleared when requests finish.
- Bulk creation of several new plans in one transaction remains outside this fix; drafts cannot be mistaken for saved plans.

## [2026-10-23] — PocketBase migration outage repair and deployment safeguards

- Fixed `1792710000_viktor_turns.js`: explicitly declare `created` as an auto-date field before SQL indexes use it; matches the emergency on-server repair that restored LIFE OS.
- Strengthened `viktor_turns_migration_test.cjs`: verify every indexed column exists, including a negative reproduction of the missing-`created` failure.
- Added an isolated SQLite snapshot + `pocketbase migrate up` preflight **before** any production deployment write or service restart; fail closed on migration errors or insufficient disk space.
- Added scheduled HTTPS PocketBase health checks with deduplicated GitHub incident issues and automatic closure after recovery. Preserve the scheduled workflow in the default `gh-pages` branch.
- Verified GitHub Pages excludes `.github` during artifact sync; installed the watch directly on `gh-pages` and added an explicit default-branch Git sync step to keep its schedule updated.
- No Flutter, Android, PocketBase schema data or personal records edited by this patch.

## [2026-10-23] — Viktor V2 release integration (candidate; not deployed)

- Integrated the current `main` Notes folder fixes without discarding Viktor's model/dialogue changes.
- Restored generated source-document parity for the newly added encrypted conversation outbox contract test.
- Release candidate requires completed GitHub CI and real-account functional validation before a production merge.

## [2026-10-23] — Viktor dialogue retry after transient sync failure (PR #337; not released)

- Keep unsent chat turns in an owner-scoped encrypted local outbox, restore them after reopening the app and retry them in order; avoid disabling all subsequent writes after a transient failure.
- Use stable owner-scoped `client_turn_id` values and read-back verification after ambiguous server/network errors to avoid duplicate history entries.
- Show pending sync status separately from the AI dialogue so technical alerts never pollute model conversation history. Limit long turn content to the PocketBase field size. Offer an explicit «Повторить» sync control without inserting a new chat turn. Full restart/device tests, and end-to-end release acceptance remain outstanding.
- Four JS contract suites passed in a V8 harness, including the new encrypted outbox source invariant checks; CI now invokes them. Flutter compilation and web/Android release builds were not run, and the PR remains unmerged.

## [2026-10-22] — Viktor guarded schedule commit correctness (PR #337; not released)

- Reject duplicate PocketBase plan IDs before atomic schedule commit; `Set.add()` does not return a success boolean, so the old duplicate guard was ineffective.
- Require exact millisecond `updated` revision match on commit, rejecting another device's edit even within one second of preview approval; preserve existing timestamp comparison tolerance for schedule fields.
- Expand `viktor_atomic_schedule_hook_test.cjs` with duplicate-ID, malformed-ID and subsecond stale-approval rollback regressions; JavaScript handler test passed locally, but GitHub CI and authenticated production tests remain blocked/pending.

## [2026-10-22] — Viktor V2 agent groundwork (PR #337 — unmerged, NOT released)

- Add owner-scoped, append-only `viktor_turns` for cross-session/cross-device conversation history. Client restores recent messages and persists turns without overwriting a second device's changes; provider receives at most 12 recent bounded turns, not credentials.
- Add `search_notes`, `read_note`, `search_record_notes` and `read_record_note` so Viktor can locate dated historic texts in Notes **and** Records and quote exact numbered lines after reading a source.
- Add `edit_note_line` with exact old-text checks, rich formatting/media preservation and normal Brain preview, freshness and consent. Editing text inside historic Record notes is not yet available.
- Guard exact-line questions against prematurely stopping on search snippets, test owner isolation/schema and multi-turn context, document acceptance gates in `docs/VIKTOR_AGENT_V2.md`.
- Bulk moves now use an owner-scoped all-or-none PocketBase transaction with server-side stale-row and collision guards, category/tag/title/keep selectors and priority ordering. Client independently rechecks saved times.
- **NOT finished:** semantic memory beyond the chat history, durable weekend draft alternatives with new event creation, and authenticated real-account multi-day acceptance tests. No production release or full-readiness claim.

## [2026-10-23] — Categories manager UX (PR #341; validation in progress)

- Replace Categories tile bands with a responsive tree manager: desktop side-by-side inspector, mobile compact list and bounded edit surface.
- Reuse the canonical 300 ms AppHoldToReorderListener/AppReorderableList without drag buttons; sibling reorder and cross-parent placement through existing category Brain paths, with Undo.
- Compact the editor with primary fields, color/icon selection and sticky Save. Keep translation, keywords, default and delete options in Advanced.
- Prevent cyclic parent changes before optimistic or PocketBase mutation. No collection schema changes.

## [2026-10-22] — Viktor bulk move clock/read contract (pending production verification)

- Accept explicitly stated clock variations (9, 9.00, 9 утра, 09:00 NY, 9 часов по Нью-Йорку) in a bulk move, normalize to HH:mm and refuse ambiguous times.
- Strip redundant `list_day_plans` observations from a single `bulk_replan` proposal, even if the read inspected another date; never discard unrelated write actions.
- Preserve fresh Brain preview, conflict detection and confirmation before any schedule mutation. Real-account move has not yet been verified.

## [2026-10-22] — Viktor bulk clock and redundant read repair (pending deployment)

- Fix status-filtered `bulk_replan` proposals rejected for unambiguous `start_time` spellings such as `9:00`, `9 утра`, `09:00:00`, or `09:00 NY`. Normalize to strict `HH:mm` and an explicit New York timezone where present; reject ambiguous, missing, conflicting or invalid times.
- When the model accidentally emits `list_day_plans` for only the source/target days together with exactly one `bulk_replan`, normalize to the protected single bulk action. Do not silently drop unrelated reads or additional writes.
- Strengthen Yandex instructions to emit a single bulk action with canonical clock/timezone fields. Preserve Brain fresh-state loading, conflict rejection and explicit approval before writes.
- Add contract tests for exact 21-to-22 October user scenario, negative cases and serialization. No live user's plans have been changed or tested.
- A trailing explicit `отмена` / `cancel` (including repeated dictation) cancels the entire pending command locally, before any model or write action.

## [2026-10-22] — Viktor read-to-write bulk handoff (pending production verification)

- Fix provider `continue:true` with a valid mutation: the app no longer rejects it as an invalid read-only observation. Final `bulk_replan` proceeds to Brain's independent two-day preview and confirmation.
- Yandex compact and general AI instructions explicitly restrict `continue:true` to reads. Bulk status-based replanning uses fresh Brain state without unnecessary read tool loops.
- Do not silently return a list as if a requested edit succeeded when the model repeats a read without proposing changes.
- When the model sends `continue:true` with no tools, request one bounded schema correction; never treat it as a read result or silently execute a write.
- Added read/write transition unit regression and PocketBase instruction checks. Live account preview, user consent and actual schedule result are still not verified.

## [2026-10-22] — Viktor bulk status and SpeechKit backend diagnostics (proposed, not deployed)

- Normalize explicit `bulk_replan` completion status synonyms from AI output to the canonical `complete`/`incomplete`/`all` contract, while rejecting ambiguous statuses and preserving Brain-controlled, consent-gated edits.
- Fix generic PocketBase/HTTP speech error diagnostics: retain real HTTP status and submit/poll stage without disclosing server response content or credentials.
- Confirmed live failure: both Yandex PocketBase routes answered anonymous requests with HTTP 400 `{data,message,status}` instead of the hook's expected HTTP 401, while the non-Yandex transcription route correctly returned 401.
- Root cause: PocketBase route callbacks run in isolated JavaScript contexts; top-level `viktorYandexSpeechAuth`/`viktorYandexSpeechFrames` were invisible inside callbacks. Extracted pure helpers to CommonJS and `require` them inside each route callback.
- The Yandex hook test now rehydrates each route in its own clean VM; production post-deploy smoke verifies both routes return HTTP 401 unauthenticated. Prior pre-deploy PR smoke exposed the defect but cannot be an acceptance gate before deployment.
- Root-cause acceptance requires BOTH isolated-handler tests and authenticated on-account microphone transcription. HTTP 401 endpoint smoke alone does not establish functioning Yandex STT.
- This patch does not claim a live authenticated SpeechKit transcription or user-schedule success. Await CI and on-account verification.

## [2026-10-22] — P0: fast warm reload and recoverable web startup

- Made the external Google API script asynchronous; a slow or unreachable `apis.google.com` can no longer stop HTML parsing and Flutter bootstrap.
- Enabled `--no-web-resources-cdn` and **explicitly override the generated Flutter loader** to use `canvasKitBaseUrl:"canvaskit/"`. Inspection of the previous deployed bootstrap showed that merely bundling CanvasKit did not stop fallback to `gstatic.com`. CI now checks the deployed bootstrap itself and the local CanvasKit JavaScript/WASM assets.
- Removed redundant pre-`runApp` browser PocketBase initialization and secure session restore, and skipped repeated web secure-storage writes during valid cached-session checks. Kept native initialization unchanged.
- When device settings are absent, hydrate from the locally persisted, valid signed-in PocketBase profile record before background server reconciliation; first-time logins without trusted local profile data still require server settings.
- Added an 8-second recoverable Flutter startup screen and a 12-second HTML entrypoint failure state with retry; neither signs the user out or purges local data.
- Added CI startup contract guards so these specific blocking startup patterns cannot silently re-enter the release.
- Synchronized release and PocketBase prerequisite workflow definitions onto GitHub's actual default branch (`gh-pages`), not merely `main`; previous deploys loaded the stale default-branch workflow and overwrote the local CanvasKit configuration. This commit retriggers the corrected release pipeline.
- Source and deployment validation is required; live warm/cold-start timing on the user's actual connection remains unmeasured.

## [2026-10-21] — Viktor repeated read-loop and SpeechKit response repair (pending CI)

- Read-only plan queries now return their first Brain-validated observation; repeated tool calls reuse observations rather than surfacing `Виктор повторно запросил те же данные`.
- Exact-title matches are highlighted from the returned plan list for "show my plan..." queries without any hard-coded AGE Solutions business logic.
- SpeechKit REST v3 parser handles adjacent JSON response frames without newline delimiters, as documented by Yandex; unit coverage includes refined/final text without duplication.
- Improve missing-error-code SpeechKit diagnostics, while avoiding disclosure of raw response content.
- Live user's SpeechKit and production read-query validation still pending; simulated CI tests alone cannot establish end-to-end success.

## [2026-10-21] — Viktor duplicate-safe plan entry, NY timezone and voice correction (pending CI)

- Check existing same-day plan titles before announcing collisions or creating a duplicate. Present exact conflicting intervals for genuinely new meetings; never silently override existing tasks.
- Interpret `create_plan.timezone` with DST-aware shared timezone catalog, including NY/New York, and translate to the profile-wall calendar.
- Fix Yandex SpeechKit v3 `finalRefinement.normalizedText` recognition parsing, deduplicate refined/final chunks, and allow mixed Russian/English command speech.
- Replace anonymous voice failure with capture-stage or recognition-stage diagnostics. Added regression tests for AGE Solutions/FALCON duplicate, NY conversion, mixed voice output and error handling.
- Remote authenticated E2E with this user's specific plans and microphone still required before claiming verified production behavior.

## [2026-10-21] — Viktor plan category and creation receipt parity (pending CI)

- Agent-created plans now use the existing `identifyCategory(title)` keyword/subcategory resolver from ordinary Planning quick-add. It rejects archived/invalid matches and falls back to an active configured category rather than always using the default.
- Plan preview shows the chosen category, exact date and duration from validated tool arguments. Model prose no longer claims writes or durations before Brain execution.
- Added `addPlanningTaskWithReceipt` to distinguish remote-acknowledged writes from locally accepted pending synchronization; Viktor displays an explicit queued/synced result rather than treating them equally.
- Dedicated category keyword and fallback regressions added to release tests. Actual user's RCC category data and PocketBase live BYOK end-to-end remain to be verified.

## [2026-10-21] — Viktor Yandex refusal diagnostics and prompt reduction (pending CI)

- Split Yandex upstream `content_filter` from explicit model `refusal`, with precise Russian-language diagnostics. Neither is silently retried or circumvented.
- Reduce the model-facing Yandex system prompt to a concise universal catalog of the same allowed LIFE OS tools; keep all actual authorization and data validation in Brain.
- Add JS regression cases for distinct refusal markers, valid null refusal and compact agent instructions. A real authenticated provider response is still required to determine whether Yandex actually filters the reported benign event request.

## [2026-10-21] — Restore original Time View drag with isolated cursor lock

- Restored the exact pre-regression Time View pointer handler, collision/drop resolver, scroll ticker, and positioned-card animation. All unrelated interaction rules retain their original behavior.
- Corrected edge-scroll cursor drift by rendering only the lifted card with an additional unconsumed scroll-offset transform. No global day/cascade recomputation occurs on stationary cursor scroll; drop resolves against the latest scroll offset on release.
- Kept the requested compact time indicator and semi-transparent (74%) card. No extra aesthetic changes.
- Cursor lock tests cover stationary scroll, reverse scroll, and the visual correction between pointer events. Runtime browser verification is pending.

## [2026-10-21] — Viktor malformed Yandex response recovery (pending CI)

- Classify upstream model response failures and retry a malformed YandexGPT proposal once with supported `json_object` mode instead of failing immediately with `invalid_model_response`.
- Support common structured text content variants while refusing truncated output, missing actions, and safety refusals; never infer tool actions from ordinary prose.
- Show bounded, private, Russian-language error reasons. Added Node regression cases for truncated/invalid/refused and safely recovered model output; no user-data writes.
- Requires CI, production PocketBase->Flutter Web deployment and authenticated YandexGPT test before claiming full end-to-end success.

## [2026-10-21] — Tactile drag restoration and cache-first warm reload

- **Superseded:** Earlier drag-controller alteration caused regressions and has been reverted. Original gesture recognizer, animation, collision resolver and positioning are restored.
- Drag card opacity reverted to the requested 74%; compact time chip remains.
- Removed unconditional browser cache deletion and service worker unregistration on each reload. Flutter assets remain revisioned by release SHA.
- Warm startup initializes PocketBase without a blocking health probe, uses the local cached session, hydrates the category tree from scoped local storage, and starts server auth/catalog refresh in the background.
- Regression coverage retains pointer/scroll geometry and the scroll-only lifted-card compensation.

## [2026-10-21] — Viktor typed tool contract repair (pending CI)

- Exposed actionable schema errors: action index, tool name, rejected field names, and allowed names, without exposing parameter values. The existing one-turn model retry can now correct the actual validation error instead of repeating a generic `Unexpected Viktor action field`.
- Enabled YandexGPT `response_format=json_schema` for a constrained proposal/action envelope. Server-side tool name allowlist intersects the client's advertised capabilities; the local Brain-backed typed contract remains the only authority for execution.
- Added generic `create_plan` example for ordinary dated events, and Node/Dart regression tests verifying schema, safety and repair context. No user data changed by development; live BYOK account test remains a release gate.

## [2026-10-21] — Time View cursor anchor and compact time feedback

- **Superseded:** The heavy per-scroll-frame drag resolver has been removed. Original drag and drop solver is preserved; only the lifted visual compensates for viewport scroll between pointer events.
- Drag card remains at 74% opacity; the full-width dark time stripe stays replaced by a compact neutral time chip with a 16px label.
- Added scroll-offset/pointer anchoring regressions in `test/plan_time_drag_gesture_contract_test.dart`. Web deployment and real-device drag interactions remain verification gates.

## [2026-10-21] — Viktor same-day priority insertion (pending CI)

- Added `create_plan.conflict_policy = shift|reject`: reusable deterministic planner inserts priority blocks and cascades flexible saved plans preserving each duration/order; blocks completed/fixed/recurring/virtual/unsynced tasks and day overflow.
- Consequential priority insertion requires consent, same-day fingerprint revalidation and canonical Brain bulk updates followed by plan creation. Creation failure attempts rollback of shifted plans; non-atomic errors are surfaced.
- Updated provider prompt to distinguish creating a priority plan from `bulk_replan` and propose a clearly disclosed default duration when unspecified. Gateway retries one rejected typed model proposal with validation feedback before failing closed.
- Added dedicated regression tests and Android CI gate. No user plans were changed by development; authenticated provider E2E required before claiming complete coverage.

## [2026-10-21] — P0 Planning quick-add: first-frame local feedback

- Planning quick-add now places the scheduled task in `_optimisticTasks` and clears the text field synchronously. The PocketBase create starts in a post-frame callback, so a slow server cannot delay first paint or block the next entry.
- Planning stream now subscribes before its first cache emit (previously lost on a broadcast hub) and offers an immediate-local refresh bypass for new plans while keeping network/alarm/disk effects debounced.
- Optimistic tasks are reconciled by client plan ID instead of title/date, so identical new task titles cannot hide pending cards.
- Added a regression test for a cache-first Planning stream. Cross-platform build and live timing verification remain release gates.

## [2026-10-21] — Viktor cross-day agent scheduling (pending CI)

- Removed the UI-selected-day restriction for schedule actions. Added reusable `ViktorDateScope` to resolve explicit plan/tool dates, multi-day bulk source/target, and date validation.
- `bulk_replan` now loads real user-owned plans for the specified source/target dates regardless of the open screen; `list_day_plans` fetches requested day; create and position/swap previews use their intent date.
- Profile-timezone today/yesterday/tomorrow supplied to model separately from selected calendar day. Updated model-neutral tool prompt; added cross-day regression with status filtering and 09:00 New York placement.
- Source/target collisions, immutable recurrence and fixed time safeguards, freshness preview and approval remain enforced. Requires live credential-backed verification; not complete UI action parity.

## [2026-10-21] — Bulk Planning date/time editing: unified picker and schedule-diff guard

- Replaced separate date/time controls in `bulk_planning_edit_sheet.dart` with a unified **Start of sequence** Omni-Picker and an explicit date-only mode. Choosing a date and 20:00 now retains both values.
- Updated `planning_bulk_edit_actions.dart` to compare final task wall schedules instead of treating "same day" as "no changes"; unchanged plans are not PATCHed. Preserves ordered, gap-free starts and task durations.
- Corrected RU/EN sheet labels, explanatory hints, and canonical `AppButton` action. Added regression tests in `test/plan_time_bulk_drag_test.dart`.
- Web release and live account verification are required before declaring a production fix.

## [2026-10-21] — Viktor list tools and bounded agent observations (PR; pending CI)

- Added owner-scoped backlog item discovery, complete/reopen and rename tools, routed through existing Brain `fetchBacklogPlans` and `updatePlanningTask`; checks old title/status and rejects Notes, scheduled items and recurrence.
- Viktor can make up to four distinct read-only observation passes with stable request ID and labeled results; repeated identical requests or a mixed read/write observation fail closed. The provider remains replaceable.
- Single reversible actions skip redundant confirmation while retaining fresh preview validation. Consequential edits and multi-action batches still require explicit approval.
- Updated agent contract tests, prompts and UX contract. Not full interface parity; Flutter/Android/Web CI and credential-backed E2E remain release gates.

## [2026-10-21] — Viktor general application-agent foundation (in validation)

- Added a model-neutral capability catalog and validated tool proposals for Notes, Paths, Categories, Tags, safe Profile settings and existing plan/record operations.
- Brain-owned domain executor provides authenticated reads, note text creation/editing, category/tag CRUD, creation of versioned Paths and allowlisted settings changes. Mutation proposals require an explicit dry-run preview; multi-domain requests warn that cross-service writes are not atomic.
- Yandex/OpenAI/Gemini/Groq/GigaChat proposals now receive safe user-scoped category/tag/note/Path metadata when relevant. Prompts list supported tools and prohibit code/database access or imaginary execution.
- Added contract tests for cross-domain input, multiline Notes, Paths staging, scope and forbidden settings. Full parity with every LIFE OS UI action, autonomous iterative tool-calling and real-user E2E remain open; do not advertise as complete.

## 2026-10-21 — Viktor cloud save quota and dialog width [fix]

- Fix false red `QuotaExceededError` after successfully saving BYOK credentials to PocketBase: web uses authenticated cloud metadata as the source of truth and skips redundant SharedPreferences/localStorage writes; native optional preferences fail gracefully.
- Bound Viktor model-settings dialog to 560 logical pixels on desktop (responsive 16 px screen inset), and place errors in the scrollable body instead of the action bar to prevent full-screen horizontal expansion.
- Add deterministic test for cloud/browser preference-write policy. No browser cache/IndexedDB data is cleared.

## 2026-10-21 — Morning prompt browser persistence repair [fix]

- Use existing browser IndexedDB storage for the morning check-in switch instead of SharedPreferences/localStorage, whose browser quota/invalid cached settings can reject even small saves.
- Keep native device settings in SharedPreferences; migrate old browser OFF state best-effort. Do not block switching when old localStorage cannot be read.
- Add Chrome browser persistence regression covering OFF across reload, bad legacy values and ON/OFF transitions.

## 2026-10-21 — Morning toggle web save error hotfix [fix]

- Remove the extra SharedPreferences reload after setting the morning check-in switch. Await the real write and read the updated cache directly, avoiding a web-only error/false rollback.
- Make legacy preference migration ignore unrelated or malformed non-boolean keys; add a UI regression that switches the toggle OFF, unmounts Settings, and verifies it remains OFF when Settings remounts.

## 2026-10-21 — Morning check-in toggle survives web refresh [fix]

- Store the optional morning prompt toggle under a stable local key instead of a profile id captured during login hydration, and verify persistent readback before reporting success.
- Migrate existing disabled profile-scoped preferences (including the former local fallback). The setting remains device-local and independent from sleep records/synchronization.
- Render a loading indicator rather than briefly showing ON until persisted data has loaded; test reload, late profile hydration and migrations.

## 2026-10-20 — Viktor Russian model candidates + two-card voice swap [PR, not deployed]

- Add Sber GigaChat and YandexGPT AI Studio BYOK model adapters and an explicit account-scope/folder-ID UI; provider URLs and scope values are allowlisted.
- Add validated two-card swap proposal with chronological reflow, fixed/recurrence guards and tests.
- Ground voice instructions in selected planning cards or both spoken card titles. After STT, send recognized command automatically; allow simple unambiguous swap without a second modal.
- Keep existing independent STT providers for Giga/Yandex text models. True Yandex live Realtime voice remains follow-up. Require CI, live credential testing and release before claiming complete.

## 2026-10-20 — Viktor recorded speech fallback (staging branch)

- Replaced unreliable Yandex/Chrome Web Speech browser dictation with actual PCM16 WAV capture, visible mic level and timer and provider-funded server transcription.
- Transcript is displayed in the chat input for review, not automatically sent; errors are inline and informative.
- BYOK OpenAI/Groq/Gemini speech providers supported, separate voice key for OpenRouter. Added authenticated server-side speech hook and contract tests.
- Not shipped until live CI, PocketBase endpoint deployment and web publish are verified.

## 2026-10-20 — Prevent Time View cards covering one another [fix]

- Time View now assigns separate horizontal visual lanes within overlapping scheduled intervals (including fixed meetings) while preserving actual start/end times and hour alignment.
- Unrelated and merely adjacent cards remain full width; overlapping clusters reclaim full width when the conflict ends.
- Added regression cases for 14:00–15:00 webinar / 14:30–15:15 task, transitive 3-way overlaps and touching boundaries.

## 2026-10-20 — Prevent false fixed-time barrier on Time View drag [fix]

- Limit target-card insertion, empty-slot drops, and multi-plan cascades to the moved plans and their collision-connected chain.
- Preserve unrelated fixed meetings and pre-existing conflicts elsewhere on the day. Genuine fixed-time collisions still reject the move.
- Cover a 19:00–19:45 free-slot move, unrelated fixed overlap, and real fixed collision with regression tests.

## 2026-10-20 — Viktor BYOK beta integration (draft, not deployed)

- Unified in-app Viktor chat and dictation; removed separate floating microphone and Smart Plan voice sheets. Provider options OpenAI/Gemini/Groq/OpenRouter with session-only BYOK.
- Authenticated BYOK for Free and Pro, hosted disabled pending billing and metering.
- Strict action proposals, schedule preview, recurrence guards, overlapping new-plan check, stale-preview rejection, and Brain writes.
- Beta release checklist: `docs/VIKTOR_BETA_RELEASE_CHECKLIST.md`.

## 2026-10-19 — Optional Timeline morning check-in [feature]

- Added Settings → Preferences → Start of day (mobile Settings also) to disable or re-enable the automatic "Start the day" sleep check-in.
- The default remains enabled. The per-profile device preference survives restart; the gate skips suppressed prompts without modifying sleep imports, stored sleep records, or per-day completed check-ins.
- Added preference isolation/persistence tests; no PocketBase schema changes.

## 2026-10-19 — Restore real Notes folder paper, spacing and fixed tab positions [fix]

- Correct regression in Lists where merely selecting a pinned category removed/reinserted it at the front, wrote altered preference order and scrolled tabs to start. Selection now preserves position and scroll offset.
- Revived the approved early-October real folder-tab silhouette and its seamless content-paper connection without nested frames. Animated folder background (260ms) follows selected category in light/dark mode with 18px interior card separation.
- Added regression tests for stable selected-category tab ordering and animated folder paper inset.

## 2026-10-19 — Notes restored folder tabs and explicit category + [fix]

- Restored colored folder-edge tabs on mobile and desktop Notes, including category color as the tab paper and legible 16px labels.
- Kept + permanently visible beside the scrollable categories and added explicit choose-existing and create-new options using the shared category tree/creation flow.
- Pinned tab choices synchronize with Lists state immediately and persist as manual chips. Added action-sheet regression coverage.

## 2026-10-17 — Calendar Week shares the Time View drag engine [fix]

- Replaced Calendar Week's independent Flutter Draggable implementation with the canonical TimelinePlanInteractionBlock pointer/hold gesture, including drag preview and automatic scroll/page gesture lock.
- Reused the existing Time View insertion cascade for drop-before/drop-after and 5-minute snapped empty slots, with fixed-time barriers, group offsets and canonical optimistic Brain persistence.
- Removed Calendar-only PocketBase ID eligibility rejection and added a pointer drag regression test covering gesture start/end and tap preservation.

## 2026-10-17 — Calendar adjacent dates, visible time and drag/drop [fix]

- Render dates and scheduled plan indicators for the preceding/following months in muted grey; keep them interactive.
- Preserve visible start times on compact Week cards and category groups. Month existing-plan taps open editing, empty cells create new plans.
- Add hold-to-drag of individual plans and grouped blocks to Week slots or Month dates, with duration/gap preservation and a fixed-time-aware, conflict-cascading backend update path.
- Add Calendar drag/reschedule regression tests and document the interaction contract.

## 2026-10-16 — Calendar click-to-create and week category groups [fix]

- Calendar date-cell and empty week time-slot taps now open a new plan draft with the clicked date/time, without changing the global header or Timeline/Plans day.
- Week-grid dense tasks form visual-only contiguous parent-category blocks with collision-safe lanes, hover summaries, and a tap-to-expand sheet with canonical interactive plan cards; independent PocketBase plans are unchanged.
- Added grouping/lane tests and updated the Calendar UX and structure contracts.

## 2026-10-16 — Bulk edit date/time sequential reschedule [fix]

- Fixed multi-select rescheduling: a picked 09:00 is the start of the selected block, not the start of every plan.
- Placed selected plans end-to-start in their visible order, preserving durations and writing the final actual start/end to PocketBase.
- Shift only conflicting destination-day plans to prevent new overlaps; abort rather than moving a nonpatchable virtual or optimistic target plan.
- Date-only bulk moves retain individual clock times. Added tests for Thursday-to-Monday rollover, gaps, fallback durations and collisions.

## 2026-10-16 — P0 resilient Timeline capture and idempotent retry [fix]

- Moved browser record-mutation outbox from quota-constrained SharedPreferences/localStorage to IndexedDB transactions. Existing queued records migrate before the old journal key is released.
- Timeline input drafts also persist in IndexedDB, with one-time legacy draft recovery.
- Retry preserves one stable business UUID and original start instant; duplicate capture queue rows and stale-title retries are prevented.
- The previous running timer is no longer stopped before the next recording has passed local durable staging.
- Added real Chrome IndexedDB regression coverage in CI. Keep server/network status separate from confirmed local acceptance.

## 2026-10-16 — P0 record capture without category-related data loss [fix]

- Removed the pre-outbox rejection when the category catalog has not hydrated; create requests now retain the selected local category ID and wait for valid PocketBase relations before replay.
- Added persistent Timeline quick-entry draft recovery, explicit submit journaling and serialized draft writes before clearing accepted input.
- Corrupt record mutation outboxes are no longer silently decoded as empty and overwritten. Added durability, unresolved-category and draft recovery regression contracts.
- User input remains recoverable during authentication or local persistence failures. Server-side receipt is still required before calling a pending record synchronized.

## 2026-10-16 — Seamless Notes toolbar bottom fade [ui/fix]

- Removed the opaque black-tinted blurred backplate behind the canonical floating Notes toolbar. The blur now feathers progressively into the editor at its bottom edge, with no rectangular boundary.
- Kept the toolbar outside the filtered layer and interactive, preserving Notes block tools on mobile, desktop and in embedded Planning edit sheets.
- Added the canonical fade regression to Android release CI. No data or sync schema changes.

## 2026-10-15 — Planning edit-sheet canonical three-tab layout [ui/fix]

- Restored Notes as the first dated-plan tab alongside Repeat and Parallel plans, using the existing block editor and floating formatting toolbar (no substitute rich-text UI).
- Placed start/end time and category tags immediately after the category picker, above the tabs. Fixed the action footer beneath the active content instead of splitting the modal into conflicting vertical sections.
- Replaced the old desktop 5:1 Notes/schedule allocation with a single tab-content viewport; covered ordering, responsive desktop/phone geometry, and tab switching in Flutter widget tests.

## 2026-10-15 — Auto-scheduled plan workday rollover [fix]

- Auto plan creation now checks that the full duration fits the visible/category working window; if full, it searches up to 14 days ahead rather than writing an invisible beyond-hours interval.
- Planning quick add, Smart Plan, voice-plan and direct dated add update the actual destination date, initial commitment day and postponed flag together. Manual explicit times are preserved.
- Shows scheduled destination or a clear no-slot warning and adds targeted overflow regression tests.
- PocketBase schema unchanged. Existing historically misplaced plans are not automatically mutated; CI and production verification required before merging.

## 2026-10-15 — Planning dated edit-sheet layout recovery [fix]

- Corrected desktop dated-plan edit-sheet pane allocation: Notes no longer takes five shares of the sheet while time, tags and recurrence are forced into one. The Notes pane now takes one share and schedule controls three, with existing mobile keyboard handling unchanged.
- Added a widget regression test to keep the schedule panel larger than the rich-text editor, plus CI coverage.

## 2026-10-15 — Record create write-ahead and rapid-input reliability [fix]

- Removed global previous-write gating from record creation so deliberately consecutive starts are not silently rejected during slow PocketBase requests.
- Primary/child/completed record creates now stage durable UUID-keyed outbox operations before any network POST; child stop+create handoff is staged as one FIFO batch.
- Serialized record outbox mutations and switched flush to per-operation acknowledgement; stale update acknowledgements no longer erase later edits or new creates.
- Added server UUID lookup before create retries to avoid duplicate records after a lost response, and rehydrated queued local create shadows on full refresh/restart.
- Preserved the quick-entry text until the local write is durably staged; genuinely failed record writes now display a specific localized error instead of a generic try-again toast.
- Added focused record write durability regression tests. Live PocketBase and cross-platform verification remain required before release.

## 2026-09-30 — Planning Time View date-swipe frame pacing [fix]
- Adjacent Time View dates now render frozen snapshot content ahead of the horizontal swipe instead of staying blank until page activation.
- Live Planning resources and shell date commits now switch only after the horizontal pager settles, removing recurrence/timezone/layout activation work from the swipe threshold without restoring the old multi-day mounted strip.
- Nested vertical Time View scroll notifications no longer drive the horizontal date-pager settle gate.

## 2026-09-29 — Planner no-hidden-cascade recovery [fix]
- Planning Time View: fixed stale UTC instants overriding manual/recurring wall-time moves, so dragged recurring plans and collision-resolved creates no longer snap back to their old time.
- Recurrence: single-occurrence edits of materialized recurring plans now await the PocketBase patch before optimistic state is released.

- New plans use an existing fitting gap or append after the last plan; creation never shifts existing plans to make room.
- Time View rendering no longer performs hidden post-frame schedule mutations.
- Recurring Time View drag/drop now resolves target insertion before applying occurrence/future recurrence scope.

## 2026-09-29 — Recurring edit scope only on Save [fix]

- Recurring plan edits now stay as local in-sheet drafts while typing/changing fields; autosave no longer opens the occurrence-scope dialog.
- The occurrence/future-series choice is requested only after explicit Save, with a regression contract test covering the trigger boundary.

## 2026-09-23 — Record midnight interval guard [fix]

- Prevented stopped-record autosave from writing temporary invalid start/end picker states across midnight or date edits.
- Added Brain-side guards so record time mutations with `end_time <= start_time` are rejected before optimistic cache or PocketBase writes.
- Timeline no longer prints negative durations for legacy invalid rows; the server interval-order hook remains the final persistence gate.

## 2026-09-23 — Recurring-plan immutable history [fix]

- Replaced recurring edit/delete scope with two user choices: one occurrence or this and all following occurrences; removed user-facing whole-series mutation.
- Implemented future scope as an RRULE series split so earlier recurrence history stays unchanged while future materialized exceptions move with the new future series.
- Fixed recurring occurrence editing to inherit the parent recurrence rule and aligned the recurrence scope dialog to one left edge.
- Added canonical `docs/FUNCTIONS.md` and `docs/USER_GUIDE.md` recurrence documentation.

## 2026-09-11 — Duration-responsive PlanCard redesign [ui]

- Reworked canonical Time View `PlanTimeTaskCard` layouts to match the approved duration-responsive card design: 12px checkbox→content spacing, larger title/tag rhythm, 2px progress separator, tighter progress/footer spacing, and bottom-pinned breadcrumbs.
- Every Time View Plan card now renders its category icon as the existing low-opacity category watermark; Play uses a larger 24×26 triangle with 8px rounded corners on a transparent default background while checkbox/Play/Options hover behavior and completed-card strikethrough/state behavior are preserved.
- Component Lab now includes 10/30/45/60/90-minute Time View examples plus a completed-state example.

## 2026-09-11 — Browser extension live current-record refresh [fix]


- Fixed stale active-record state: cached/open-tab snapshots are now render-only and can no longer suppress a canonical Brain/PocketBase refresh.
- Every popup open forces `bridge_sync`; while the popup stays open it refreshes every 15 seconds, with service-worker de-duplication so overlapping refreshes do not create parallel bridge tabs.
- Published browser companion v0.2.2.

## 2026-09-11 — Time View equal-duration card height [fix]

- Fixed a Time View geometry bug where the last task in an adjacent group could render slightly taller than the previous task with the same duration.
- Card height is now determined only by canonical duration/card metrics; adjacency only reserves the canonical 4px boundary gap by stretching the affected hour when needed.
- Added a focused regression test for two adjacent 10-minute cards where the second card ends the group.

## 2026-09-11 — Browser extension sync-state polish [fix]

- Fixed the Stop control appearing before an active record was confirmed.
- Removed the duplicate top-level Syncing label and stopped replacing the current-record card with Syncing on every popup open.
- Reused the last canonical running-record snapshot immediately, warmed it from open LIFE OS tabs, and refreshed it in the background so the popup opens as a usable mini-client instead of a blocking loading screen.

## 2026-09-11 — Browser extension record companion [fix]

- Replaced the Quick Add-only popup with a LIFE OS mini companion: canonical current active record, live elapsed timer, Stop, new running-record Start, and one-click web-app access.
- Routed record reads and Start/Stop actions through the authenticated LIFE OS web shell and existing Brain/Highlander paths; the extension still stores no PocketBase credentials and performs no direct PocketBase mutations.
- Rebuilt the popup from LIFE OS design tokens and card/button geometry, while preserving the approved Victor browser-extension icon.

## 2026-09-11 — Browser extension Quick Add [feature]


## [2026-09-11] - Victor app icon rollout [shipped]

* **Branding:** [shipped] Applied the approved Victor raven + clock-dial + checklist icon across Android/Wear, Web/PWA, iOS/iPadOS, macOS, Windows, browser extension, and LIFE OS website favicons; rebuilt the public extension ZIP.
* **Android:** [shipped] New ARM64 release APK is produced from the refreshed launcher icon.
* **Source:** [shipped] `branding/life_os_app_icon_master.png` is the canonical Victor icon master used to generate platform-specific icon sizes.

- Added a Manifest V3 LIFE OS browser companion with a compact Quick Add popup, `Alt+Shift+L` action shortcut, context-menu capture for selected text/current pages, and one-click access to the deployed web app.
- Added a web-shell handoff that consumes one-shot extension requests after first frame, dedupes request IDs in local preferences, and creates Plans/Lists through the existing Planning Brain path rather than direct PocketBase writes.

## 2026-09-11 — Planning Time left-edge alignment [fix]

- Kept Time View hour labels inside the shared left content boundary by widening the timeline rail and taking that space from the schedule canvas instead of allowing labels to protrude left.
- Moved the current-time badge back to the left side of the horizontal current-time line; timeline Y/time, drag/drop, resize and scheduling behavior are unchanged.

## 2026-09-11 — Planning Time hour-label clipping [fix]

- Fixed the enlarged Time View hour labels being clipped by the narrow rail: labels now use a fixed-width box anchored to the time axis with the intended gap, without moving the timeline axis/cards or changing scheduling geometry.

## 2026-09-11 — Planning Time rail and current-time marker [ui]

- Increased Time View hour-label size and label-to-axis spacing, with each hour dot vertically centered on its hour text.
- Restored the current-time marker as a thin high-contrast horizontal line with an attached current-time badge, without changing Time View scheduling or interaction geometry.

## 2026-09-10 — Planning Time exact adjacent spacing [fix]

- Corrected the Time View elastic-hour geometry so cards whose wall times directly follow each other render with exactly 4px between their visible rectangles, including mixed-duration sequences; card starts and hour lines remain on the same wall-time Y scale.

## 2026-09-10 — Planning Time precision and controls [fix]

- Kept Time View card starts on the same wall-time Y scale as hour grid lines with 5-minute interaction precision and the existing 4px minimum card gap.
- Restored pointer access to the trailing Play control without changing its existing hover design or card drag/resize behavior.
- Made running actual time above the progress bar fully visible and locally live to the second.

## 2026-08-27 — Stats visual overview [product]

- Replaced the experimental Overview / Day / Plan-Fact Stats surfaces with two focused modes: the original expandable time tree and a visual Charts view.
- Added a donut distribution by top-level category and an hourly waking-day timeline using only top-level category colors, icons, and labels.
- Removed the obsolete `day_stats_dashboard.dart` and `plan_vs_fact_tab.dart` modules; waking-day boundaries, timezone behavior, aggregation, and record semantics remain unchanged.

## 2026-08-18 — Durable Paths architecture [engineering]

- Replaced plan-backed Path runtime compatibility with dedicated PocketBase `paths` + immutable `path_revisions` and a versioned server migration that imports existing V2 roots.
- Added `path_models.dart`, DatabaseService-owned `path_service.dart`, append-only `PathRepository` revision publishing, and Planning-owned `path_planner_bridge.dart`.
- Removed the mixed project-specific `path_governance_service.dart`; Planner startup no longer performs Path cleanup/migration.
- Added hard Architecture Guard laws for Path ownership/marker leakage/project-specific runtime templates and a PocketBase schema parity guard.

## 2026-08-18 — Repository hygiene closure [engineering]

- Removed unreachable compatibility aliases, superseded Notes/desktop-voice UI, and two unreferenced raw voice fixtures; active runtime/design-system owners are unchanged.
- Resolved the retained-product watchlist: dead entries were deleted, while `LifeCard` and `showConfirmDialog` were proven production-reachable and reclassified as normal code.
- Added `repository_hygiene.py` to CI so orphan pure re-exports and new unapproved huge tracked binaries fail automatically.
- Kept the tracked `counter_stt_helper.exe` explicitly because desktop voice still requires that HTTP sidecar; removed developer-machine absolute paths from its build/payload scripts and documented the remaining external model/source inputs.

## 2026-08-18 — Final architecture/documentation parity [engineering]

- Restored the O1 offline/sync indicator under its correct shell-presentation owner and wired it into `ShellTopStatusBars`; Brain queue/retry semantics remain in `OfflineSyncController`.
- Removed stale structure rows and updated Shell, Voice, Planning, Profile, tag-picker, cache/performance, and navigation ownership references to current paths.
- Architecture Guard now checks `APP_STRUCTURE.md` in both directions; `documentation_parity.py` rejects live governing-doc references to missing repo paths.
- Repaired the detailed-structure generator fallback so generated RU folder descriptions cannot silently copy synthesized EN prose, then regenerated the full tree guide from tracked files.

## 2026-08-18 — Shell generic voice-input boundary [engineering]

- Split generic FAB/`VoiceInputSheet` submission into `shell_voice_input.dart`.
- `shell_voice_routing.dart` now stays focused on desktop hotkey/overlay command routing and confirmation.
- Shared failed record-start retry moved to `ShellTaskActions`, so desktop and generic voice siblings do not depend on each other.
- Timeline/Planning/Backlog persistence and retry semantics are unchanged.

## 2026-08-18 — Planning startup ownership [engineering]

- Added `PlannerStartupService` under `data/plans`; shell startup now delegates Planning baseline work there.
- Shell no longer imports Paths compatibility governance directly.
- Historical Path-generated-row cleanup is exposed as an explicit compatibility hook; daily routine and migration behavior are preserved and project governance is still not auto-scheduled at startup.

## 2026-08-18 — Profile hydration alias cleanup [engineering]

- `ShellTopStatusBars` now imports the Profile-owned hydration UI directly.
- Removed obsolete shell/shared and features/shared compatibility re-exports for `ProfileHydrationStatusBar`.
- No UI or hydration behavior changes.

## 2026-08-18 — Shell tab/edit-host dependency graph [engineering]

- Declared `ShellTabHost`'s dependency on `ShellEditHosts` explicitly.
- Reordered shell mixins so edit hosts are available before tab composition.
- Removed concrete `(this as ShellDashboardState)` casts from tab callbacks; behavior is unchanged.

## 2026-08-18 — Shell top status naming cleanup [engineering]

- Renamed obsolete `shell_offline_banner.dart` to `shell_top_status_bars.dart`; the widget is no longer an offline banner.
- Removed the unused `routeTab` parameter from `ShellTopStatusBars`.
- No UI or behavior changes.

## 2026-08-18 — Source-plan link policy ownership [engineering]

- Moved source-plan suggestion enable/mode/dismissal preferences and auto-link threshold policy from shell into Brain `plan_record_link_helpers.dart`.
- Brain now prepares/auto-applies source-plan suggestions and owns accepted/dismissed persistence.
- `shell_task_actions.dart` only hosts the user-facing suggestion prompt and forwards accept/skip/disable actions.

## 2026-08-18 — Shared STT engine lifecycle [engineering]

- Added `SpeechEngineController` under `shared/voice/recognition` as the owner of SpeechToText initialization, readiness/error state, hard reset and locale diagnostics.
- Removed SpeechToText engine state and initialization/reset methods from shell state and `shell_voice_routing.dart`.
- Shell now only prewarms/disposes the controller and hosts the voice sheet/submit routing.

## 2026-08-18 — Sleep foreground lifecycle ownership [engineering]

- `ShellTopStatusBars` is presentation-only again; Health Connect/cloud ingestion no longer starts from a UI widget.
- Added `SleepForegroundReconcileService` under `data/health` for device-first then cloud reconciliation on startup/resume.
- Shell lifecycle starts/stops the coordinator and starts unfilled-time tracking; sync semantics are unchanged.

## 2026-08-18 — Profile hydration UI ownership [engineering]

- Moved `ProfileHydrationStatusBar` implementation into `features/profile/`.
- Shell/shared and old `features/shared/` paths are compatibility re-exports only.
- Hydration error/retry behavior is unchanged; Profile now owns its own status UI.

## 2026-08-18 — Settings feature ownership [engineering]

- `features/profile/settings/settings_page.dart` now owns the real Settings UI.
- `app/shell/shared/settings_page.dart` is a compatibility re-export only.
- Language/timezone behavior and persistence are unchanged.

## 2026-08-18 — Timeline edit result ownership [engineering]

- `shell_edit_hosts.dart` no longer performs Timeline record DELETE/STOP mutations directly.
- Timeline delete/retry and stop follow-up actions now live in `features/shared/edit_sheet/timeline_edit_result_actions.dart`.
- Shell remains the edit-sheet host/router; persistence behavior is unchanged.

## 2026-08-18 — Shell desktop voice integration boundary [engineering]

- Split desktop tray/global-hotkey attach/reattach lifecycle from `shell_voice_routing.dart` into `shell_voice_integration.dart`.
- `ShellVoiceRouting` remains responsible for voice command/STT routing and submission; the integration mixin only connects desktop voice infrastructure to shell lifecycle/chrome.
- Voice behavior, hotkey semantics, tray actions, and recognition flow are unchanged.

## 2026-08-18 — Planning edit result ownership [engineering]

- `shell_edit_hosts.dart` now only hosts/routes the Planning sheet; persisted field edits remain owned by the editor autosave flow.
- New-draft create/collision handling and persisted delete/rollback/undo moved to `features/shared/edit_sheet/planning_edit_result_actions.dart`.
- Removed the Planning optimistic-delete sentinel and duplicated persistence orchestration from shell ownership.

## 2026-08-18 — Shell lifecycle/chrome/task-action recomposition [engineering]

- Reduced `lib/app/shell/app_shell.dart` to the dashboard composition root and shared state contract.
- Extracted dashboard initialization/disposal wiring to `shell_lifecycle.dart` and responsive scaffold/chrome to `shell_chrome.dart`.
- Extracted quick start/plan, record stop/delete, Planning→record start, and source-plan suggestion orchestration from `shell_core.dart` into `shell_task_actions.dart`; `shell_core.dart` is again limited to selected-day/task-loading coordination and shared shell sync UI.
- Moved Paths selected-index ownership fully into `shell_more_menu.dart` instead of a dashboard-state override.
- Registered concurrently added `timeline_sleep_details.dart` in the canonical structure manifest; sleep behavior itself is unchanged.
- No persistence schema, Planner semantics, Timeline semantics, or navigation behavior changed.

## 2026-08-18 — Shell / Paths ownership cleanup [engineering]

- Removed the retired embedded Paths V2/V3 UI/bootstrap stack from `shell_shared.dart` and `shell_more_menu.dart`; shell now only navigates to the first-class `PathsPage` destination.
- Moved marker-era Path → Planner compatibility/governance to `lib/data/paths/compatibility/` and daily-routine Planner bootstrap to `lib/data/plans/` without changing their scheduling/dedupe behavior or running them on Paths open.
- Updated canonical architecture/structure docs and the existing focused contract test to the new owners.

## 2026-08-08 — Notes block actions and drawing preview

- Active Notes blocks now expose a right-side delete action backed by the existing safe `deleteBlock()` document mutation; the action rail is reserved so activation does not reflow text.
- Desktop drawing blocks now decode and display their saved PNG `drawingData` inline instead of showing only the file-style media row.
- Repaired the stale Notes canonical-component test fixture for the required `editing` argument; analyzer and release web build pass.

## 2026-08-05 — Realtime activates on app open

- Cold start now arms PocketBase records/plans/catalog subscriptions immediately after profile hydration instead of depending on the post-frame maintenance queue.
- A transient startup PocketBase backoff now schedules one automatic retry after the cooldown; no user action and no periodic polling are required.
- App-open/resume sync uses one deduplicated push-first path followed by a single catch-up fetch for events missed while suspended.

# 📖 DEV_JOURNAL (Changelog)

## [2026-10-19] - Notes physical folder tabs and usable category scrolling [in review]\n\n* **Notes:** Curved diagonal folder spines with overlap (reference: physical colored index folders); active category paper matches the tab with a 260ms animated change.\n* **Folder navigation:** `All` pinned left, `+` pinned right, categories horizontally scroll between; mouse wheel, mouse drag and touch supported. Selecting a category no longer reorders tabs.\n* **Regression:** Widget tests for folder silhouette, fixed controls and scroll, while preserving the 18px interior card gap.\n\n

## [2026-10-06] - Calendar view selector and swipe navigation [shipped]

* **Calendar mobile/desktop chrome:** removed persistent previous/next arrows; period navigation now uses horizontal swipe and a compact top action capsule.
* **Calendar modes:** added **Year / Month / Week / Events** selector, year overview, agenda-style Events view, visible-period search, and Today/Back actions in the overflow menu.
* **UX contract / l10n:** documented gesture-first calendar navigation and added RU/EN strings for the new modes and controls.


## [2026-10-06] - Canonical one-line input + Timeline mobile geometry

* **`lib/core/widgets/app_text_field.dart`:** added `AppTextField` as the single canonical standard one-line input surface (42px height, 18px radius, shared Notes-derived styling; search icon is a parameter).
* **Timeline:** mobile and desktop quick entry now use the same `AppQuickEntryRow`; the text field and Start/Plan/Add action render at the same 42px height instead of the mobile raw `TextField` / `FilledButton` fork.
* **Notes:** `NotesGlmLibraryInput` now delegates visual ownership to `AppTextField` so Notes and Timeline cannot drift.
* **Design system:** raw feature-local styling for standard one-line `TextField` / `TextFormField` inputs is forbidden; specialized rich/multiline editor internals remain explicit exceptions.


> **WARNING FOR AI:** Read the latest entries to understand what features are ALREADY built and do not need to be recreated.
>
> 🚀 **FOUNDER'S VICTORY PROMPT (COPY & PASTE INTO CURSOR CHAT WHEN A FEATURE IS TESTED AND WORKS):**
> ***
> **CONTEXT:** We just successfully tested and completed a feature.
> **TASK FOR CURSOR:** > 1. Analyze our recent conversation history to understand exactly what technical logic, UI, or architectural rule we just successfully implemented.
> 2. Write a concise, highly technical 1-2 sentence bullet point summarizing the achievement (mention specific file names, hooks, or logic rules).
> 3. Add this bullet point to the top of the `@CHANGELOG.md` file under today's date (create a new date header if today's date doesn't exist yet).
> 4. DO NOT delete or modify any existing entries.
> ***

## [2026-08-17] - Project Paths content width parity [shipped]

* **`lib/features/settings/categories/category_list_view.dart`:** Project Paths list and detail bodies now use the same centered 1440px content rail and responsive 24px desktop / 20px compact gutters as Lists; removed their extra local horizontal ListView padding so card edges align.

## [2026-08-05] - Push-first multi-device sync reliability [shipped]

* **Plans/Lists durability:** create and edit mutations now use a serialized local write-ahead outbox before PocketBase POST/PATCH; revision-specific acknowledgements prevent stale responses or concurrent flushes from deleting newer mobile edits, while auth/network failures keep one coalesced replay item.
* **PocketBase realtime:** plan events merge immediately without a tag-catalog HTTP round trip; records, plans, categories, tags, and profile subscriptions are re-armed before one-shot resume catch-up, with no periodic polling.
* **Mobile lifecycle:** dirty non-recurring plan drafts flush when the app becomes inactive/paused; realtime 404 no longer disables live sync silently for 30 minutes and retries the push channel after 30 seconds.
* **Verification:** focused `live_sync_contract_test.dart`, analyzer, release web build, and Android arm64 APK build.

## [2026-07-30] - P0 Planning selected-time stability and web editor load [shipped]

* **`planning_task_edit_sheet.dart`:** [shipped] Task-title typing no longer parses or overwrites the start time selected on the Time View grid; fuzzy category matching is debounced.
* **Planning edit hot path:** [shipped] New drafts no longer serialize rich notes/checklists on every keypress; persisted draft optimistic merge + global Planning refresh is coalesced behind the existing autosave debounce.
* **New scheduled plans:** [shipped] Creation now reuses Brain collision resolution, moves only the new task to the first free slot, preserves duration, and shows one localized adjustment notice.

## [2026-07-27] - Health Connect sleep sync [implemented]

* **Android Health Connect:** Added read-only `SLEEP_SESSION` permission flow and Mi Fitness-compatible sleep import.
* **Timeline Brain:** Imported sleep is authoritative: prior activity stops at sleep start, conflicting rows inside sleep are removed, and repeat sync updates instead of duplicating. Existing record/category optimistic and offline paths remain the only PocketBase write route.
* **Unfilled time:** Added generic Timeline gap detection, persistent fill prompt, and optional notification settings independent of sleep.
* **PocketBase schema:** No migration required; sleep sessions are reconciled against existing `Sleep` / `Сон` records by interval, while user notes remain untouched.
* **Verification:** Strict architecture guard, analyzer, and three focused policy tests run in the branch check.

## [2026-07-24] - Notes: contextual rich editor tools v2 [engineering]

* **`lib/features/notes/` + `lib/data/models/note_*`:** Added backward-compatible `lifeos_notes_blocks_v2`, inline text marks, contextual `Aa`/Insert/selection tools, slash commands, lists, quote, callout, divider, code, collapsible, link-card and editable table blocks; legacy Notes migration, autosave, PocketBase schema, optimistic/offline paths, and existing library/editor shell remain compatible.
* **Verification:** strict architecture guard, analyzer, two focused Notes tests, production web release build, and real Chrome runtime capture passed; final capture is `test/fixtures/notes_v2_tools_capture.png`.

## [2026-07-23] - Structure: final repository completeness audit [engineering]

* **Phase 2G:** Final completeness audit after Phases 1–2F — 9 large Dart files reviewed (LARGE_FILE 0), 14 zero-ref candidates classified (KEEP/DEFER/tooling; none deleted), no architecture drift, no accidental tracked artifacts. Docs-only closure; ordinary repository cleanup formally complete with deferred feature scopes. Report: `docs/reports/FINAL_REPOSITORY_COMPLETENESS_AUDIT_2026-07-23.md`.

## [2026-07-23] - Structure: close Stage B drift audit [engineering]

* **Phase 2F:** Audited Roadmap Stage B (root barrels, `Archive/`, duplicate l10n). Only `lib/main.dart` + `lib/app_shell.dart` at root; `Archive/` already gone (guard enforced); l10n remains single `dictionary.dart` + `langs/` SSOT. No production Dart changes. Report: `docs/reports/STAGE_B_STRUCTURE_DRIFT_AUDIT_2026-07-23.md`.

## [2026-07-23] - CI: enforce strict architecture guard [engineering]

* **Phase 2E:** Added `.github/workflows/architecture-guard.yml` (`Architecture Guard` / `strict-structure`) for PRs to `main`; wired `scripts/audit/architecture_guard.ps1 -Strict` after checkout in `deploy.yml` and `windows-desktop-build.yml` before Flutter. No production Dart or app behavior changes.
* **Phase 2E correction:** Architecture Guard checkout uses `fetch-depth: 0`; `git diff --check` runs against the PR base…HEAD range (or `origin/main...HEAD` on `workflow_dispatch`) so committed whitespace errors are caught.
* **Phase 2E correction:** `architecture_guard.ps1` path resolution is cross-platform (no Windows-only `..\..` / `lib\…` literals); forbidden-import scans use PowerShell `Select-String` so Ubuntu Actions does not need `rg`.

## [2026-07-23] - Categories: assign code to real owners [engineering]

* **Phase 2D:** Moved category manager UI to `lib/features/settings/categories/`; reusable presentation/tree/picker/visibility to `lib/shared/categories/` with `CategoryTreeSource` / `CategoryPickerActions` wired from `main.dart`; Lists owns `category_filter_tree_field.dart`; plan/record draft helpers to `features/shared/edit_sheet/category_edit_draft.dart`. Brain `lib/data/categories/` and `CategoryRule` in models unchanged. No intentional category UX, schema, save, or `hidden_category_ids_json` changes.

## [2026-07-22] - Voice: keep command execution in Brain [engineering]

* **Phase 2C correction:** Moved `desktop_voice_record_submit.dart` to `lib/data/voice/`; desktop Flutter Voice UI to `lib/features/voice/`; parser-tied evaluator/benchmarks to Brain. Shared Voice must not import `data/voice/`. Glossary pack data stays shared; live builder + postprocess wired from `main.dart`.

## [2026-07-22] - Voice: unify ownership across platforms [engineering]

* **Phase 2C:** One Voice system — moved production Voice/STT out of `lib/core/services/`, `lib/features/shared/`, and `lib/features/profile/` into `lib/shared/voice/` (commands/recognition/routing/ui/platforms/diagnostics), Brain `lib/data/voice/`, and `lib/features/settings/voice/`. Shell keeps `shell_voice_routing`. Tray/main-window stay in `core/services/`. No intentional Voice UX, parser, preference-key, or flag-default changes.

## [2026-07-22] - Diagnostics: assign ownership to real owners [engineering]

* **Phase 2B:** Moved former `lib/core/diagnostics/` + `lib/core/performance/` into `lib/shared/diagnostics/` (runtime logs + kill switches), `lib/data/plans/diagnostics/` (plan duplicate log — Brain), and `lib/shared/voice/diagnostics/` (desktop voice pipeline). No behavior change.
* **Phase 2B correction:** `plan_duplicate_log` ownership corrected to `lib/data/plans/diagnostics/` so Brain does not import `features/`; empty `lib/features/planning/diagnostics` must stay gone.

## [2026-07-21] - Time: assign ownership to shared/feature paths [engineering]

* **`lib/shared/time/`:** Phase 2A — moved former `lib/core/time/` multi-consumer wall-clock, timezone catalog, app clock hooks, plan window/labels, and category TZ options out of `core/`; settings-only helpers → `lib/features/settings/timezone_settings.dart`. No UTC/DST/projection behavior change.
