## Tag settings three-tab layout parity (2026-11-23)
- Tag-setting tabs are plain text navigation: inactive labels muted, active text underlined, and no rectangular Material hover overlay. Style previews must keep readable labels (body text size, not micro-labels).


- The **Tags**, **Style**, and **Duration** tabs share the **same readable, centered Settings content column** as the title, back arrow, and tab bar. A full-viewport `Scaffold` or `ListView` from a tab child must never stretch controls to the desktop window edges. The header does not count as layout verification unless the tab body follows its geometry.
- The Tags tab retains its reorderable items, per-tag edit/delete and existing backend semantics. Display those items as one white, radius-matched group with row separators inside the centered column. Use neutral trash icon color until a destructive confirmation; do not scatter bright red delete controls across the window width.
- Place **New tag** adjacent to the tag list header on desktop, not as a tiny bottom-right floating control beyond the readable column. Always keep the action available for an empty tag collection; preserve the existing standalone-screen FAB where the hub is not used.
- The Style tab keeps its live previews and selection state but must use the same centered tab body frame, with selector rows never spanning the whole viewport. Duration settings continue using the canonical `AppSettingsPageBody` width. Preserve all three tabs and their current localized titles.

## Visible day range — Planning Settings geometry (2026-11-23)

- The Schedule setting with the two-thumb slider is named **«Отображаемый период дня» / “Visible day range”**: it controls which hours are *shown* on the Planning timeline, not the duration of the day or the duration of individual plans.
- The first-setting heading, subtitle, summary and RangeSlider share the **same text-column x-position** as the adjacent “Default plan times” and “Sequential plans” rows. Use a standard Settings ListTile leading clock icon and canonical 24 px row inset, not a detached, full-width left-aligned header.
- Both navigation and switch rows keep matching 24 px side gutters and consistent icon/text columns. The divider below the slider begins at the same 78 px inset as dividers between rows, not flush to the card edge.
- Full-row hover is allowed but must be **subtle neutral** (theme onSurface at approximately 5.5% in light mode); do not fill an entire row with solid mid-gray or introduce separate white icon squares on heavy-gray backgrounds.
- Preserve existing overnight times, two handles, preview, saved range and behavior. The main screen's range must not reset on UI-only changes.

## Settings secondary Back control — single line (2026-11-23)

- All secondary Settings headers reuse the approved `AppIconButton` with `AppIconButtonVariant.frosted`, circular 48 dp bounds, and a true Back arrow. Its blur/glass treatment stays clipped to the circle; do not replace it with a bare chevron, a text-labelled rectangle, or a new custom glass implementation.
- Put **one glass back arrow and the section title in a single horizontal row** with vertically aligned centers. No second breadcrumb line or visible parent label. The actual source page is retained only as the tooltip/accessibility label and Back pops to that page.
- The icon's left edge follows the shared Settings content grid. Keep the title readable in the same row and preserve existing tab navigation below the header when present.
- Ordinary nested pages reuse this same row, including mobile Categories/Paths, standalone tag management, Viktor, image viewing and the admin design lab. One route has one visible title; never wrap a full tag page in a second titled Scaffold or repeat the Notes settings title inside its body. Existing trailing actions remain available. On compact shell destinations, system Back returns to the Settings parent only while that destination is active; desktop/sidebar roots and the five main tabs do not acquire a Back arrow. Search delegates, day navigation, and editors with explicit Done/Close/Cancel keep their distinct semantics.

## Planning day-length control and desktop editors (2026-11-23)

- The **Duration of day** control is the original **two-thumb RangeSlider** on the first Planning Settings screen, inline in Schedule. Do not replace the two handles with dropdowns, separate start/end pickers, or a link to another page. Keep the displayed start/end clocks, extended-day overnight handling, and existing local persistence. The in-page variant reuses `PlanningTimelineBoundsSheet` without a nested scrolling surface.
- Desktop Planning setting detail editors (fixed-time tags, record links, untagged chip) are short, centered, content-sized dialogs. A one-toggle editor must never create an 82%-height bottom drawer or leave a mostly empty overlay. Phone layouts may use compact, touch-friendly sheets.
- Tag default durations use the same centered Settings content-width and canonical navigation-group rows, not full-viewport rows with tiny pencil icons at the far edge. The duration picker is a compact desktop dialog. The tag-settings header and tabs align to the Settings body, and the back label names the actual origin when opened from Planning.

## Planning settings: first-screen day bounds and true route label (2026-11-23)

- Day length is a primary first-screen planning setting. Show separate **Start** and **End** editable hour dropdowns inline inside the Schedule settings group. Never replace them with a single navigation row, separate sheet or slider-only editor. Persist using the existing normalized extended-hour range, including next-day hours; changes must refresh the visible Planning time grid on return.
- Keep the inline day controls inside the **same** canonical white Settings group as default plan times and sequential-plan placement. Use the shared non-hover form header slot so its dropdowns do not acquire a fake row-wide hover rectangle.
- The Planning settings header must align exactly to the Settings body content horizontal gutter and readable max-width; avoid an edge-to-edge breadcrumb with centered cards below it. The shared back affordance uses a clearly visible arrow and legible label.
- The breadcrumb parent label always names the **actual origin** of this navigation. From the Plans gear this is **Plan** (localized), and the back action returns to Plans. From main Settings navigation, default to Settings. From the default-times subview, it returns to Planning settings. Do not label the origin “Planning” when tapping Back actually opens Plan.

## Planning settings entry — canonical navigation (2026-11-23)

- Tapping the gear in the Plans view opens the same `LifeOsPlanningSettingsPage` used by the main Settings navigation. It must NOT build a separate edge-to-edge, 84%-height composite bottom sheet with day bounds, radio-style preferences and menu links all mixed together.
- Use the shared `AppSettingsBreadcrumbBar`, `AppSettingsPageBody`, `AppSettingsNavigationGroup` and `AppSettingsNavigationRow` components; preserve normal grouping, divider, hover and font rules, including desktop readable max width. The page header is not repeated in the content body.
- Keep the legacy "Без тегов" visibility/color preference accessible under Additional settings; persist the existing device-local keys without changing or resetting saved tag preferences. Reload the quick-add tag strip and Time View settings upon returning to Plans.
- Individual detail editors may remain short, bounded sheets, but there is exactly one full Planning Settings index. Keep settings navigation independent of horizontal day-swipe behavior.

## Planning toolbar edge alignment and text-only tab hover (2026-11-23)

- On desktop, Planning title, mode tabs, settings and Viktor actions share the same 1240 px maximum-width frame and 24 px content gutter as the quick-add field and tag row. The Viktor action ends at the quick-add row's right edge; no manual width subtraction or detached 150 px gap.
- Mode tabs have **no rectangular hover surface, fill or ripple**. On pointer hover, only the inactive text changes from muted grey to the normal dark foreground; active text remains underlined. The hover state is local to the label and must not rebuild the Time View/day canvas.
- Time View's existing 8 px scroll gutter and per-card horizontal padding already account for the shared right edge. Do not add a second desktop-only 24 px inset inside the timeline canvas.
- Narrow viewports keep text tabs horizontally scrollable, while actions remain full-size tap targets. Do not change category/tag data, plan times or day-swipe gesture ownership.

## Planning view toolbar (2026-11-23)

- Category / Time / Tags / Custom modes use a text-only horizontal tab row: inactive labels are visually subdued and the active label is underlined. No filled segmented-control backgrounds or duplicate mode selection UI.
- Planning settings and Viktor actions sit beside the view selector, not within the tag strip or quick-entry line; on narrow screens, tabs may scroll horizontally while the two actions stay tappable.
- Keep tag chips, quick entry, persisted view selection and content-only horizontal date swipes intact. Moving chrome must not create a second swipe owner or change the Plan/Record data flow.

## Phone Calendar day-cell spacing and outer edge (2026-11-19)

- The compact month grid remains full-bleed across all seven weekday columns. Each day number, start-time label, and event indicator has responsive horizontal breathing room **inside** its own day cell; do not reintroduce outer 20 px calendar gutters.
- Internal column and row separators remain visible, but the final Sunday column does not paint an extra vertical line against the phone's right screen edge. Wide/desktop calendar borders and spacing remain unchanged.
- The selected-day badge, civil-date order, tap to Plans, swipe, drag/drop and dock interaction must remain unaffected.

## Mobile Calendar full-width grids (2026-11-19)

- On compact phone layouts, Calendar Year/Month/Week grids and focused-week strip fill the full available horizontal viewport inside the OS safe area; no extra 20 px left/right Calendar content gutters. Each day cell owns its internal spacing.
- The text-heavy Events list retains readable horizontal margins. Desktop Calendar gutters and header/action spacing are unchanged.
- Preserve seven equal-width weekday columns, civil dates, horizontal period swipe, scroll, drag/drop, and the shell-owned bottom dock without clipping or horizontal overflow.

## Interface inline language and timezone settings (2026-11-18)

- Settings → Interface edits language directly in a searchable dropdown populated from `supportedUiLanguageCodes()`; no radio group or redundant navigation to a language page. Selection goes through the existing optimistic profile `saveSettings` path.
- Timezone supports **Automatic** (opt-in OS IANA identifier, independent of VPN/IP) or **Manual**. The current profile timezone stays the only authoritative wall-clock source; records/plans remain persisted as UTC instants.
- Checked timezone chips determine exactly which manual zones appear in the header quick switcher. Auto is always offered separately in that switcher. Checked (favorite) and active timezone are separate states. These UX preferences are device-local, keyed by signed-in profile; changes to profile timezone continue through the existing Brain API.
- Resolve/reconcile OS zone only on user action, after initial first frame, or on app resume; no polling, startup blocking, network-based location, or loss of optimistic record/plan updates. Manual mode must never be changed automatically.

## P0 canonical navigation and non-overlap law (2026-11-16)

- Every mobile destination—including Settings, Timeline, Planning, Calendar, Lists and More—uses one shared `ShellCompactBottomNav`; creating or styling a second primary menu in a feature is forbidden, even if a requested design differs.
- Top/bottom translucent fade and blur must use the single `AppGlassEdgeFade` implementation. The glass has no hit target; menus and page actions must remain tappable and visually distinct.
- The shell uses `Scaffold.extendBody: true` so scrollable content paints under the floating translucent capsule on all mobile tabs. One shell-owned, noninteractive `AppGlassEdgeFade(bottom)` feathers the content behind the dock; there must be no full-width opaque plate. Navigation button hit targets remain above the painted content. Scrollable screens provide enough end clearance so the last item can be fully reached above the dock.
- The invariant is enforced by `scripts/audit/canonical_navigation_law.py` in Architecture Guard AND APK publishing, plus widget geometry tests in `test/shell_form_factor_test.dart`. A compilation success alone does not waive it.

## Viktor — actionable chat responses and auto-scheduled chores (2026-11-17)

- A direct request "Перенеси вчерашние невыполненные планы на сегодня" must bypass the LLM and resolve actual source/destination days via the signed-in Brain, then show one checked preview, require confirmation, and apply one atomic bulk transaction. An explicit day transfer is allowed for an individually selected source plan with a default category clock; no unrelated destination meeting may move. Recurrences and unsynced rows still fail closed.
- A scheduling or mixed daily-log command cannot be satisfied by model prose giving manual workarounds, repeated options or fictional import tools. Without valid actions, attempt one bounded tool repair/real Record read; if still blocked, show ONE factual sentence under 180 characters and do not claim any writes.
- `create_plans_batch` allows chronological auto-placement when `start_time` was not supplied; preserve saved commitments and each specified duration. Only the final plan may use `fill_remaining:true`, filling the remaining contiguous FREE interval to the next scheduled commitment or 23:59. Concrete UTC slots are shown before approval and rechecked after, and stale auto-starts fail closed. Never treat past recorded activities as future plans; mixed Record + Plan transactions are still not atomically interchangeable.

## Viktor — atomic multi-plan create and yesterday carry-forward (2026-11-17)

- An explicit request to create several timed plans in LIFE OS must use one `create_plans_batch` operation (2–12 items), not repeated independent `create_plan` writes and not a read-only itinerary disclaimer. The Brain checks existing plans, same-day duplicates, timezone and all proposal collisions before one consent dialog. The PocketBase endpoint atomically checks user ownership, category ownership, stored conflicts and retry-stable IDs; a successful HTTP acknowledgement requires independent read-back.
- A hypothetical itinerary without a request to save remains a draft. Past completed Timeline activities are Records, never created as future Plans. Mixed Record/Plan operations must not silently execute partially; unsupported compound requests must explain which part cannot be committed together.
- A request to move yesterday's unfinished plans to today with **no specified hour** is valid: `bulk_replan` defaults to a first-fit search of actual destination free slots, not before the current time when the destination is today. Existing scheduled plans (including fixed category blocks) remain untouched. Explicit user-specified start times remain strict, with no silent displacement.
- Carry-forward retains each moved plan's original duration, relative order, completion status, original commitment date and postponed flag. Completed source plans remain unchanged. Recurring, unsynced, untimed-with-unknown-duration and pinned source tasks fail closed with the concrete reason. Do not fabricate a partial move or extend the day past midnight.
- After a final failed schedule validation, Viktor must state the actual failure and whether anything was written. Never loop through generic "which option do you choose" menus. Keep optimistic UI, profile timezone, active streams and hot paths unaffected.

