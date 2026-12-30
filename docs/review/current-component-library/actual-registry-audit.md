# LIFE OS production component usage audit — 2026-12-30

Exact source revision: `1ca001b7f1d83ef087ae707b36ba4a3e61e35fef`. Registry snapshot: the then-published 294-row review index. Production checkout untouched. This is source evidence, not visual approval or runtime telemetry.

## Classification

- 532/532 production `lib/` Dart units resolved, 14,387 declaration nodes, 63,266 runtime-reference/ownership edges; 0 resolution errors, 0 file failures. All 18 named route bindings resolve to app-main reachable owners.
- 264 ordinary app-reachable entries: 247 widget declarations, 7 actual entry APIs, 10 tokens. These are resolved static paths, not a claim that each widget is visible for every account/viewport.
- 8 conditional widgets (Statistics, when actual Timeline shows Statistics); 1 admin-only widget (ComponentLabPage). The regular export section and its dialog share a source file with admin diagnostics, but are ordinary Settings components. Admin class scope is resolved by declaration owner, not file path.
- 7 widget declarations without another production runtime reference; 6 widget declarations have references only from unrooted static callers; 1 active local role (category picker title, not a standalone component); 7 explicitly missing components (not source declarations).
- 47 **existing visual families** have proven normal production usage. Default catalogue shows one representative per family; other visual variants can remain inside the family. Local source widgets, tokens, conditional/admin components and gaps are not automatically standalone default cards. The 214 source-family keys are not a visual component count.

## Inactive candidates (exclude from default catalogue; no code deleted)

| Declaration | Evidence |
|---|---|
| AppPhysicalDragSurface, AppTaskCard | No resolved external runtime references in app `lib/`; both in `lib/core/widgets/life_card.dart` |
| TimeViewResponsiveShell, TimeViewVerticalShell | No resolved external runtime references; `lib/core/widgets/plan_time_task_card/plan_card_layouts.dart` |
| TimeViewTagStack | No resolved external runtime references; `lib/core/widgets/plan_time_task_card/plan_card_tags.dart` |
| AppEditSheetSurface | No resolved external runtime references; `lib/features/shared/activity_detail_sheet.dart` |
| AppEditSheetTimeButton | No resolved external runtime references; `lib/features/shared/edit_sheet/sheet_time_picker.dart` |
| LifeCard | Only `AppTaskCard.build`, `lib/core/widgets/life_card.dart:427`; AppTaskCard unreferenced |
| TimeViewCompactTagPill | Only TimeViewTagStack.build, `lib/core/widgets/plan_time_task_card/plan_card_tags.dart:74`; wrapper unreferenced |
| TimeViewLeftControls | Only TimeViewVerticalShell.build, `lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:282`; wrapper unreferenced |
| AppHotkeyKeycaps | Only _HotkeyCard.build, `lib/features/settings/voice/desktop_voice_settings_desktop.dart:462`; old DesktopVoiceSettingsDesktopGrid not rooted |
| AppMicLevelBars | Old _MicrophoneCard.build at `lib/features/settings/voice/desktop_voice_settings_desktop.dart:611` and legacy DesktopVoiceCapsule.build at `lib/features/voice/desktop_voice_capsule.dart:108`; no ordinary app route proven |
| BacklogPlanCard | Only _ListsPageState._listsBacklogCard, `lib/features/lists/lists_view.dart:741,754`; method has no caller |

Seven no-reference candidates have additional conservative lexical no-external-occurrence evidence. Static unrooted references may still have native/external dynamic callers not represented in the analyzer graph; do not delete as part of this visual audit.

## Composition and screen links

276 registered widget/entry declarations, 733 unique resolved call-site forward relationships, reciprocal 733 reverse relationships. Exact source owners, path, line, call kind and lexical guards recorded; nested local wrappers are named separately. A Flutter widget class becomes reachable through real framework lifecycle and resolved createState ownership. Registry-to-registry composition stops at the child; screen map traverses this relationship graph while refusing to enter another screen root or unrelated data services. A source-only SDK primitive candidate (229 instances) is explicitly a syntactic audit finding, not another design component nor resolver-backed proof. Declared atoms can legitimately have no registered child. Every organism/template exposes real direct composition or an explicit absence of registered children; source-only local wrappers remain traceable for migration.

- Records: 24 source-backed registry declarations, including `TimelineSwipeWrapper`, `TimelineHeaderControls`, `TimelineLazyRecordList`, `TimelineRecordCard`, `AppQuickEntryRow`. Actual running card is a variant of `TimelineRecordCard`, not an invented class: `lib/features/timeline/timeline_day_page.dart:265` constructs it, `lib/features/timeline/timeline_record_card.dart:115` derives `isRunning` from `widget.vm.isCanonicalRunning` (state border/text/elevation later in the same file). Thus active/inactive are one card family.
- Settings: 25 registry declarations including navigation group/row, control/selection row, section card, back header, and the actual `LifeOsDataExportSection`; `LifeOsSettingsTabsPage` source construction evidence recorded for each.
- Plans 57, Calendar 57, Notes 55, Categories 19, Paths 25, People 17, Profile 37, Tags 16, Planning Settings 23, Notes Settings 11, Viktor 6, Statistics 8, Guest note 1, Wear 1, Component Lab 61, Sync Diagnostics 10. Conservative UI traversal; counts are registry declarations, not duplicate visual families nor a screenshot of every possible state.

## Reproduction and integration

- `bin/resolve_graph.dart`: Dart analyzer 9.0.0, `pubspec.yaml`/lock; resolves actual baseline source and records graph, type-only refs separate. Output `resolved-graph.json` (22 MB) and `resolved-progress.log`.
- `classify_registry.py`: reads frozen baseline graph and exact old registry; output `registry-usage.json` complete evidence and `registry-summary.json` counts/route proof. `preliminary_absence.py` is independent conservative absence scan.
- `compose_registry.py`: output `registry-composition.json` evidence and `registry-visibility.json` compact review metadata. Compact IDs are `lib/path::DeclarationName`, not line references. Map to candidate only by exact same source path/name; new/renamed/moved components require a new explicit audit. A new approved shared component may consolidate old members, but cannot simply inherit all statuses without checking its actual candidate callers.
- Runtime proof is resolved source reachability, not device execution. Type/import/doc/test/demo/self-consumer references not counted. Composition excludes data-service graph to avoid attributing unrelated screens; dynamic calls, inherited mixin dispatch and third-party internals may require targeted verification, so absence of a conservative per-screen edge does not prove a component never appears. SDK primitive matches are source-syntactic candidates and need human audit before migration. No production changes, deletion, merge or release performed.
