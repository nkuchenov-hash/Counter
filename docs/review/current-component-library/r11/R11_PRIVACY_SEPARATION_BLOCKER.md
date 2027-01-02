# R11 integrated preview — privacy release gate BLOCK

2027-01-01. Test-only candidate, R10 remains the latest delivered scoped review.
Neither the new integrated Web bundle nor the product has been published/changed.
Do not run the blocked artifact in a browser, even with a runtime guard; first
establish compile-time I/O separation. No personal data was loaded.

## Exact receipt

- R10 baseline: `54853db4bb4409392bfc70968cc4f4daf7018de3`.
- Frozen R11 source: 576 lib files, fingerprint
  `ef516ac62794a0abe61874fe1c85faf4f0156949fe63c1304bbede1aee0d83b8`.
- Dart2JS successfully compiled 7,934,166 bytes SHA256
  `09dbb18005cb38e8e3524f7967598f53ac25ef57149ecde478d3bd114ea48c37`.
- Static check BLOCK: **31/49 specific sentinel patterns, 73 occurrences**; production
  origins (2 patterns), auth (5), API (9), owner-local storage/journals (15).
  Generic IndexedDB/shared-preferences references also retained. These indicate
  compiled capability, not observed live network traffic or owner access.
- Dump-info rebuild produced the **same byte hash**. Across 56 DatabaseService
  source files, 848 methods/constructors enumerated; 582 retained in compilation
  graph (including inlined zero-byte symbols).
- Redacted/unsafe-JS-excluded gate evidence archive
  `libfile_95bd3878e94881918a70eb18187d6218`, SHA256
  `6559ca3e61378667f7cb52c36b057b4a02b99bd42ee153a37c817f7de3e87118`.
  No integrated browser receipt exists yet.
- Separate Android AppTextField scoped verification is safe and passed all 14
  guarded browser cases, 196 raster measurements and negative11; **not** an
  integrated catalogue receipt. See R11_APPROVED_FIELD_TAXONOMY_RECEIPT.md.

## Root cause and allowed separation

Retained default fallback branches inside real widgets survive Dart2JS even
when a local synthetic adapter is supplied. Example chains proven by dump-info:
CalendarIntegrationService.loadStatus ← CalendarIntegrationsSection.initState;
PeopleIntegrationService.loadStatus ← PeopleSourcesSection._load;
CloudSleepSyncService.loadStatus ← SleepSyncSettingsSection._load;
TagCatalog refresh ← PlanningTaskEditSheet tag refresh;
warm plan cache ← notifyPlanningRefresh ← BacklogSubItemsPanel callback;
PB files ← PeopleService._mapRecord ← fetchPeopleHome.
The MorningStartGate's automatic preference/read path is separate from the
actual explicit MorningStartSheet with synthetic action. Real SharedNoteGuestApp
access:null must not retain an executable remote session constructor.

In the disposable build only, retain signature-preserving positively audited
pure/in-memory helpers, compile out/unconditionally fail closed all production
auth, persistence, I/O and default backend access. Never provide fake success,
rename forbidden sentinel strings, grant auth via debug bridges or loosen the
guard. Records audit established 97 pure/in-memory method IDs and five
synthetic-only owner/harness replacements; owner match helpers must not fall
through to PB auth. Preserve actual widgets and approved synthetic action state.
Other remote services' singleton getters and static I/O methods are identified
for fail-closed boundaries. Explicit local user-safe adapters are still needed
for genuinely interactive local hosts; missing/remote account operations are
not simulated. This is a preview-only compile overlay, not a production patch.

Before preview publication: freeze and hash exact source + overlay; record
allowlist and denied method manifest; static sentinel zero; negative attempts
must be blocked (network outside exact prefix, storage, IDB, service workers,
WebSocket, account/backend routes); only then guarded local browser on all
required widths/themes and real component/route actions. Verify no runtime
guard violations, no unexpected I/O, no layout/control failures for the approved
scope. Finally publish immutable separate path preserving R10 and production,
verify exact bytes, repeat safety checks; do not claim readiness with remaining
true component API gaps.

## Context and catalogue completeness (not equivalent to full readiness)

Records actual 9/9 full contexts; Plans/Calendar actual13/13, settings root6/6,
profile2/2, Paths4/4, Categories4/4, desktop Contacts2/2, local Settings assigned
families17/17; actual stats/guest/wear12/12. Notes actual editor6/6,
mobile list4/4, settings2/2, folders6/6. These proofs do not cover every
meaningful direct property or actual route. Full semantic catalogue 68 families
has at least scoped evidence; direct controls sweep still incomplete.
Real all-level full-scroll initially failed in Calendar previews under narrow
gallery host constraints; responsive real workspace tests are separate, not an
excuse to suppress preview exceptions. Direct Template component selector
cross-story state enum failure discovered; track corrective fixture/evidence.
No claim of all properties or fully complete gallery.

## Newly documented specific next gate