## Viktor — adjacent Timeline record duration changes (2026-11-14)

- A command such as "Сократи запись Обед до 30 минут и продли следующую Этника сайт" always refers to existing Timeline **records**, not plans. Viktor must obtain real record IDs and UTC boundaries with `read_day_records` before proposing the exact two-record edit.
- `resize_adjacent_records` shortens the completed first record from its actual start to the requested duration, shifts the immediately next record's start to that new boundary, and preserves the next record's end (or running state), title, category and all unrelated rows. The user sees original and new wall-clock boundaries and explicitly approves.
- The server requires the authenticated owner, unaltered original titles/statuses/timestamps/revisions, real chronological adjacency and no overlap with any other owned primary Record. Both changes commit in one PocketBase transaction; any validation or save failure commits neither. The app re-reads saved records before announcing success; a network timeout is reported as uncertain, never automatically retried.
- No provider status such as "Сейчас проверю" may complete a user-requested Record mutation without actions. At most one bounded repair attempt is allowed, and a failed proposal ends with a clear no-write result. Never substitute creating new Records or editing Plans.
- P0 performance law remains: no preload, polling, startup work or global UI change; all reads occur only on explicit Viktor commands.

## Calendar visual minimalism (2026-11-10)

- Month-view days must share one uniform, unfilled canvas. Do **not** shade weekends or adjacent-month cells gray; distinguish neighboring months only with date-label contrast. Use subtle design-system outline tokens for cell separation, with no blanket tinted backgrounds.
- Retain correct Monday-first civil dates and opening the selected day in Plans instead of creating a new plan.

## Calendar month/week navigation and civil dates (2026-11-09)

- Calendar month and week cells use **civil-day arithmetic** (year/month/day constructors), never `DateTime.add(Duration(days: ...))` for day indexing, week shifts, or month-grid bounds. This prevents duplicate/misplaced days on DST changes such as New York's 2026-11-01 rollback.
- The month grid is Monday-first, shows each calendar date once, and uses visible day boundaries, readable event labels, and an unclipped `+N more` overflow label. Category colors continue to identify tasks.
- **Click/tap a day** in month, week, or year calendar -> open **Plans** on that selected date. Never create a plan implicitly. Clicking an existing task opens the task editor; explicit Add actions may create a new plan. Horizontal calendar paging remains in Calendar.
- Calendar-to-Plans navigation updates the existing shared shell selected date and tab index without changing PocketBase schemas, record/plan mutation paths, or optimistic UI.

## Viktor duration overflow — conversational decisions (2026-11-09)

- A scheduling overflow is not a terminal technical error. Victor must identify the exact date, plan and requested duration, explicitly state that no rows were saved and that fixed/recurring events stay anchored, then offer meaningful alternatives.
- Option "show feasible subset" computes a new preview where only duration expansions that cause overflow are dropped. Duration reductions that free capacity must never be removed just to make an algorithm succeed. This option never applies writes until the user approves the new grouped review.
- Other choices (moving flexible work to another day, changing individual durations, or freeing earlier time) are suggestions requiring separate user instructions; never imply they were performed.
- The preview explicitly lists which requested tag-duration changes were omitted. Before atomic commit, re-read day plans, tags and fixed-tag settings, recompute the same alternative and require identical results. Every protected plan remains unchanged.
- If no subset fits, explain that no safe partial change was available; do not present a success or perform a partial write.

## Viktor — fixed-time meeting and recurring schedule anchors (2026-11-09)

- The same user's Time View fixed-time tag selections also define protected anchors on the current device; changes to those selections invalidate the preview snapshot before committing.
- User command to restore today's and tomorrow's plan durations from tag settings must NOT shift a fixed-time meeting, recurring occurrence, completed or unsynced plan. Both start and end stay exactly as stored.
- Recalculate flexible plan durations against canonical tag defaults, keeping each task's original relative order and placing them into the next free interval before or after protected anchors as space permits. Never patch protected tasks or recurring series.
- For insufficient same-day space, identify the specific task and date rather than modifying fixed commitments, moving work to another day silently, or partially saving.
- Review all resulting flexible changes together and apply only after consent, with fresh snapshot verification and an atomic server transaction.
- This rule governs the explicit tag-duration workflow; generic user-driven edits retain their own contracts.

## Live Onest web ink correction for the *whole* editor (2026-11-09)

- The deployed Timeline screenshot at DPR 1.5 reveals a 44 logical px (66 physical px) capsule centered at about physical y165, while native hint glyph ink centers about y169. The native `InputDecorator` is therefore optically low even when the editor is geometrically centered.
- Preserve **one TextField paint path** for hint and typed glyphs. Apply the measured **−4 physical px / −8⁄3 logical px** web-only correction to the **entire** native single-line editor: hint, typed text, selection and caret move together. Do not restore a separate overlay or apply a typed-only translation.
- Browser widget tests using substitute fonts verify exact hint/typed glyph parity; they do not prove absolute Onest ink centering. Do not claim visual acceptance without viewing a fresh deployed Onest screenshot. Preserve the 44px capsule, complete tap hit surface, native alignment, and tab-reentry focus behavior.

## One rendering baseline for placeholder and typed input (2026-11-09)

- Supersedes the separate-overlay/offset approach below: canonical single-line `AppTextField` must use **one native TextField/EditableText line** to render both placeholder and typed glyphs. No visually painted `Text` overlay for hint, and no web-only `Transform.translate` applied to typed text/caret.
- Identical placeholder and typed strings must keep the same ink center (within one device pixel at DPR 1.5); both remain centered in the 44px capsule. Check Timeline quick entry and Settings search, Latin and Cyrillic strings.
- Preserve the full-surface focus target, text selection, caret, draft preservation across tab switches, accessibility, responsive typing and Android/Windows behavior.


## Viktor bulk-duration confirmation and revision safety (2026-11-09)

- A 30+ plan preview must be readable without line-wrapped prose: a bounded scroll region grouped by wall day, one title and before/after time per change, explicit duration delta or shift-only label. Dialog header, summary, cancel and confirm controls remain visible on desktop and narrow screens.
- The client must carry PocketBase's top-level `updated` revision to each projected plan; absence of a revision from old cached projections is recovered only from an authenticated row re-read that verifies unchanged title, tag IDs, completion, and exact time anchors. Never omit revision checking to make a bulk write succeed.
- Approval is followed by a fresh day/tag preview, server-owned atomic transaction and independent readback. Any mismatch rejects the entire operation. Do not claim a save based on preview alone.


## Quick-entry visible glyph centering (2026-11-09)

- Typed text and placeholder glyphs must be optically centered within the entire field, not merely centered as an `EditableText` or `InputDecorator` box. For live Flutter Web with bundled Onest at DPR 1.5, target <=1.5 logical px ink displacement. The Chrome widget-test fallback-font check uses <=1.5 logical px and does **not** replace live screenshot acceptance. Native fonts retain their independently validated baseline.
- Correct the web typed-text/caret glyph position without moving the already-centered hint or changing the 44 px full-surface click target, shared FocusNode ownership or draft preservation across Timeline tab/day transitions.

## Viktor tag-duration commands and safe model fallback (2026-11-09)

- An explicit imperative to correct today's and tomorrow's plan durations from saved tag defaults uses an application-owned deterministic read/preview/confirm path, not a speculative model-generated write.
- Only current owned persisted flexible, incomplete, non-recurring scheduled plans with a uniquely resolved tag default may receive a duration change. Completed/fixed/recurring items must not be moved by the cascade.
- Fetch both profile-wall days and current plan-tag defaults before preview; re-read and compare them after approval. Apply eligible patches in one existing server transaction and independently verify the saved timestamps. If preview, ownership or collision checks fail, do not partially write.
- If an AI response repeats continue:true without a read action, end safely without inventing a read or mutation. Genuine provider content-filter refusals remain non-retryable; no automatic safety-filter bypass.

## Timeline quick-entry responsiveness (2026-11-09)

- The entire painted quick-entry input surface must focus the editor on one click, including the upper/lower padding. A narrow internal EditableText hitbox must not leave dead zones.
- Only the active, visible Timeline day may attach the shell-owned quick-entry FocusNode. Inactive neighboring PageView days and hidden shell tabs must not capture keyboard focus or receive text-entry taps.
- A partially typed draft survives day or shell-tab navigation. When returning to Timeline after leaving with its editor focused, restore focus after the active field is mounted; otherwise never steal focus from another control.
- Keep keyboard/tap feedback immediate (about 100 ms). Do not introduce navigation-time async reads, expensive preloads, or PocketBase waits.

## Cloud sleep synchronization (2026-11-07)

- Android, iOS and Web expose the same server-owned Xiaomi Cloud/Mi Fitness sleep connection in Settings → Health and sleep. Health Connect is not required to connect this source.
- An unconnected account must show **Connect Xiaomi**, not a misleading enabled toggle. Connecting shows the external authorization step; only a configured account exposes the automatic sync toggle and a **Synchronize now** action.
- The settings page shows the actual server-reported last check, sessions found/imported, and recoverable error/no-data states. A successful connection or enabled toggle is not evidence that the last completed night was imported.
- Completed sleep is stored in owner-scoped PocketBase Timeline records. Keep the existing background ingestion and Timeline reactivity; do not block app startup or record gestures on external sleep providers.
- Disconnect asks for confirmation and must not delete existing sleep records. Preserve external-authorization reopen on app resume and use existing auth/session failure handling.

## Consistent Profile and menu chrome (refined 2026-11-05)

- Preserve Onest, shared routing and data flows. All light-theme main pages share the single `AppColors.appBackground` neutral canvas `#F7F7F7`. The sidebar stays visually separate, `#F4F4F4`; Menu cards are white and borderless.
- Each menu row is an independent full-width hover target at least 74 px high, with 24 px card-edge icon clearance. Hover uses the global neutral token `AppNeutralTones.gray200` without animated transitions or nested hover hit targets. Dividers dissolve immediately into the adjacent row's hover color.
- Menu owns the entire scroll viewport so the scrollbar stays at the far-right page edge while the contents remain centered in the same readable column.
- **Only desktop Timeline and Plans** share that maximum column width. All other app destinations retain existing widths. Preserve date swipes, card drag/resize, timers and local-first interactions.
- LIFE OS branding remains only once in the persistent top header.

## Persistent desktop navigation across People and Menu (2026-11-05)

- On desktop, global shell sidebar and header stay mounted and unchanged when switching Timeline, Planning, Calendar, Lists, Categories, Paths, People, Profile, or Menu.
- People and contact sources are shell-owned destinations rather than full-screen Navigator pushes. People has title/refresh controls in the desktop content area and Back to Menu on phone/tablet.
- Menu changes the main content only, not global chrome. Its category list uses the existing centered settings layout. The desktop global header is not hidden for Menu.
- An inactive People or Menu page cannot intercept system Back; People database and sync behavior remain unchanged.

## Menu and settings navigation (2026-11-05)

- The shell is the **only** primary navigation owner. On desktop it owns the persistent sidebar; Menu never creates a parallel rail. On mobile, Menu may surface shortcuts for destinations not present in the bottom tab bar.
- Menu is the **single settings index and search**. Each top-level category opens a detail list using one interaction pattern, and a matching result opens its existing feature-owned destination. Profile is an **account destination**, not another settings index with competing desktop tabs.
- Settings rows with different intent must route to the specific existing section (notifications vs morning routine, appearance vs language/time) rather than silently combining several destinations under a generic page.
- Desktop Menu and leaf settings pages use the shared `AppSettingsPageBody` readable content width, `AppSettingsNavigationGroup` and canonical section/card patterns. Preserve keyboard/Back handling, scroll position semantics, RU/EN wording and accessibility.
- This is navigation/presentation work only. Existing setting ownership, local-first behavior, account/session security, PocketBase schema, offline queues, and Timeline/Planning responsiveness remain unchanged.

# UX Contract
## Viktor conversations, dates and context (2026-10-28)

- The app must preserve exactly when each user/assistant turn was sent, including UTC instant and the profile day/timezone at submission. Older legacy turns retain their known PocketBase server-created instant, but must **not** be assigned a fabricated historical profile date/zone.
- The model receives only the active conversation's bounded chronological history. In a previous message, "сегодня" means the original message day; in a new message it means the live profile day. Repeat actions must never silently reinterpret an earlier date.
- A collapsible conversation panel on desktop and drawer on mobile supports a legacy all-purpose main chat plus separate task conversations. Topic separation is conservative: explicit new topics and clearly unrelated independent actions split, while pronoun follow-ups remain in the same dialogue.
- Chat titles and timestamps are owner-scoped PocketBase data; the encrypted offline queue retains turn-to-thread attribution and old queued rows default to the existing main thread. Conversation history is not a replacement for separate project memory.
- Changing chats must not leak previous topics or private tool observations into the model context. Existing owner-scoped Brain validation and write confirmation still govern all mutations.


