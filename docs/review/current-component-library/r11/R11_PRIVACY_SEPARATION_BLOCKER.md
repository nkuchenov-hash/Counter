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