Actual Flutter separate-root native comparison 4/4 on 390, both themes,
same synthetic note/table data. The direct NoteCard stand currently opens a
simplified two-field dialog; the real existing NoteEditor opens on right
(`libfile_4fd9cdb2ceac81918fac551de125c1f1`). The direct Table stand opens a
bespoke set of operations rather than the real block options on right
(`libfile_5ab6c375a4348191b0053f635614c4cd`). Proposed connect both to
existing real editor/options; no fake control/callback. No source edit made
after the precise change was denied, await explicit visual consent. Direct
audio/transcript, live timezone-memory selector and real offline Viktor host
are additional precisely bounded context proposals; no remote/account access.
Prior known Notes grid/list and radial defects, Contacts mobile and modal
controller lifecycle, dark desktop header, Stats time-axis labels, legacy
button consumer migration, unused non-Time plan variants and compact month
calendar redesign remain pending separately, not silently applied.

## Subsequent isolated V2/V3b proof (same frozen source)

V2 7,214,191 bytes SHA256 `c450ad3543faeaa6620f9770b7b90eecc75c5344ad4eeed847a9815666b7c0ac`,
all 49 specific production markers clear; one actual SharedPreferences
MethodChannel still retained. Strict policy deliberately blocked execution.
V3b resolved that at the isolated package owner, preserving exact package
version and signatures, private copy only (no global pub cache change).
App owner 104 pure original method bodies retained, 735 hard-blocked,
nine explicit synthetic-only projections; remote service/prefs boundaries fail
closed, with static owner telemetry to detect even caught fallback attempts.
All actual UI layouts and shared visual DS source remain unchanged by the
privacy overlay; five feature owner files changed only I/O calls (OAuth,
Notes editor/actual transcript text clipboard, Notes image owner, automatic
MorningStartGate), two new review-only memory/telemetry helpers. Existing
structured clipboard copies now use in-memory synthetic data, not OS.

V3b compile112s, 7,210,174 bytes SHA256
`d905b87920a12aeb28a449b3e1064f685b1bff0fcb5cda7d7dc30eb8a66df1de`.
**Static 49 specific patterns + 6 generic SDK symbols all ZERO.**
Only then allowed execution on clean fresh loopback, not Pages.
Actual home390 light and 320 both themes: PASS, exact assets only, Onest
loaded, no off-prefix/API/WS/errors/guard/service-block events.
Negative privacy probe **39/39** (33 denied API calls + 6 prevented clipboard
/file DOM events), synthetic pre-existing owner-like local data/cookie/cache
unchanged, unexpected HTTP/error/response count zero. All fetch requests
omit cookies/auth; normal document and script-tag static requests carried
deliberately planted synthetic same-origin browser cookie (normal browser
navigation semantics), no auth headers any request. Do not promise
credential-omitted top-level navigation. No actual user data read.
Current public gh-pages legacy Flutter service worker is retirement stub
(unregister and its own app-shell caches only; no fetch handler). Preview does
not unregister or delete production caches; old existing device controller
before its update is not proven. No new hosting origin without explicit user
consent. Public deployment remains gated.

Actual global desktop gallery Atoms8/Molecules20 traversed; Organisms caught
an omitted pure display helper `categoryDisplayIconForRecordData` via service
telemetry. No real I/O. Review exact original helper body/dependencies and
allow only pure mapping; do not suppress telemetry or grant auth. Runtime
integration therefore **not green yet**. Repeat exact positive allowlist,
then apply to final current source freeze and rerun full local browser.
No production change or public R11 publication.

## Additional actual native source receipts

Full direct 135×4 matrix 540/540, 7032 actions/6972 verified, eight failing
entries on pre-repair snapshot, 20 deferred, 15 no exposed controls.
Focused subsequent11/11: nested playground key identity4/4 (actual small
review-only fix), collapsible stale finder4/4 plus12 real actions, bounds
visual proposal and Stats6h actual repro; six remaining source/stand issues
are not silently repaired. 86 underlying variants without direct flags:
28 parent scoped proof,29 partial,16 meaningful missing,6 platform/external,
4 configured/fallback,3 denied exact changes; these numbers precede additional
tests and are not dead-component numbers.

Additional newly tested existing local contexts:
- People inline transient error actual retry recovers memory 4/4; Contacts
  actual error close/reopen recovery desktop both themes2/2 (no synthesized
  direct retry button, known mobile layout pending).
- Notes actual toolbar/new-note/filter-empty/bulk select/edit/delete/standalone
  loading4/4 in 390 both themes. Correct hit on opaque card padding, not title
  which intentionally long-press selects text. Actual screenshot menu
  `libfile_8bf2ba89ae0081918372f5ae85caa8a2`, bulk
  `libfile_ba42c095f1608191a3290d820bc3efe8`.
  Current search-empty context wrong versus production: current "Нет задач
  без даты", actual private Notes search branch "Ничего не найдено".
  Separate exact current/existing visual comparison2/2
  `libfile_5562167d3b8881918ad7c19c356a63d0`. Proposed export same existing
  widget as common source and connect true search state, no production visual
  change; not applied pending gate.