## Viktor composable Records tools (2026-10-28)

- Prefer general `read_day_records {wall_day}` and `create_completed_records {wall_day,records:[{title,start_utc,end_utc}]}` over per-phrase bespoke actions. Natural-language intent may compose multiple owner-scoped reads before one explicitly approved write.
- The model never gets raw PocketBase write access: Brain validates UTC time, profile day, overlaps, duplicates, ownership and changed state. All proposed completed records require a reviewed preview before any write.
- One tool call may read owned Records alongside other read-only tools. Reads and writes are separate steps; never perform a multi-row mutation before approval.
- If the user gave insufficient timestamps, the assistant must inspect existing Records first, then ask for missing constraints or show explicit estimated times. No fabricated time certainty or silent conversions of Records to Plans.
- The older anchor-specific completed-record operation stays temporarily for backwards compatibility; migrate it to the generic path only after verified real-device acceptance tests. Atomic timed Multi-Plan creation is implemented as a distinct capability; cross-domain Record/Plan atomic transactions remain separate work.


## Viktor completed Timeline records (2026-10-28)

- Past activities called **записи** must be created in Timeline Records, never silently converted into future Planning cards.
- An explicit follow-up 'Добавь эти записи тоже' following 'между [record A] и [record B] сегодня была [list]' resolves the prior user statement and uses the actual existing owner-scoped record timestamps as anchors.
- Proposed past intervals are estimates, visible in the profile wall clock; the agent must request confirmation before writing. Never invent or silently overwrite an existing interval, and never start a live timer for past events.
- Keep completed intervals within the two anchors and reject collisions or insufficient gaps; partial writes are reported precisely and repeated calls must avoid exact duplicates.
- An extraneous profile timezone on a date-only Plan request must not cause refusal: normalize it out after validation. Timed plans still require an explicit valid start and duration.
- All writes go through Brain's optimistic local cache and durable PocketBase outboxes; do not claim remote sync before confirmed.


## Instant multi-device sync (2026-10-26)

- Local writes must render optimistically; successful PocketBase realtime messages must update other active devices without navigation or polling.
- When a REST full-list fetch overlaps an SSE event, the event is newer and must not be overwritten by the late REST response. Replay queued create/update/delete deltas after the snapshot for both Plans and Records.
- After an SSE disconnect and reconnection, reconcile authoritative state; if an older foreground refresh is already in progress, run a fresh pull afterward. New gaps during recovery must result in a subsequent catch-up, with bounded retry on failure.
- On every full-client foreground sync (Android and Web), Plans reads and visible publication must not wait for Timeline history. A late/retried Plans subscription closes its own missed-event gap with an owner-scoped authoritative read, even if Records stayed connected. HTTP cooldown defers and re-arms a bounded retry; no periodic polling or forced history scan for a plan event.
- Offline/network outage prevents literal instantaneous remote delivery; preserve durable outboxes and show sync status, recover promptly on network restoration. Never claim a remote write is synchronized until the server acknowledges it. Native startup counts the authenticated owner’s durable queues as soon as the local projection is restored, independently of server auth/reads. A real network-interface transition (including VPN appearance or return from no network) arms one owner-scoped incoming catch-up even with an empty outbox. Duplicate/reordered notifications do not trigger another pull; confirmed HTTP throttles and session rejection remain authoritative.


## Viktor voice latency and feedback (2026-10-26)

- After stopping a recording, display upload and recognition progress with elapsed seconds. Never leave the chat in an unbounded 'Распознаю' state: the Yandex SpeechKit path has a strict 45-second wall-time budget, including upload and status polling.
- Poll earlier for short requests while avoiding concurrent status calls. Do not report a successful command before recognized speech has been dispatched and the Brain confirms its action.
- A timeout must leave existing plans untouched, surface a recoverable error and permit voice retry; benchmark real-provider latency separately from speech quality.


## Viktor standalone plan creation and dialogue (2026-10-24)

- Independent create commands do not inherit old unsaved itinerary drafts just because the user says 'добавь'. Only an explicit revision of that draft is treated as such.
- Relative days are anchored to the profile's current wall date; do not use the open calendar tab. Two weeks after October 24, 2026 means November 7, 2026.
- A date-only plan is valid without guessed time or duration. Timed plans still require both start and duration. Simple unambiguous commands can go straight to validated Brain tools, without provider retry loops.
- Real clock projections and chronological dialogue turns are passed to the model; a successful save is reported only after Brain acceptance and sync status.
- No PocketBase schema change; optimistic UI, owner isolation, collision rules and existing write safeguards remain mandatory.


This document defines how Life OS behaves when people interact with it. It is the behavioral source of truth that sits beside `ARCHITECTURE.md`; app code and feature screens must follow it before adding new UI patterns.

## Viktor contextual timezones (2026-10-24)

- NEVER assume Moscow (or any city) is the default for all users. An ordinary daily schedule without an explicit location/timezone uses the user's persisted `preferredTimeZone` profile IANA zone (a user in Perm can set `Asia/Yekaterinburg`).
- Distinguish **home/profile timezone**, **device OS timezone** (a travel hint only, not proof of residence or GPS), **per-event location/timezone**, and **the explicit clock convention of a particular dialogue/draft**. A specifically stated zone affects the appropriate event or draft without overwriting profile.
- A place merely mentioned in dialogue is not automatically the user's residence. Do not infer home by IP; do not request precise GPS without permission. Future home-city and consent-based precise location preferences require dedicated UI/storage, not silent guessing.
- Parse explicit user-provided IANA identifiers and common Russian-language clock phrases (including Perm) while leaving unqualified city mentions for semantic event-location reasoning. For destinations with uncertain timezone, make an explicit assumption or ask only if material.
- Check all saved plan instants in the resolved schedule's timezone without changing the stored UTC records. Tests verify a Perm profile never receives Moscow time merely because the device uses Moscow.

## Viktor saved-plan clock projection (2026-10-23)

- When the user explicitly selects a chat schedule timezone different from their profile's persistent timezone, calculate saved plan wall-clock labels from each stored `startUtcInstant` using the IANA timezone database. Fetch adjacent profile-wall days so plans crossing midnight are not omitted from the requested Moscow day. Never change stored UTC instants or account timezone.
- Provide the model only the correctly reprojected day and following-day plan clocks, with `existing_plan_clock_timezone` indicating the projection zone. Missing UTC instants must be disclosed as uncertain rather than assigning a false local time.
- Regression: a saved plan whose UTC start is 2026-10-24T17:00:00Z is 20:00 Moscow and 13:00 New York; a 2026-10-24T22:30:00Z start belongs to October 25 in Moscow.

## Viktor itinerary completeness, date and zone (2026-10-23)

- For a natural-language itinerary, read the user's **specified calendar date** rather than assuming the currently opened calendar tab; draft revisions inherit that date, not the date of after-midnight sleep.
- Model context may pin the original multi-step user request, the latest detailed assistant timetable and a user-authored timezone correction. Preserve their longer text rather than trimming complete schedules at 1000/1200 characters.
- The *last positive user instruction* about local clock time determines schedule timezone for the current dialogue, overriding profile timezone without changing profile settings. A complaint saying "Why New York?" is not a positive New York timezone selection. Saved plans projected in profile timezone must be distinguished from requested schedule clocks.
- An unapproved draft revision is **read-only** and must contain a complete chronological timetable, including original errands, named locations, transport, fixed meetings, buffers and next-day sleep. Do not enter a read-tool continuation loop for such edits.
- Reject mismatched timezone labels or incomplete draft results with one bounded repair attempt; if the provider cannot produce a correct draft, display a truthful failure and do not write plans. Never bypass a provider content filter.

## Viktor draft-edit and failure presentation (2026-10-23)

- Unapproved itinerary corrections (including changed wake-up time) must yield a completed revised draft, never `bulk_replan` or other database changes; reject mutation/action-only and incomplete replies, with a single bounded repair attempt.
- Put retry actions inside the affected failed chat bubble instead of floating above the input. Explain model/provider failures without raw validator exceptions or internal tool names.
- Preserve transparent provider content-filter errors; do not claim completion or silently bypass filters.

## Viktor send control optical inset (2026-10-23)

- The Send control has a **42 logical px painted circular disc** inside a **48px accessible hit target**. Never decorate the touch target itself: it creates an oversized circle that collides with capsule edges at 100% and zoomed web scales.
- In the idle single-row composer, use a **10px optical margin** from the painted circle to the capsule's right, top, and bottom edges, with tolerance of 2px. The input and microphone remain vertically centered. No globally changed button dimensions.
- Regression tests must measure the painted disc and hit target as distinct objects at 320/390/768/1440px, and compare physical disc edge gaps rather than only a Tooltip or IconButton layout rect.

## Viktor dialogue completion and chat-grid alignment (2026-10-23)

- One canonical content-column width of **840 logical px** for chat rows and the input area. Both use identical 16px edge insets; the send circle has a **10px visible right inset** within the input capsule, is vertically centered and remains visible in idle and active states. The messages' scroll viewport and thin auto-hidden scrollbar still span the full window.
- An explicit timezone correction to an earlier **uncommitted draft** must produce the full revised draft, not another promise to fetch plans. Preserve user-stated wall clock times and change a demonstrably incorrect source timezone label without fabricating saved changes or silently converting hours.
- An assistant reply that only promises future work (e.g. "Сейчас проверю") is incomplete for an itinerary. Attempt at most one bounded model repair, then report failure rather than enter a dialogue loop. Preserve the last substantive assistant timetable as part of bounded model history when repetitive nonanswers would otherwise evict it.
- Regression tests cover 24/25 October 2026 Moscow follow-up, multiple repeated no-op promises, actual light/dark composer visual contract, narrow/mobile widths, shared column geometry, and send inset.

## Viktor composer visual parity with chat column (2026-10-23)

- The idle Viktor composer has the **same horizontal alignment and usable width** as the centered 760px conversation content column (16px content gutters); no narrower fixed 660px capsule. Keep a single rounded elevated surface with light/dark-appropriate fill, a visible soft shadow, a subtle border, and no nested TextField rectangle.
- The one-line editor, microphone, and send control share a vertically centered baseline. The send control is a high-contrast circular action when enabled and a visibly filled neutral circle when disabled. The input text is >=16px and remains centered at rest.
- Preserve keyboard shortcuts, voice behavior, eight-line auto-grow and the full-window edge scrollbar. Widget tests must assert width, elevation, surface fill, baseline and circular send shape at 320, 390, 768 and 1440 logical px.

## Viktor chat surface and scroll visual parity (2026-10-23)

- Viktor's chat composer explicitly disables the app-level filled InputDecoration, including on focused, disabled, and desktop states; the input has no contrasting rectangular patch inside the single rounded composer surface. Do not rely on inherited `InputDecorationTheme` defaults.
- The **messages ListView spans the full screen width**; center the 760px conversation content within each item, not around the ListView. Put its thin, auto-hidden (3px) scrollbar at the far right edge of the window, never against the message column. Disable automatic Flutter desktop scrollbars **within Viktor only** to avoid duplicates. Keep wheel, touchpad, keyboard, touch scrolling, selection and caret visibility functional.
- Regress against a deliberately white, filled global input theme on Windows-like layouts and verify that the chat viewport and explicit scrollbar occupy the full window width, with no constantly visible scrollbar track.

## Viktor compact chat composer (2026-10-23)

- An empty Viktor message composer is a **single centered rounded row** containing text input, microphone and send controls. No permanently stacked editor plus a second toolbar or nested rectangular input fill; the empty composer should remain under 80 logical px tall at standard viewport sizes.
- On wide screens, composer width caps at 660 logical px while the conversation body may be wider. On narrow phones all buttons and input remain on-screen without overflow. Long drafts grow to eight text lines, then scroll inside the editor, with mic/send aligned to the bottom.
- Desktop hardware Enter sends and Shift+Enter inserts a newline; the software keyboard uses a newline key and the explicit send button. Empty drafts cannot send; existing voice recognition, chat state, and action confirmation are unchanged.

## P0 web startup must never block on external services (2026-10-22)