- Actual ChildParallelEditBar save/close/reopen/stop4/4, phone scroll to real
  edit tooltip (physical click), desktop direct. Paths actual stage/item
  popup edit/save/reload4/4 both widths/themes, dual desktop panels assert both
  updated names. Initial harness failures retained, focused retest12/12 after
  hit-target/finder correction only.
- Sleep visual gate actual2/2: current external Connect falsely changes cloud
  state, proposed disabled remote actions with actual state selector remaining
  genuine, light `libfile_f0bb3d227d8481918a00ef55d901b718`, dark
  `libfile_46f592d619b88191b163f6216da67d81`. Not applied.
- Previous exact gates and source audit see R11_NEXT_CONCRETE_GATE.md; no
  claim of complete API coverage, no source changes beyond explicitly approved
  test candidate or test fixtures.

## Morning continuation 2027-01-02: exact current freeze V4

Recoverable source-only checkpoint 180 files + synthetic QA logs,
`libfile_55b27a09702c81919d16d28dbca9be6b`, SHA256
`a05520ee513dfe333c0647dda6e4987798c2e42fe114cecea3cbb352e41139bf`.
No raw JS/user data in that archive. Current gh-pages R11 path absent (404);
R10 index retained. No production/source release.

- Prior V3b diagnostic completed after restart, correctly FAIL: only omitted
  pure categoryDisplayIconForRecordData; seven direct live examples, ordered
  Records, actual Stats/Guest/Calendar contexts reached; four other root
  semantic label timeouts, not inferred unavailable. Zero off-prefix/network/
  storage/guard/console/page errors. Source audit existing 104 positive
  methods found zero missing transitive IDs.
- V4 refreshed exact 576 app files (source fingerprint
  `251f52c4f213519fddff0df0f629fc2191299354d4955bdb1f64f1c248b04008`),
  approved main/gallery metadata key/order and Calendar direct default.
  Restored one exact original pure category mapping helper only (105 kept,
  734 failclosed, nine explicit synthetic projections), no broad allowlist.
  Compile113s, JS 7,214,441 bytes SHA256
  `d0b24d8131161ea60d723e0a258f1841ccd6ce6af67066f79752f8cd48775fb8`,
  static **49+6/0**. Repeated negative39/39 PASS, synthetic pre-existing owner-
  like storage unchanged, no unexpected request. No public deploy.
- Strict fresh desktop browser 1440 actual four-section full traversal
  **68/68** (8/20/36/4), each visited scroll zero placeholder, seven actual
  direct detail examples, ordered Records and actual Stats chart reached.
  No blocked service, off-prefix/network/console/page/guard violations.
  Overall harness FAIL at Wear root locator exact text timeout; not an
  accessibility or functional pass until actual physical route proven.
- Actual independent Records/Plans physical root opening proves old locator
  issue, no blocked capability. Records actual start/stop and editor open
  separate browser receipt PASS, twelve exact static assets, all zeros.
  Settings actual physical route opens but telemetry caught mixed profile
  label helper `ProfileServiceExtension.resolveProfileDisplayLabelFor` twice.
  Original function has auth fallback, cannot allow wholesale. Confirmed
  narrow disposable memory adapter only explicit synthetic UserSettings,
  identical supplied-data label semantics; no null/account fallback, negative
  test required, no visual/product source changes. V4 still BLOCK, no public.
- Native actual global scroll after approved order/key/Calendar default
  corrections: 390 light/dark **2/2 all68** with no exceptions; 1440 light/dark
  fail remaining6.4dp overflow, native diagnostics exact CalendarMonthGrid
  day area49.4×105.6, two32dp event pills plus48dp wrapped remainder=112.
  Test-only full-width actual existing EntryCard416→880dp both themes2/2,
  same height780/data/event count2+1, no overflow, wider day cell ~115.7dp.
  Comparison `libfile_ee8d5d9ab2f88191b28ba11af785ba07`.
  Proposed desktop adjacent week/month full width separately in same order,
  no app component changes, others unchanged/no blank slot. Exact source edit
  denied; no source modification or retry before user explicitly approves.
  Release-mode browser gallery visibility is not native geometry proof.
- Additional native actual scoped 25/25 after test-only corrected physical
  targets: Notes local bulk/create/filter/loading, child record edit+stop,
  Paths popup/save both panes, People/Contacts error recovery, Plans actual
  sub-item add/toggle (source has no edit/delete API), physical mobile
  edge-hold and desktop resize/cancel, actual Calendar quick-add/create and
  waiting→empty→populated. No fictitious callback. Separate desktop Notes
  toolbar2/2 now validates physical new-note editor/save, checkbox state,
  list/grid controls using actual no-result filter; no list-row overflow
  claim. Remaining one genuinely unproven Notes search empty owner (exact
  current vs real earlier comparison) plus partial/restricted/fallback/
  denied variants. Raw 86 ledger after first25 was 39 scoped/29 partial/
  5 missing/6 restricted/4 fallback/3 denied; extra desktop2 closes four
  specific control proof gaps, not all public API coverage.

Pending user five exact groups sent separately by root; do not apply without
specific assent. Continue no production releases or partial readiness claims.