- Flutter must render its initial frame without awaiting Google OAuth scripts, a PocketBase health probe, an auth-refresh round trip, or unnecessary secure-storage writes.
- The web build must bundle CanvasKit and validate its local JavaScript/WASM files. Runtime rendering must not require access to `www.gstatic.com` or other Google CDNs.
- A valid user-scoped cached profile and category/planning snapshots open first, while server verification, realtime bridges and synchronization run after the shell; a revoked session must still close on confirmed server rejection.
- A stalled Dart profile/data restore must show a recoverable, data-preserving screen within 8 seconds rather than an indefinite spinner. If the Flutter entrypoint fails to mount within 12 seconds, HTML presents retry and removes that panel when Flutter becomes available.
- Browser cache data is never cleared automatically on reload. Build assets remain revisioned; test ordinary reload, restricted Google networks, offline cached startup and delayed PocketBase independently.
- The deployment pipeline rejects synchronous Google API scripts, pre-frame network/auth checks on web, CDN-only CanvasKit, and removal of recovery affordances. An inaccessible hosting origin itself still requires hosting/network mitigation.

## Viktor status-filtered bulk proposal robustness (2026-10-22)

- A single bulk schedule mutation owns the fresh source and target-day reads; any attached `list_day_plans` proposal actions are redundant and are removed before preview, even if the model examined another day. Other mutation actions must remain intact and must never be applied as part of the bulk operation.
- Only explicit, unambiguous clock notations may be normalized to HH:mm (including morning phrasing and optional New York annotation); unsafe or ambiguous times must remain rejected. Do not guess a time from unrelated context.
- All bulk changes require preview, user consent, fresh-state revalidation and conflict/protected-plan safeguards.

## Viktor bulk clock and read-only observation normalization (2026-10-22)

- Explicit speech/model clocks for `bulk_replan` are normalized only when unambiguous (`9:00`, `9 утра`, `09:00 NY`). An omitted clock for a **move** means consent-gated placement in available destination slots after now for today; malformed/contradictory explicit clocks still fail. Do not fabricate an hour.
- A validated batch with exactly one `bulk_replan` plus `list_day_plans` reads restricted to the operation's source/target dates is semantically one bulk operation because the Brain reloads those dates itself. Do not drop unrelated reads or a second mutation. Multi-operation `bulk_replan.operations` inside ONE action remains supported and consent-gated.
- Recompute and verify target-day collisions and protected category rules; show the full preview; require explicit confirmation before saving. A model's narrative never authorizes a write.
- A dictated explicit cancellation at the end of a request overrides preceding move instructions; report no changes and do not call the model.

## Viktor read-to-write handoff (2026-10-22)

- Treat a model's `continue:true` as an instruction for **read-only observations only**. If a validated mutation is already proposed, skip the read loop and proceed through the ordinary Brain fresh-state preview, explicit bulk confirmation and conflict checks. Never execute a mutation as a read operation or silently drop a write because the model set `continue:true`.
- `bulk_replan` uses Brain-owned fresh source/destination data; do not require `list_day_plans` before a status-filtered bulk mutation. Keep source/target day, completion status, requested IANA timezone and existing task durations grounded in the user's intent.
- A duplicate read is an acceptable final response to a genuine read-only query; for a mutation request, say that no change was proposed or applied rather than presenting a read result as a successful edit.
- `continue:true` with zero actions permits one bounded proposal repair, not a new user-facing failure or unlimited AI retry.
- Regression coverage must exercise both `continue:true` + list/read (continue) and `continue:true` + validated mutation (final preview), including a status-filtered previous-day-to-today move. Actual user data is never mutated by a smoke test.

## Viktor bulk status and SpeechKit route diagnostics (2026-10-22)

- Model-emitted completion synonyms may normalize to exactly `complete`, `incomplete`, or `all` only when unequivocal. Ambiguous status remains a validation error; Brain previews the affected owned rows and retains confirmation and no-duplicate/no-conflict guards.
- Voice transport must report its real HTTP status and whether submit or poll failed when a proxy or PocketBase returns JSON without `error`. Do not confuse generic server failures with SpeechKit provider decisions or expose upstream body, transcript or keys.
- Production server deploy must smoke-test both unauthenticated Yandex start and poll endpoints for HTTP 401; no synthetic hook tests or server startup smoke alone prove authenticated audio works.
- PocketBase JS route callbacks run in isolated contexts. Any shared Yandex SpeechKit auth/stream-frame helper must load through `require(`\${__hooks}/...`)` **inside** its callback. Tests must execute route functions in separate VM contexts rather than sharing script-global declarations.

## Viktor read observations and streaming speech response (2026-10-21)

- Read-only queries (e.g. "Покажи мой план AGE Solutions – ADD SIN на пятницу") must return the Brain-verified first list-day result directly, with an exact-title match when available. A repeated model request for the same tool and parameters is not a user-facing error: reuse the previously validated observation instead of throwing or repeatedly invoking the model.
- Requests that also mutate state must continue the normal bounded read / proposal / fresh-preview / apply workflow. Never skip conflict checks for writes.
- SpeechKit REST v3 `GetRecognition` produces **adjacent JSON frames even when no newline separates them**. Decode bounded complete JSON frames, preserving quoted strings and nested objects. Prefer `finalRefinement` when present and deduplicate by final index; reject malformed frames safely without exposing raw model/provider speech, keys or audio.
- Distinguish provider errors without structured error codes from microphone/capture errors. No claims about the user's actual microphone or cloud account are warranted until real authenticated validation.

## Viktor plan idempotency, timezone and SpeechKit v3 voice (2026-10-21)

- Prior to evaluating any ordinary or priority `create_plan` collision, look up plans on the intended **profile-wall** calendar day. If a saved or pending same-day plan has the same normalized meaningful title, report that it already exists; never create a duplicate or reject it because a different plan occupies the requested slot. Check again before any write.
- Explicit user clock zones such as NY/New York use the canonical catalog `America/New_York` and DST-aware conversion to the profile-wall planner clock. Omitted zones use the profile timezone. Never treat a named NY time as the device or profile's local clock automatically.
- For genuinely new plans, retain strict interval collision checks. On conflict, include both requested profile-wall interval and existing plan's profile-wall interval, not only the conflicting title.
- SpeechKit REST v3 results can include `final.alternatives` and separate `finalRefinement.normalizedText.alternatives`. Use the refined text for a matching `finalIndex`, never duplicate the same utterance. Dictation supports mixed RU/EN titles independently of UI locale.
- Voice failure text distinguishes microphone/capture from recognition/server errors. No original provider exception text, audio or credentials should be exposed in UI or log.
- Regression tests must cover an already existing AGE Solutions call even when FALCON has an overlapping interval, NY 12:00 DST conversion, provider streaming refinements, and capture-vs-provider failure categories.

## Viktor category parity and plan-create receipt (2026-10-21)

- Viktor `create_plan` and priority insertion must use the **same title/keyword matcher** `DatabaseService.identifyCategory` that Planning's ordinary quick-add uses. Do not assign a default category first or introduce hard-coded RCC/product-specific mappings. Prefer the deepest active matched category; fall back to a validated configured category only when no valid match exists.
- The preview for agent plan creation must show the validated date, time, duration and resolved category; the model's freeform prose is not an authoritative saved-state assertion. For mutation replies, show actual tool preview and receipt, not an unverified model statement about duration or success.
- `addPlanningTask` returns true for a synchronously acknowledged PocketBase POST **or** a locally queued create. The agent must use the Brain's status-aware create receipt and explicitly distinguish `confirmed` from `pendingSync`. A queued plan must not be reported as remotely persisted. Tell the user not to repeat it, to avoid duplicates.

## Viktor provider refusal handling and compact agent tools (2026-10-21)

- Separate the Yandex `finish_reason: content_filter` upstream-content-filter signal from a nonempty `message.refusal` model refusal. Do not retry either refusal or bypass them with modified prompts. Return only a fixed reason code, never provider response text or confidential data.
- For Yandex, use a short, model-specific formulation of the **same** approved tool catalog, rather than the older lengthy and repetitive general-agent instructions. This changes prompting only; permitted operations, date semantics, model independence, Brain authorization, freshness and confirmation are unchanged.
- A refusal in a benign user scenario is a provider outcome unless an actual authenticated test demonstrates an application parsing error. The frontend should show which of the two independent refusal mechanisms occurred rather than misleadingly treating them as identical.

## Viktor provider response recovery (2026-10-21)

- Provider-success HTTP 200 does not guarantee a usable proposal. The PocketBase provider adapter classifies missing choices/messages, refusal, length-truncated completions, empty content, invalid JSON and invalid action-envelope shape without logging user context, model text or credentials.
- For YandexGPT only, a malformed proposed response (except refusal) triggers **at most one** retry using `response_format: json_object` rather than `json_schema`. Both requests are proposal-only; no Brain mutation occurs before validated client-side action execution. Keep the complete provider time budget below the Flutter HTTP timeout.
- Decode strict JSON, an optional whole-response Markdown code fence, a JSON-string-wrapped JSON object and provider text-content arrays. Never attempt fuzzy JSON extraction from arbitrary natural language; never turn a refusal or truncated output into a write.
- On failure, return a short allowlisted `reason` code, not model text or secrets; Flutter translates the reason into a useful Russian error. A failed proposal MUST NOT mutate user data.

## Viktor model/tool contract and validation repair (2026-10-21)

- Model prose is not an executable command. YandexGPT Chat Completions must request schema-governed JSON proposals with exactly `message`, `actions`, `continue` at the envelope, and each action has only `name` and `arguments`. Tool names are constrained by a server-side allowlist intersected with the client-advertised capabilities.
- Executable tool authority remains in the typed Flutter contract and authenticated Brain, **not** in a model schema, prompt, or client-advertised tool list. Each tool argument map is validated again before any preview or write. Provider implementations without structured JSON still rely on typed validation.
- On a rejected argument field the validator returns action index, tool name, offending **field name only**, and allowed names. Argument values (including note content and credentials) must never enter validation diagnostics. The model gets one bounded correction turn with this precise feedback; the corrected action is validated anew. Never silently remove unknown arguments or execute an unvalidated proposal.
- The model should resolve requested weekdays against profile-date context and propose a normal `create_plan` for new events. An omitted duration may use the explicitly disclosed default proposal, not an undisclosed mutation.

## Viktor conflict-aware plan creation (2026-10-21)

- A priority meeting that should displace other same-day plans uses the generic `create_plan` action with `conflict_policy: 'shift'`. The agent must never misuse `bulk_replan` (which moves existing items) to create new plans. `conflict_policy: 'reject'` remains the safe default.
- Brain-backed placement calculates a single deterministic proposed insertion and the resulting cascade, preserving existing flexible-plan durations and chronological order. It must refuse shifting completed, pinned, recurring, virtual or unsynced tasks and reject shifts that run beyond midnight. Other, non-overlapping plans remain unchanged.
- Because the shift may alter several saved plans, `create_plan + shift` always shows the exact requested meeting start/end and displaced plans for explicit confirmation. After approval, the executor reloads the day and compares its full schedule fingerprint before any mutation. The multi-row update is not atomic; partial failures must be disclosed and creation failures attempt compensating reversal.
- If the LLM proposes an invalid typed action, the model gateway may request **at most one** corrected proposal using the validation failure as feedback; the client must still validate the corrected proposal locally. A second invalid proposal fails safely.

## Viktor intent-based date scope (2026-10-21)

- The active Planning/Calendar tab day is contextual only; it MUST NOT block tools addressed to other days. Agent data reads and schedule mutations execute against the explicit tool date, with fresh data loaded for that date through the Brain.
- Relative **today/yesterday/tomorrow** are resolved from `DatabaseService.getProjectedToday()` using the signed-in profile timezone, not the device timezone or selected UI date. This profile-relative date context is sent to the provider independent of the displayed day.
- `list_day_plans` fetches its requested `wall_day`. `bulk_replan` obtains its source/target days from validated `operations`, reads each real day, previews affected rows, checks recurrences/fixed-time guards/collisions, and compares a fresh source+destination snapshot immediately before writing.
- For safety, one `bulk_replan` batch targets a single source day and at most one destination day. Multiple independent sources require separate approved operations; do not silently use the currently displayed day.
- An explicit time zone for a bulk move is converted through the existing profile wall-time projection. If the requested time is invalid or intersects a protected task, reject before writing.

## Viktor agent tool execution (2026-10-21)

- Viktor is an application agent, not an editor of source code. User voice or text is mapped to allowlisted tool proposals that call the exact same Brain/repository functions used by the UI. Model providers are interchangeable and cannot write arbitrary PocketBase rows or change code.
- Canonical supported agent domains must have an inventory/tool contract, owner-scoped read operations, typed validation, and a dry-run preview for consequential mutations. The first expanded capabilities include notes, tags, categories, Paths and selected profile settings; this is not yet complete UI-action parity.
- The agent must never guess PocketBase IDs. Catalogs are read from the signed-in user's Brain. Invalid, recurring, stale or ambiguous changes must fail safely. Preview and apply refresh the state before executing; a failed multi-domain write may have left earlier writes applied and must report partial success risk rather than claim atomicity.
- Destructive actions, credential changes, admin fields, unrestricted API/SQL, file access and source-code modification are explicitly outside the public tool registry. Adding UI parity requires a reviewed handler with tests, not prompt-only permission.
- Long/complex requests can be decomposed into several proposed tool operations, but unresolved dependencies (such as referencing IDs of items not yet created) must not be silently invented. User must see what will be changed.
- Agent follow-up observations are read-only, bounded to four steps per user request, deduplicated by tool/argument signature, and labelled as untrusted application data. A proposal containing writes while requesting more context must fail without making changes. All steps share the same request ID.
- A single *reversible* operation directly requested by the user may run without a redundant confirmation dialog, but always performs the usual Brain-backed state preview and freshness checks. Consequential changes and multi-action batches require approval. Destructive operations remain unavailable without a dedicated explicit-consent handler.
- Backlog list tools now support reading, completion toggles and renaming **ordinary** unscheduled items through `updatePlanningTask`, with old-title/old-state checks. They must never silently modify a rich Note, recurring series or scheduled plan.

## Core Rules

**P0 — Optimistic UI first:** Every valid user action immediately changes the active visible UI; PocketBase, outbox persistence, refresh, and animations are secondary operations. Visual feedback target is **≤100 ms**, including create, edit, delete, start/stop, toggle, reorder, and bulk actions in Records, Plans, and Lists. A visible local acknowledgment must never be confused with confirmed remote synchronization. See `ARCHITECTURE.md` § `OPTIMISTIC_UI_FIRST`.

- Every user action must produce visible feedback within ~100ms.
- User intent updates local UI first, then syncs in the background when the action writes data.
- Errors are visible, specific enough to act on, and never spammed.
- Loading, empty, disabled, and offline states are first-class states, not afterthought text.
- Feature screens compose canonical components from `lib/core/widgets/` and approved shared feature widgets.

## Viktor voice commands (Yandex BYOK)

- Viktor's account-wide BYOK connection is stored in a **server-only AES-256-GCM encrypted vault**, keyed by authenticated `profiles.id` and provider. The browser/mobile/desktop app receives only connection metadata, not the plaintext API key. Saving the same connection on one device enables model/STT usage on the others. Old transient keys work if the vault is temporarily unavailable; no plaintext secrets are written to SharedPreferences or PocketBase user-facing rows. Disconnect explicitly removes server-stored credentials. The encryption key must live outside the DB and repository; missing keys block vault access, rather than silently saving unencrypted data.
- The YandexGPT model and Yandex SpeechKit transcription use one AI Studio service-account API key, plus its folder ID. The key must be permitted for text generation and STT. Other model providers retain their existing BYOK flows.
- Tapping the microphone begins genuine audio capture with visible amplitude/byte count. A detected end-of-utterance automatically transcribes and submits the command; Stop remains available if silence detection fails. This is not full-duplex audio chat or voiced AI replies.
- **Viktor bulk planning:** one user request may include status-filtered `move` and `compact` operations. The model receives `is_done`, source and destination day context, and the profile timezone, but selects only filters, not individual PocketBase IDs. The Brain resolves owned rows, preserves each duration and chronological order, converts requested IANA timezone wall times via the profile projection, checks fixed/recurring plans and destination collisions, previews all affected rows, compares both-day snapshots on approval, and uses the canonical `bulkUpdatePlans` write. A failed batch must report the possibility of partial server writes; never claim all updates were committed. Never silently make unrelated plans overlap or change status.\n- A recognized two-card swap runs only when the plan IDs are unambiguous. For «поменяй местами последние два плана», Flutter resolves the last two **scheduled chronologically** before querying an LLM; PocketBase row order and model guesses are not positional authority. Overlapping or tied last starts fail closed. Executor and Brain enforce ownership, recurrence/fixed-time guards, stale-state rejection, and existing schedule rules. No speech service ever writes PocketBase rows.
- Mic access/auth/permission/recognition failures must show actionable errors (including a sanitized Yandex upstream HTTP status for permission/quota/format failures, not a blanket generic message). Raw audio is transient. BYOK keys are encrypted at rest only after explicit user Save in the server vault; client plaintext keys are transient. Never block the main thread/startup or optimistic timeline/planner feedback on speech requests.

## Morning Start prompt (Timeline)

- The existing "Start the day" sleep check-in is enabled by default. Settings → Preferences → Start of day provides an explicit on/off switch (also available on mobile Settings).
- On web, the morning check-in switch persists in the app's existing IndexedDB journal (separate from SharedPreferences/localStorage, which can be full of cached app data); Android/Windows use device-local SharedPreferences. Use one stable device key, independent of profile hydration. The setting survives browser reloads and restarts, applies to that device only, and does not synchronize across devices. Migrate legacy disabled values from old SharedPreferences keys when readable, without making IndexedDB persistence depend on their availability. The UI must not display a default ON switch before loading.
- When disabled, Timeline's morning gate must never open the check-in automatically. Enabling it restores the existing one-per-day, wake-window and done/dismissed rules.
- This visibility preference does not disable sleep synchronization, delete sleep records, or alter the existing first-activity start flow.

## Header date navigation

- Tapping the global header date opens **one** date-only dialog on web, desktop, and mobile: an always-visible calendar plus a manual `DD.MM.YYYY` field. No calendar/input mode toggle.
- Choosing any enabled calendar day closes the dialog and dispatches day navigation **in the same tap callback**; no OK or Save confirmation and no network wait.
- Manual input navigates on keyboard Go/Enter or the inline arrow; invalid or out-of-range dates keep the dialog open with a localized validation message.
- The picker does not alter planned/recorded data or the profile timezone. Timeline and Planning continue to use their existing day-navigation and swipe paths.

## Tap Feedback

- Tappable controls must have an obvious pressed/selected/disabled state.
- Icon-only actions require tooltips where practical.
- A tap that opens a sheet, menu, route, picker, or mode must respond immediately.
- Debounce repeated destructive or sync-heavy actions at the handler boundary.

## Lossless record capture

- Web record create/update/stop/delete mutations persist to a transactional IndexedDB journal, not the small browser settings localStorage; migrate legacy queued writes atomically, then release only the unchanged legacy value imported by that transaction. An already-set marker is not a receipt for a newer legacy value: retain it for recovery rather than delete or blindly replay. Retry a transient IndexedDB-open failure without recreating or clearing the database.
- Retry of one capture must reuse the same business UUID and original start time; a stale retry cannot submit a title once the input changed.
- A new recording must not stop a running recording until the new capture is durably accepted.
- Browser web tests must prove migration, persistence after reinitialization, draft recovery, and retry deduplication.


- A record's title, requested category and start-time intent must enter durable
  device storage before the entry field is cleared or a server request is made.
- A temporarily missing category catalog must **never** reject a new record
  before local outbox staging. Keep the explicit category identity for replay;
  do not silently remap it to an unrelated category.
- Network downtime, auth refresh and PocketBase validation delay delivery, not
  local acceptance. Pending records remain visible and survive reload.
- Keep the draft recoverable if even the local write-ahead handoff fails. Never
  display a false success if device storage cannot persist the input.
- Corrupt record outbox bytes must be surfaced and preserved; never interpret
  an unreadable queue as empty and overwrite its pending user data.

## Save Behavior

- Saves that affect records, plans, lists, Paths, categories, tags, or profile settings update the active local state before remote sync. Where a feature lacks a safe optimistic mutation path, implement the path rather than waiting for PocketBase; never bypass required validation, authorization, or local lossless-capture safeguards.
- Retriable network failures keep the optimistic state and enqueue where an outbox exists.
- For records, successful local staging means the input is accepted even when PocketBase is slow/offline; rapid consecutive creates are distinct and never rejected because an earlier request is in flight.
- A staged record remains visible across a full refresh or app restart until confirmed on the server; an uncertain POST retries against the same business ID without duplicating it.
- For a valid new primary activity, its actual start ends its immediate earlier
  activity if that earlier interval overlaps, including when its old end was
  entered manually. The same rule applies to delayed sync; it never uses
  upload time or asks for per-record confirmation. Starting in a gap does not
  change an earlier end. An existing successor keeps its own start and end,
  and caps the duration of a late start before it. This rule does not retroactively
  scan history or turn edits and duplicate delivery into new starts.
- Failed record create validation retains the original queued payload and shows a sync error rather than falsely showing server success. If device storage cannot persist the input, do not report it as accepted.
- Other non-retriable validation/schema failures roll back and show one concise error.
- Silent success is preferred; no success log spam for background sync.

## Edit Behavior

- Edit sheets must show the current value immediately and keep unsaved user input stable while network work runs.
- Field controls must not reset on rebuild unless the source record changed.
- In the shared Timeline editor (Web and Android) for an existing stopped activity, accepting an
  unchanged date/minute preserves the original exact timestamp. If one adjacent
  activity overlaps only because of seconds hidden within the same displayed
  profile date/minute, the edit may align the edited edge to that activity's
  actual UTC boundary. Validate the entire resulting interval and save those
  exact boundaries locally and to sync; never change the adjacent activity,
  repair history in bulk, or accept a real or ambiguous overlap. This applies
  to time edits only, not title/notes saves or new starts. A genuinely conflicting edit is rejected before optimistic apply or sync; never announce a rejected time edit as saved.
- Expensive parsing or list refreshes must not block text entry, tap response, or sheet opening.

## Delete Behavior

- Destructive actions require either an explicit confirmation or a clearly reversible affordance.
- After confirmation, the deleted item disappears from the active UI immediately (≤100 ms), and deletion acknowledgment reflects local acceptance rather than delayed PocketBase success. If persistence or a non-retriable error prevents deletion, restore/reconcile the item and explain the failure once.
- Failed non-retriable deletes restore the item or show a clear recovery path.
- Background delete retries must not produce repeated identical errors.

## Loading States

- Use `AppLoading` for canonical loading indicators.
- Full-page loading should center the indicator with enough padding.
- Inline loading should preserve layout size where possible.
- Do not replace already loaded content with a full blank loader for a small background refresh.

## Empty States

- Use `AppEmptyState` when a surface loads successfully but has no items.
- Empty states must explain what is empty and, when useful, offer the next safe action.
- Do not show empty states while data is still loading.

## Viktor conversational failure recovery

- A rejected schedule proposal is an opportunity to investigate constraints, not a terminal technical error. Viktor may request **one** revised proposal using the real application validation reason; its replacement must be freshly validated and always requires explicit user approval.
- If no alternative passes validation, the model receives a **read-only recovery context** and responds with grounded options, trade-offs, and at most one next decision question. In this mode the server and Flutter client ignore every generated action.
- A tag-default-duration overflow retains the protected fixed/recurring plans, offers a reviewed feasible subset, and allows an explicit conversational follow-up to preview that subset later. When the command explicitly names yesterday, today, and tomorrow, all three profile-local calendar dates are included consistently in preview and commit; completed plans stay protected.
- Recovery must never replay an uncertain mutation, invent available times, modify recurring events, bypass protected barriers, or automatically commit an unapproved alternative. If writing has started, report uncertain status and require inspection before trying again.
- AI-provider/auth/configuration errors remain visible as connection problems; recovery must not mask the actual cause or bypass content refusals.

## Error States

- Use `AppErrorState` for blocking surface-level failures.
- Use snackbars for action failures where the existing surface can stay rendered.
- Error messages must avoid exposing backend internals unless they are needed for debugging.
- Repeated background errors must be debounced.

## Offline / Pending Sync States

- Offline actions should remain usable when the relevant outbox supports them.
- Pending sync should be visible through the global sync/offline banner, not per-row noise.
- Auth-paused sync must clearly indicate that sign-in/session repair is needed.
- Manual retry should call the existing outbox flush path.

## Disabled States

- Disabled controls must remain visible when they explain unavailable capability.
- Use disabled state for missing prerequisites, not hidden UI, unless the feature is admin-only or permission-only.
- Disabled controls should preserve layout to avoid jumpy screens.

## Sheet Close Behavior

- Closing a sheet must not discard committed state.
- If a sheet contains unsaved local edits, it must either autosave/flush pending edits or ask for confirmation.
- Sheets that perform background writes must remain closeable unless closing would corrupt state.

## Picker / Taxonomy Creation

- Category pickers opened from edit sheets or category-selection controls must expose **visible create actions immediately** when the picker opens — not only at the end of a long scrollable list.
- Layout: sheet header → search (optional) → **always-visible top “+ Add root category” row** → scrollable tree → **sticky bottom “+ Add root category” row** (root level only in nested tree pickers).
- Every category row in the picker tree must show a trailing **“+”** (`add_subcategory`) that creates a **child under that exact row**; row tap still selects the category; the trailing **“+”** must be a separate tap target outside the row selection hit area.
- Each **expanded folder** must show a folder-scoped **“Add category inside <folder>”** row after its visible children.
- Create actions must pass an **explicit parent** to the Brain create path — never infer parent from selected category, expanded folder, search UI, or global name lookup.
- When search/filter text does not match an existing category, show a contextual **Create “<name>”** action near the empty-result area.
- Category creation requires network connection; do not invent client-only temporary categories or fake ids.
- After successful creation, refresh the in-memory category cache via the Brain path, close only the create dialog, auto-select the new category through the **same selection callback** as tapping an existing row (`CategoryTreeSheetPicked` → edit-sheet draft → autosave), then close the picker and return to the edit sheet. The parent edit sheet must stay open; category field and entity draft must update immediately without reopening the picker.

## Paths

- **One destination:** desktop side navigation and phone/tablet More → Paths open the same shell-owned Paths destination. Do not push a second shell or a separate desktop frame.
- **Opening is read-only:** entering Paths may load category/Path data, but must not create, migrate, retire, canonicalize, publish, generate Planner tasks, or apply AI proposals.
- **Project-independent structure:** generic Path UI and validation operate from stored Path data. Do not hard-code KADR, GOLOS, Igropoisk, Price Reporter, or any other project’s required topics into the feature.
- **Local-first explicit edits:** goal/stage/action completion edits reflect immediately. A rejected save restores the prior local state once and shows one concise error.
- **Duplicate roots are not silently deleted:** when transition storage contains more than one active root for a project, surface the condition and repair it only through an explicit idempotent repair/migration action.
- **Draft/review/active separation:** future AI or user restructuring happens on a draft/review revision. Planner consumes only the explicitly active/published Path revision.
- **AI proposal safety:** AI suggestions remain proposals until validated/applied through app-owned tools. Publish, delete, and bulk schedule changes must remain auditable and reversible.

## Planning bulk schedule edit (2026-10-21)

- For scheduled Planning selection, one **Start of sequence** Omni-Picker sets the complete profile-wall **date and time**. The feature must never discard the time when opened through a date-related control.
- **Move date only** is a separate, explicitly selected mode with a date-only picker. It preserves each selected task's original clock time and duration.
- A chosen start time means the **first** selected task begins at that time. Remaining tasks follow in visible/source order, sequentially without gaps; preserve each task duration (or existing tag-duration fallback), including rollover after midnight.
- Compare each final wall date/start/end against the original plan. Do not infer "no changes" from matching calendar days, and do not patch tasks whose schedule is unchanged.
- Existing destination plans are displaced only on actual conflicts. Use the established Brain optimistic state and profile-timezone → UTC persistence path; never interpret these edits in the browser/phone timezone.
- Applying is unavailable until the user makes an explicit picker choice. Invalid/non-persisted selections must not silently produce a partial write.

## Selection / Bulk Mode

- Bulk mode must have a clear entry and exit.
- Selected rows/cards must have a persistent selected state.
- Bulk action bars must not cover critical row controls without providing enough bottom padding.
- Exiting bulk mode should clear selection predictably.

## Drag / Reorder Behavior

- Drag handles or long-press affordances must be discoverable.
- Reorder should update local order immediately.
- Persisted order sync should be batched or debounced and must not block drag motion.
- Failed reorder sync should restore or reconcile order without duplicating rows.

## Optimistic UI Expectations

- **Priority 1:** Records and Planning/Lists CRUD follow the Iron Laws: visible local shadow and immediate local acknowledgment first, durable outbox handoff second, PocketBase sync third. No success toast waits for a forced refetch or remote acknowledgment; a server-confirmed claim requires real server acknowledgment.
- The UI must not wait for PocketBase writes before reflecting a user action.
- Rollback is reserved for non-retriable failures; ordinary offline/network failures use queues where available.
- Do not introduce full refetch fan-out after a small mutation unless unavoidable.

## Immediate web startup on cached sessions (2026-10-21)

- A warm reload MUST reuse versioned web assets and the last-known per-profile local state; never clear browser caches or unregister workers on each visit.
- An unexpired, scoped local auth record can open the cached shell without a blocking health check or token refresh. Foreground synchronization MUST still validate the server token and end the session on confirmed 4xx revocation.
- Existing categories and plans are restored from user-scoped local caches before network reconciliation. Failed/empty catalog reads must never erase a known-good category tree.
- Time View ordinary pointer drag retains its original gesture recognizer, collision logic, animations and card positioning. When the timeline scrolls under a stationary pointer, only the lifted card compensates for the scroll offset; drop placement uses the final cursor position.

## Time View pointer-locked drag (2026-10-21)

- A grabbed scheduled card maintains the exact initial pointer-to-card offset throughout drag, regardless of pointer direction, canvas scroll offset, auto-scrolling, proximity to other cards, or drop-grid snapping. Drop targets may snap; the card itself must not snap or hit an invisible collision wall while held.
- Normal drag geometry is unchanged. During auto-scroll, the dragged card receives the scroll offset that has not yet been applied by the last pointer event; only its transform updates on scroll. The final drop recalculates against the true cursor position at release.
- The dragged scheduled card uses the requested 0.74 opacity; the original position remains an understated placeholder. A new-time indicator is a compact theme-aware neutral chip near the card, not a full-width black overlay; it must not intercept pointer input.
- The drag ending snaps/persists the final intended position only after release, maintaining the established fixed-time and cascade safeguards. Rules apply equally to browser, Android and desktop.

## P0: immediate Planning create across Web, Android and desktop (2026-10-21)

- Submitting a valid new plan synchronously stages a locally identified task in the visible Planning page before any awaited work, PocketBase request, network refresh, outbox storage or heavy projection. It must appear on the Time graph/list on the first subsequent Flutter frame.
- Clear the entry field on local commit, so a second new plan can be entered without waiting for the first POST. Non-retriable failures must visibly restore/remove the optimistic card without silently losing the action; retriable network failures are retained in the outbox.
- A new Planning stream subscriber receives the current cache+optimistic overlay **as its first event**, not after a network response. Attach a listener before synchronous hub emissions.
- Local create notifications must not be delayed by a trailing debounce that can be extended by repeated refreshes; expensive network, alarm, snapshot and disk work remains background/debounced.
- Pending creates reconcile by stable client business ID. Identical titles/date do not mean identical plans. This rule applies to all supported platforms and to existing loaded screens.

## Performance & Responsiveness Contract

Performance, responsiveness, and stability are **P0 correctness**, not polish. See `docs/ARCHITECTURE.md` § **PERFORMANCE_KILL_SWITCH_LAW**.

- Every user action must produce **visible feedback within ~100ms**.
- Local/optimistic UI must update **before** network I/O for record/plan mutations.
- Already loaded content must **not** be replaced by blank/loading state for a background refresh.
- UI must **never** show partial/incomplete card states as an intentional loading phase.
- If content is not ready, do not reveal broken/partial UI — but readiness gates must **not** break live updates or freeze navigation.
- Any perceived performance regression (lag, freeze, missing instant update, “impossible to work”) is a **P0 correctness bug** and outranks feature/design/preload work.
- No feature, design, preload, cache, animation, or architecture idea may remain active if it hurts app speed or stability.

## Notes library folder tabs

- Notes categories appear as color-filled physical folder-edge tabs on both desktop and mobile, not translucent pill chips or mobile drawer-only navigation. Folder tab names use a dedicated compact 14px type size (exception to regular 16px content typography) with actual glyph-based width measurement and an upper safety cap of 460px, not fixed-width ellipsis for ordinary names. Exceptionally long labels expose their full name on hover or hold.
- The folder spine silhouette uses a curved diagonal right edge with partially overlapping neighboring tabs; it must never degrade to rounded-rectangle/pill chips. “All” is fixed at the start and “+” fixed at the end; only category spines between them scroll, via touch swipe, mouse drag, horizontal trackpad or ordinary vertical mouse wheel. The active spine keeps its natural position and paints above neighbors.
- The + action remains fixed beside the horizontal scrolling tabs and opens the canonical searchable **category tree directly**, with both existing-category selection and root/child creation available inside that same tree. There must be no preliminary action-choice menu. Created categories are selected and pinned on confirmation.
- Pinned category order is stable: selecting an existing tab must never move it to slot 0, persist reordered IDs, or forcibly scroll the tab rail. An externally selected unpinned category may be appended after pinned tabs without disturbing them. Manual pinned categories persist across navigation/restart. No duplicate category store.
- The tabs are compact (38px high, label-fitted width, 460px safety cap), with short rounded diagonal shoulders, 15px physical overlap and no thick trapezoids or saturated solid fills. Keep category identity through restrained pastel tint; body paper must remain near-neutral with a subtle related hue (including dark theme). The selected folder tab must graduate to the exact body color at its lower seam, with a 260ms transition. Paint category dividers in reverse visual order (right to left) so **every previous spine covers the next** regardless of selection. Use a subtle lower-shoulder contact seam and a clearly distinguishable selected-tab elevation; do not paint a white leading/top glint that reads as a detached stripe. The selected spine changes tint/height but never interrupts physical layering. Only the final fixed **black + tab** paints above and overlaps the last scrollable spine. The fixed **All / Все** tab is compact (68px) and text-only. Desktop maintains its folder-paper inset. On mobile, category paper is full-bleed with no rounded outer card and note cards use only a single 12px horizontal screen gutter; do not stack frame and folder insets. The mobile bottom search/new-note row lives on a separate neutral footer outside category-colored paper, not on top of Notes cards. Do not introduce nested frames around the Notes grid. Use the approved October 5 physical folder-tab shape as a silhouette reference, not its strong palette. In grid cards, preview text stays directly under the title; no variable blank vertical region between header and body.

## Notes card information hierarchy

- The category badge, note title and first preview line are consecutive content-flow elements. Flutter `SelectableText(maxLines: 3)` can reserve **three physical rows even for a one-line title**, so the selectable label must measure and use its actual wrapped line count (capped at three) before layout. Never let a flex-expanded preview float vertically inside unused card space; reserve flexible height **after** the preview and before metadata. The visible title-to-preview gap is 7–12px for one-line and multiline titles alike.
- A card with a checklist previews its first 2–4 available items with their **real checked/unchecked state**, not an unstructured paragraph. Ordinary bulleted and numbered blocks retain list markers. Both content and state come from canonical `NoteDocument` and must not be fabricated from a summary string.
- Every card footer shows the note's actual creation date (day.month.year); checklist cards show **checked/total plus creation date together**. Prefer `createdAt` and only fall back to `updatedAt` when no creation timestamp exists in older imported records. If both timestamps are absent, display a neutral dash rather than inventing a date or a misleading “Recently” label. The same information must remain available in grid, mobile rows and desktop rows.
- Keep existing note card overall dimensions, touch targets and long-press selection behavior. A new metadata element must not cause horizontal overflow in list layouts.

## Category appearance — instant, durable and legible

- Changing a category's color/icon/name updates the shared category tree and all live consumers **before** any asynchronous disk or network request. Save never becomes a prolonged PocketBase spinner.
- Persist updates in the owner-scoped category journal, automatically coalesce multiple edits and reconcile later through the canonical background synchronizer. Closing the editor, going offline, restarting, or changing color again must never lose the latest locally accepted value.
- No repeated server-error popups for ordinary offline/unavailable PocketBase; a clear warning is warranted only if local device persistence itself fails.
- Put all base hues in one horizontal row; put all three hierarchy tones below a dividing line with subtle vertical separators; neutral grey has no colored cast.


## Notes embedded editor and floating formatting dock

- The white Notes editing canvas in the desktop master/detail layout is a distinct 20px-rounded paper surface on **all four corners**, with category-tinted folder paper visible at its perimeter. Do not place a full-width opaque white wrapper behind it. The paper is centered in the available pane to the right of the note list and capped at the existing 960 logical px surface token; narrower panes fill naturally.
- The top editor navigation row has at least 20px internal top spacing in embedded mode. Back, undo and overflow are ghost controls: transparent at rest, readable icons, and a soft circular hover/tap highlight only.
- The formatting controls float inside **one compact genuinely translucent glass pill** (350×48px, 24px corners): lightly tinted alpha ~48→32% in light mode (~52→35% in dark) with local 12px blur, visible fine border and a restrained shadow. An exact rounded capsule-shaped aperture cuts through the *full-width paper whitening fade behind the pill*; otherwise two pale layers compound into apparent opacity. The note text must remain visibly present as blurred shapes through the pill. Selected controls retain their active highlight.
- Scrolling blocks continue beneath the bottom dock. Outside the pill aperture, the overlay feathers in 18px blur and the actual editor paper color, reaching near-white at the bottom of light-mode notes (dark paper in dark mode), without a hard boundary. The feather mask **must not whiten content inside the pill aperture**. Never reserve an empty horizontal band beneath the document.
- The document scroll view provides its own end padding so the final block can still be read and edited above the floating tools. The same components apply on mobile, wide embedded editor and inline note editing without changing persistence or text selection behavior.

## Calendar navigation and view modes

- Calendar period navigation is gesture-first: horizontal swipe moves to the previous/next year, month, week, day-focus date, or Events month. Do not add persistent previous/next arrow buttons to the calendar header.
- The calendar header mode button opens one menu with exactly four primary views: **Year, Month, Week, Events**.
- Year view shows all 12 months; month header enters the selected month and clicking a day cell starts new-plan creation. Month day cells and empty Week time slots start new-plan creation with the chosen wall date/time; tapping an existing task opens editing, and tapping a grouped week block opens full interactive task cards. Events is an agenda-style upcoming list beginning at the selected day.
- Calendar browsing and cell taps never change the global header date or Timeline/Plans day selection. Calendar owns its own focused day. New plans use the standard shared editor and the existing local-first plan pipeline.
- Month cells show grey dates from adjacent months and their actual scheduled plans rather than missing cells. Tapping a plan edits that plan; tapping an empty cell creates a plan for that date. Neither affects the shared top-header date.
- Start time remains visible on compact Week cards and grouped blocks. Calendar Week uses the exact Time View `TimelinePlanInteractionBlock` pointer/hold gesture contract: immediate pointer drag on wide screens, hold to drag on touch, and frozen vertical scrolling/horizontal paging while dragging. Drop targets use Time View's 5-minute wall-time snap and shared `computeTimeViewInsertionCascade` (before/after target card or empty slot). Category group member gaps/durations remain intact; fixed-time barriers and persistence use the existing Brain planning path. Month day drops retain original wall clock.
- Week view collapses consecutive/overlapping plans under their shared category branch into a visual-only block. Different branches and gaps above 10 minutes do not merge. Independent plan records, exact times, and collision lanes remain intact; hover previews details, click opens canonical task cards.
- Calendar mode changes and swipes are local UI actions and must respond immediately; data refresh stays in the existing planning cache/stream path and must not block the gesture.

## Multi-select bulk plan scheduling

- Selecting several plans and setting a destination date + start time means
  that time is the **first plan's** start, not the start for every plan.
- Place plans consecutively, in visible source order, with each plan retaining
  its original duration (or its tag/default duration when no end exists).
- Date-only bulk moves retain the original separate clock times.
- Preserve the original audit anchor and postponed flag, persist each target
  date and end-date correctly, and optimistically move the batch as one unit.
- Never overlap destination plans. Cascade affected pre-existing destination
  plans forward; leave unrelated plans outside the insertion unchanged.
- Abort the batch before any optimistic change when a collision would require
  a patch to an unsaved or virtual recurring instance.

## Automatic plan workday rollover

- Automatically placed (no user-specified clock time) dated plans must fit their **full duration** into the selected working window, never be persisted past visible hours and silently disappear from Time View.
- On the current profile-wall day, automatic placement starts no earlier than the current clock, rounded forward to the established five-minute snap. Both nearest-free and after-last placement obey this lower bound; manually specified times, other selected dates, and already saved plans are not changed.
- In the existing plan edit sheet, changing either scheduled endpoint's calendar date moves the other by the same number of profile-wall calendar days. Preserve both clocks and an overnight/multi-day span on date-only moves; explicit clock edits still change the chosen clock only. The start and actual end date are persisted together through the existing optimistic plan update, with UTC instants reprojected from the edited wall interval. No independent stale end date or second date adjustment is required.
- If the requested day is full, search subsequent days using Brain cache and optimistic overlays. A category's inherited default start is the working-day start; the existing 8-hour category limit defines its auto-placement day unless a narrower Time View bound applies.
- Preserve existing task positions, task duration, category, tags and original `initial_date_key`. Persist the actual destination wall date with the new start/end, and set `is_postponed` when moved later.
- **Text and voice Planning quick-add source clock:** an unqualified clock/range is interpreted in the nearest configured category IANA timezone; without one, use the active profile timezone. An empty timezone rule inherits the nearest parent's setting; `profile` explicitly overrides inheritance, and a valid IANA identifier sets a fixed clock. The stored legacy Price Reporter rule is backfilled once; runtime logic never matches category names. This is independent of the category's default start hour. Project the saved UTC instant to the profile for display, including date changes and DST. A zone-induced display date change is not a postponement. Grid drag/resize and direct date/time controls continue to use profile wall time; Viktor creation (single and atomic batch) uses the category fallback only when no event/dialogue zone is supplied. Existing-plan lookups and moves retain their profile or explicitly selected clock semantics. An explicit adjacent zone such as `11:00 MSK` overrides the category clock. A precise text/voice commitment is saved at the requested instant, or rejected with feedback if invalid or occupied; never silently shift it to a free slot. Remove a recognized unambiguous clock prefix from a nonempty new task title, not unrelated numerical text. No automatic rewriting of existing plans.
- Explicit user clock-time input is not automatically moved to a different day. If no fitting auto-placement slot exists in the 14-day search horizon, display a specific error rather than creating a hidden plan.
- An automatic move shows the destination date/time. No PocketBase reads or heavy full-history scans on the tap hot path.
- If auto-placement chooses a different day, immediately explain the target date/time, and after the create is accepted reveal that day if the user has not started a newer draft. Do not leave an apparently vanished plan on the source day.
- Editing category default plan times remains inside **Settings → Planning → Default plan times** with a working back path. The same category settings data/API powers both the canonical Settings view and the Time View shortcut; no duplicated preference storage or legacy F2C UI.

## Viktor write confirmation and automatic recovery

- Simple, unambiguous actions execute immediately; complex/high-impact edits require a preview and approval.
- Users do not manage or troubleshoot databases, local outboxes or synchronization by chat instruction.
- Never say an action is saved unless server creation is acknowledged. A pending durable action may have a concise in-progress status, but must be retried automatically and must not disappear after a validation error.
- On startup and reconnection, the app must replay accepted pending plan mutations. No new duplicate plan may be generated by automatic retry.
- Confirm the actual requested day, including date-only tasks; a plan pending in an outbox is not evidence it is visible in Planning.

## Viktor conversation time context

- Current user phrases such as "сегодня", "вчера" and "завтра" resolve using the current **profile date**, not a previously viewed Planner/Timeline day.
- Referencing a prior request ("добавь эти записи тоже") must preserve the request's **original message date**, even when the follow-up is written on another day. Explicit dates in the new request take precedence.
- Undated legacy turns cannot be silently reinterpreted as having been sent today. If the original date is unknown, Viktor must not claim to know it; user-visible UI fallback does not authorize a mutation without checking its date.
- A confirmed Records write must always respect the existing Timeline anti-overlap rules and must not mutate Plans.

## Planning Time Mode

- **Selected-time stability:** typing or editing a task title, notes, checklist, category, or tags must not change a start time selected on the Time View grid. Start/end changes require an explicit time control or drag/resize gesture.
- **Create anti-overlap:** a newly created scheduled task that intersects another task moves forward to the first free slot, preserves duration, treats touching boundaries as valid, and shows one concise adjustment notice. Existing tasks are not moved by this create correction.
- **Editor hot-path:** text and rich-note typing must not rebuild the full Planning surface or emit global planning refreshes per keystroke; expensive draft merge/sync work is debounced.
- **Timezone / storage:** Plan and record instants are stored as **UTC ISO**. Time mode projects them into the **profile timezone** for day filter, block placement, labels, and drag/resize math. User-entered wall time at create/edit belongs to the **current profile timezone**.
- **Current-time line:** Uses profile-projected “now”; renders **above** plan cards (`IgnorePointer`); must not sit behind blocks.
- **Visible range:** No “outside visible range” / out-of-hours fallback bucket. Scheduled cards outside the selected wall day or visible hour range are **not shown**.
- **Fixed-time drag barriers:** A move cascades only the moved plan(s) and their connected overlap chain. Untouched time slots and fixed meetings outside that chain must remain unchanged; pre-existing unrelated overlaps must not veto a valid move. A fixed plan blocks only if the current cascade would actually move it.
- **Snap / duration:** Time mode supports **10-minute** minimum duration and **5-minute** snap for move and top/bottom resize (`timelineSnapMinutes`, `kPlanScheduleSnapMinutes`, `kPlanTimeMinDurationMinutes`). Card top positions are exact wall-time projections on the same Y scale as the timeline grid: an hour-boundary start aligns exactly with that hour line, and no post-layout packing may shift the card top.
- **Overlapping cards:** Time View always renders overlapping planned intervals in disjoint horizontal lanes, preserving each card's full scheduled time, absolute Y position and ability to open/drag. Connected overlap groups share stable lane widths; cards outside those groups fill the row. Rendering must never conceal a card beneath another; the lane arrangement never silently changes stored plan times.
- **Dense hour cap:** One wall-clock hour visually stretches to at most **248 px** (six 10-minute cards at 38 px + 4 px gaps). Card heights use piecewise anchors (10→38, 30→75, 60→120 px), not unbounded proportional stretch.
- **Card density:** Short blocks use **micro** / **compact** layouts (essential controls only). **Medium** / **large** blocks show progress separator + category breadcrumb + planned time footer (`PlanTimeTaskCard`).
- **Interactions:** Checkbox, play, menu, body tap, drag, and resize keep independent hit zones; Time View body drag/tap overlays must not cover trailing Play/Menu controls; optimistic schedule updates follow the Iron Laws.

## Planning edit-sheet geometry

- Dated-plan edit sheets on desktop/web and mobile use one stable hierarchy: title → category → start/end times → tag strip → three tabs (**Notes**, **Repeat**, **Parallel plans**) → active tab content → fixed Delete/Cancel/Save footer. Do not place schedule controls below the Notes editor or divide the sheet into permanently competing Notes/schedule flex panes.
- **Notes is the initial first tab**, rendered using the canonical `NoteEditorPage(inlineBodyOnly: true)` with its existing block canvas, floating Notes toolbar, and single scroll owner. Do not replace it with a text box or create a second toolbar. Repeat owns reminder/recurrence controls, Parallel plans owns linked plans.
- Content area uses the remaining height; the footer stays visible without overlapping tabs or the editor. When the mobile keyboard is open, preserve the existing notes-focused compact mode. Keep the accepted category/time/tags ordering on both desktop and phone.

## Edit sheet Save (local-first)

- **Save is a local commit button**, not a network gate. Valid Save applies optimistic Brain/cache/UI **immediately**, shows **Changes saved** (or a specific validation error), and closes the sheet without waiting for PocketBase.
- **Explicit Save beats autosave:** `EditSheetAutosaveGate.flush(force: true)` always runs the latest draft sync and cancels pending debounce; autosave debounce must read the latest controller state at fire time, not a stale captured draft.
- **Network is background:** PocketBase PATCH runs after local apply; retriable failures keep optimistic UI and enqueue outbox; non-retriable failures roll back once with one error snack.
- **Validation feedback:** Empty title or missing required times show an immediate localized warning — never a silent no-op tap.

## Recurring plan edit/delete scope

- **One stored row per series:** Client expands `plans.rrule` into virtual `virt-{seriesPb}-{YYYY-MM-DD}` rows for the visible window; `exception_dates` omits instances; materialized one-offs link to the series via `parent_plan_id` + `recurrence_instance_date_key`.
- **Historical immutability:** A recurring edit/delete must never rewrite earlier occurrences. Past recurrence history remains attached to the old series definition.
- **Scope dialog (EN/RU):** Editing a recurring/virtual/materialized occurrence stays as an in-sheet draft while fields change; the two-choice scope dialog opens only after explicit **Save**, never from autosave while typing/changing fields. Deleting opens the same scope dialog only after the explicit delete action. Choices:
  - **This event** — single occurrence only (`exception_dates` + materialized one-off on edit; exception only on delete for virtual rows).
  - **This and all following events** — split at the selected occurrence. The historical series gets an `UNTIL` boundary immediately before that day; edits create a new future series from the selected occurrence, while delete stops the series at that boundary. Existing materialized future exceptions move with the future series.
- **No “all series” mutation:** There is no user action that retroactively changes/deletes earlier occurrences. Legacy `entireSeries` callers canonicalize to the future-safe split behavior.
- **Dedupe:** Materialized occurrence for `{seriesPb, instanceDate}` suppresses the matching virtual card. Virtual rows must never enter persistent caches or REST PATCH/DELETE paths.

## Gesture Ownership / Date Swipe Law

- **Horizontal swipe inside Timeline and Planning changes the calendar day** (previous/next date). This is **required** product behavior — do not remove it, disable it globally, or replace it with tap-only navigation.
- **This is not main-tab navigation.** Bottom/side nav switches app sections; horizontal swipe within Timeline/Planning is **date** navigation.
- **Code:** Timeline retains its native `PageView.builder` and `FeatherDateSwipePhysics` but renders `TimelineHeaderControls` **once above** that pager; only `TimelinePage` day content scrolls horizontally. Planning uses one persistent `PlanningSwipeWrapper` and `PlanningPage`, with `PlanningDaySwipeRegion` around only the expanded day body. Neither section may put quick entry, sort controls or tags inside moving day pages.
- **During Planning Time-mode card drag/resize only:** horizontal date paging may be temporarily locked while the card owns the gesture; restore date swipe when the interaction ends.
- **Dense Planning Time View:** pointer-down on a plan card or resize edge must not lock horizontal date swipes. Horizontal mouse/touch motion across dense cards changes the day; confirmed vertical mouse move/resize locks paging only until it ends. Touch/stylus vertical motion scrolls unless a 320 ms hold starts card editing; swiping must not open an editor or mutate tasks.
- **Visible Planning hours:** load saved timeline bounds before mounting the first day canvas, then reuse that range on adjacent days. Never briefly render the default 06:00 range before a saved 09:00 start.
- **Wide-screen date controls:** Keep desktop Planning previous/next buttons in the **outer horizontal gutters outside the plan canvas**, centered between the canvas edge and the browser viewport edge. On constrained panes with insufficient gutters, keep buttons just inside the pane. Use an overlay with correctly positioned hit targets outside the clipped Planning viewport; never place arrows beside card edges, in the sort selector, or in horizontal rails that narrow plan cards. The two buttons remain stationary through date swipes and vertical scrolls, visible but disabled during date lock. Render desktop arrows when the actual Planning pane has at least 600 logical px and the overall viewport is desktop (>=900px). Preserve full-width cards, independent gesture ownership and optimistic day activation. On desktop the **left** gutter starts at the right edge of the persistent navigation sidebar (not x=0 of the browser); center each arrow inside its own usable **workspace** gutter. Never position arrows over navigation items or inside the sidebar. Use the same left/right rule at all desktop widths without affecting the plan canvas.
- **Timeline date arrows:** Use identical 48px desktop day arrows as Planning, centered in the **usable workspace gutters** (the left gutter starts after the persistent 272px sidebar) outside the canonical 960px Timeline record frame. Buttons overlay the day-body midline, do not appear in the header or phone layouts, and never reduce record width or move the static chrome. Arrow taps animate the existing Timeline PageView and pass through the existing date-settle gate; do not replace its swipe implementation, eager snapshots, or live optimistic updates.
- **Planning native finger-following day pager:** Only the expanded Planning day content may swipe with `PageView.builder` + `FeatherDateSwipePhysics`; sort/tags/quick-add stay fixed. As soon as the incoming day crosses the pager midpoint, **promote it to the real interactive Planning body**, using local cached plans immediately; never leave the selected date in an inert preview until the animation settles or replace a cached populated day with an unverified empty server result. Adjacent Time View pages must use **the canonical projected UTC wall-time layout** (`PlanTimeViewLayoutCalculator`) and shared `PlanTimeTaskCard` design, rather than ad-hoc 152px/hour grey blocks; inert previews have no second active stream, shared ScrollController or network fetch. Preserve actual hour bounds, profile timezone, card geometry, labels, tags, lane placement and visual density; allow confirmed genuinely empty days. Regression-check three consecutive days and stationary chrome. Previous/next day controls must be fixed **at the left and right sides of the day body**, never alongside the sort selector. Render them as overlays without narrowing the plan canvas; retain their positions as disabled buttons when date navigation is locked. Cached Time View previews must wrap the canonical full-featured `PlanCard(timelineBlock: true)` so cards never appear incomplete. A swiped/picked day must reset the live Time View vertical scroll to the top and must never reuse the previous day's scroll pixels, even after an empty/no-client day. The first hour label and dot must fit wholly inside the viewport, with identical inset in live and cached adjacent Time canvases; pending auto-scroll-to-now callbacks must not fire for a different date. Native PageView caching is enabled only after Planning becomes active at least once (never at hidden-tab startup), and may keep one full read-only neighbor on each side ready before the gesture; this must contain every production card detail and must never spawn extra active streams or network calls. Cache only immutable preview geometry, invalidated on changed plan row identity, visible hour bounds, or profile timezone revision; render progress/interactive live state freshly from local Brain. Native page scroll and independent full-width Time View layout are unchanged.
- **Vertical scroll** stays vertical; tap opens edit; long press starts drag where supported. Gesture conflicts are P0 bugs.
- **Performance work** must not stack experiments on a regressing build. If swipe/startup/optimistic UI regresses, **stop** and apply the Performance Kill Switch Law (`ARCHITECTURE.md` § PERFORMANCE_KILL_SWITCH_LAW) — disable the risky path, restore stable paging, restore live optimistic sources, then re-measure. Profile-mode/DevTools proof is required **before** re-enabling any experimental preload layer; “the cache exists” / “snapshot is ready” / “body cache exists” is **not** sufficient if the user sees lag, loading, or crash.

## People / source hygiene contract

- Entry point: Settings → Account → People; People is not a primary app tab.
- Sections: People, Circles, Sources.
- Person supports photo, email, phone, relationship, optional-year birthday, reminders, multiple Circles and notes.
- Sources are a hidden review index, never the visible People list.
- Explicit source actions: Add, Link, Ignore, Block. Ignore/Block survives later source syncs.
- Device contacts sync only after user action and OS permission; no startup address-book scan.
- Plan reminder reconciliation must not cancel People birthday reminders.


## Browser extension companion

- The browser extension is a compact LIFE OS companion, not a second backend client.
- Popup order is fixed: **Current record** → **New record** → **Open LIFE OS**.
- **Current record** shows the canonical primary running record, its category path, category-color accent, and a locally ticking elapsed timer derived from the Brain-owned start time. If nothing is running, show an explicit empty state.
- **Stop** ends the current primary record through the existing Brain stop path.
- **New record** starts an actual running Timeline record through the existing Brain `startTimer` / Highlander path. Category inference, singleton-running enforcement, optimistic state, offline behavior, timezone rules, and PocketBase ownership remain canonical.
- **Open LIFE OS** is always a visible one-click action.
- The popup follows LIFE OS design tokens and canonical geometry: app/card surfaces from `AppColors`, 18px card radius, 12px control radius, monochrome primary actions, semantic error color for Stop, and data-driven category color only as the running-card accent.
- The extension never stores PocketBase credentials and never calls PocketBase directly. When needed it opens an inactive authenticated LIFE OS web bridge tab; the web shell executes the command after normal auth/profile bootstrap and publishes only a bounded running-record snapshot back to browser-local storage.
- Browser requests carry unique IDs and successful requests are deduped. A temporary bridge tab must stay alive until the canonical primary-record network chain has completed and the resulting running state is confirmed.
- Browser-local snapshots are **render-only cache**. Opening the popup must always trigger a fresh `bridge_sync` through the authenticated web app; an open LIFE OS tab's stored snapshot must never suppress that canonical refresh. While the popup remains open, it refreshes the canonical current-record state periodically and applies pushed snapshots without blocking the local elapsed timer.
- Bridge setup and request consumption run after the first frame and must not block normal LIFE OS startup.


## Viktor AI and voice entry (2026-10-20 beta)

Shell header, More, Planning Smart and Profile open the same Viktor chat; no overlapping floating voice FAB or competing Smart Plan sheet. Dictation remains inside the safe-area chat composer, resized for the keyboard. Changes have actual-time preview before approval; remote schedule changes invalidate approval. Recurring/fixed plans cannot be shifted implicitly. Small screens require 320/390 px no-overflow widget tests and real-device checks. See `docs/VIKTOR_BETA_RELEASE_CHECKLIST.md`.


## Viktor BYOK settings dialog and browser quota (2026-10-21)

- On desktop, Viktor's model settings dialog has a bounded maximum width of 560 logical pixels; it must never stretch horizontally in response to a long server/storage error. On mobile it fits available screen width with 16 px side insets. Validation errors appear in its scrollable content, not the actions row, and never cause width changes.
- After an authenticated encrypted PocketBase connection POST **and subsequent GET/readback** succeed, the BYOK connection is saved. Web clients must **not** subsequently write redundant Viktor preference keys into SharedPreferences/localStorage: the user's cloud connection metadata is the source of truth and localStorage can be full. Native optional preferences are best-effort and cannot downgrade a confirmed cloud connection to failure.
- Never clear all localStorage/IndexedDB to free quota automatically, because it may contain unsynced offline app data. A browser quota error in unrelated settings must be diagnosed separately.

## Viktor recorded dictation and feedback (2026-10-20)

The web microphone MUST capture actual audio through `record`, not browser `SpeechRecognition`. On start, show record duration, current sampled volume and captured byte count; microphone stays a stop control. After stop, show a transcription progress indicator, then place recognized words as **editable** text in the existing composer; do not automatically submit or execute model actions. A silent/too-short recording, no microphone permission, rejected provider key or unavailable service MUST show a visible inline error, not produce a fake listening/success state or repeated chat bubbles. Audio (up to 60 seconds) is sent to the selected transcription provider via authenticated PocketBase, using BYOK; never store credentials or recordings. On Android and Windows the same capture/submit UX replaces silent speech service behavior.

## Category manager (desktop and mobile)

- Desktop Categories uses a two-pane tree/inline editor; mobile uses a single tree and a bounded near-full-screen editor with a sticky Save action.
- Category tree drag uses the canonical `AppReorderableList` + `AppHoldToReorderListener` (300 ms), matching Plans and Notes. No feature-specific drag handles or buttons.
- The same canonical 300 ms reorder gesture now has two drop zones: hover the center 60% of a category row to nest inside that category (including an empty folder), or hover the upper/lower edges for sibling insertion. The row highlights while accepting a nesting drop. Parent changes use `updateCategoryParent` and keep cycle checks; sibling reorder uses `applyLocalCategorySiblingOrder` and debounced `persistCategorySiblingOrder`.
- Parent categories can be nested by drag onto the parent row, regardless of whether it is expanded. Repeated category click toggles expansion; a neighboring button toggles Expand all / Collapse all. The row Move action remains available for non-drag or accessibility workflows.
- Reorder/move updates the local category tree immediately, offers Undo, and reports failed server persistence. Search expands only matching paths without rewriting data.
- Editor shows the icon preview, name and side-by-side color/icon palettes first, with a three-row icon grid and More gallery. Translations, keywords and management actions are in Advanced; keywords have an explicit Add button. The footer always provides Cancel and Save. The row three-dot menu includes confirmed Delete. Editor content is viewport-bounded and writes finish before closing.

---

- Category rows have no vertical color stripes and their three-dot actions are visually subdued; colors identify categories through the icon tiles. Editor has one compact icon/title breadcrumb header, no redundant preview card, a consistently visible footer Delete action, a neutral ghost Cancel and a primary Save. Advanced settings have no expansion dividers.


## Settings organization and account changes

- Keep existing desktop tabs and mobile settings presentation. About is outside Account; integrations have one normal-user destination. Detailed PocketBase queue diagnostics are admin-only; normal users receive actionable offline/auth/error state through existing status bars. The existing About developer section reacts to server-verified role hydration for the signed-in owner. Opening About retries verification independently from optional health/history, with no new controls or role loaded from local preferences; owner changes and stale replies cannot confer access.
- Nested settings use AppSettingsBackHeader through AppSettingsBreadcrumbBar or the existing pinned mobile header, with header/content alignment. Never introduce a parallel small text Back control.
- Display-name changes use one explicit-save editor; failed server writes restore the confirmed name while preserving the editable draft. Password change verifies the old password via PocketBase, and recovery uses a separate neutral email request. App lock is capability-gated; sign-out with pending data must not silently discard queued changes.

- Nested default-plan-time settings render one route-owned back/title row, without duplicating the root tabs or title inside the editor. The rules list uses the canonical compact navigation row, a single add-rule action, and a bounded readable width. Successful saves return to the list; cancellation discards only the draft.

- Main Settings has one root title and one selected tab; no duplicated section heading or selected checkmark over a tab icon. Calendar, contacts and sleep-provider connections share Integrations; people management belongs to Organization; device voice settings belong to General alongside theme, language and time zone. Legacy initial tab IDs resolve to their owning section. Desktop content aligns to one readable 720dp column, with compact navigation rows and bounded language/time-zone inputs; mobile retains its grouped index and back navigation.

## Tag catalog local-first contract

- Restore the last successfully synchronized tag catalog from account- and backend-scoped local storage. All tag pickers and managers read the shared Brain catalog and react to its updates.
- Opening an editor with a known catalog must not depend on network. Failed, deferred or unauthorized fetches preserve the last known catalog and assigned chips. Only a confirmed empty snapshot permits the first-tag empty state.
- Never write partial tag relations when a tag ID cannot be resolved; retain the pending mutation for recovery.
- A passive empty response cannot erase a nonempty local catalog. Explicit tag deletion events or successful user deletion may remove known tags.

### Record entry and date/time selection (2026-12-27)

- A new completed record uses the same natural clock parser as Plans. Explicit ranges such as `19.12-19.44 прогулка до дома` populate exact profile-wall endpoints on the selected day; clean leading time text on submit, never rewrite an existing record just because its title contains numbers. Existing overlap and duration validation still govern Save.
- Date/time selectors are adaptive sheets or a full-screen picker for compact combined content; manual fields and touch controls synchronize. A title keyboard must not cover or overlap the Record footer; reserve the footer outside the scrollable body while preserving Notes’ single scroll owner.
