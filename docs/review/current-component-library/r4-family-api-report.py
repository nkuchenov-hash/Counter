from pathlib import Path
import json
from coverage import coverage
p=Path(__file__).parent
x=json.load(open(p/'family-matrix.json'))
context={
'CategoryGlyph':'Category-specific bound glyph with category data/store. Use real synthetic CategoryRule and existing picker/category host; do not read user preferences.',
'PlanCardWatermark':'Actual visual leaf; standalone can use its genuine category/icon input, or prove inside PlanTimeTaskCard surface.',
'AppSettingsShellBackScope':'Behavioral router wrapper, not visual primitive. Actual shell/back route fixture; no standalone fake rectangle.',
'PhoneShellFrame':'Whole shell template, actual shell and viewport/back/nav context with synthetic pages.',
'_CategoryBadge':'Private note-card composition, show genuine NoteCard fixture with category badge; not duplicate private design family.',
'TimeViewTagsRow':'Visual subcomponent in TimeView card; exercise through actual density/card tags or real row directly if standalone API exists.',
'_CheckboxModeButton':'Private notes production shell wrapper; actual notes library synthetic header/context.',
'_HtmlViewButton':'Private notes production shell wrapper; actual HTML notes context (no private notes data).',
'_NoteCardMenuButton':'Private NoteCard wrapper; genuine card overflow fixture.',
'PathOptionsButton':'Public actual path menu button; add actual standalone with synthetic action context.',
'_AxisLabel':'Private stats chart label; exercise actual chart with synthetic stats, no unrelated text clone.',
'_NewNoteButton':'Private Notes library wrapper; actual library shell fixture, not new button family.',
'PlanningSelectModeHeader':'Actual planning screen selection composition; show through synthetic planning selection fixture, one header role.',
'CalendarChromeHeader':'Actual calendar-specific heading composition; show real calendar fixture and its header variant.',
'_NotesLibraryHeader':'Private notes/list header; actual parent shell fixture.',
'_HtmlNotesHeader':'Private notes shell header; actual parent fixture.',
'_NotesListHeader':'Private notes library body header; actual parent fixture.',
'_CategoryTreePickerSheet.title':'Local role inside real sheet, not public class; actual showCategoryTreeSheet already calls new AppHeader.sheet, control heading only if public sheet API exposes it.',
'HeaderTimezoneQuickSwitcher':'Public context-dependent header action; use actual header synthetic timezone catalog, no profile access.',
'showTimezoneQuickPicker':'Actual modal function, add direct real launch/local result without changing profile.',
'CategoryIconCollectionPreference':'Actual picker collection preference component; delegated real isolated preview with synthetic data.',
'showCategoryIconPicker':'Actual public icon chooser function; delegated fixture (no production icon collection persistence).',
'_CalendarDayNumberBadge':'Private calendar cell role; delegated source-backed actual extracted/shared day-cell fixture; no imitation.'
}
for r in x['plan-card']['rows']:
 if not r['actualCase']:context[r['name']]='Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.'
priority={k:'P1' for k in x}
for k in 'plan-card TimelineRecordCard input button icon-button navigation-item switch-row selection-row value-row header section-card AppQuickEntryRow PlanCardTitleRow plan-controls plan-progress checkbox EditorV45Collapsible timezone-picker category-picker date-time-picker'.split():priority[k]='P0'
priority['icon-picker']=priority['day-cell']='P0 (delegated)'
for k in 'shell-page text-label EagerDayContentStrip divider'.split():priority[k]='P2'
props=set('AppButton AppTextField AppIconButton AppIconOnSurface PlanCardRecurringGlyph AppLoading CategoryChip PlanTimeTaskCard AppSettingsNavigationRow AppSettingsControlRow AppSettingsSwitchRow AppSettingsSelectionRow AppMenuActionTile TimezonePickerField PlanCardCheckbox AppTextModeTab CategorySvgIcon AppTimezoneIcon AppPhysicalDragVisual AppEmptyState AppErrorState PlanCardProgressSlot PlanCardProgressRow PlanCardFooterRow EditorV45TimeCard EditorV45TagStrip TimezonePickerOptionRow AppHeaderEditor PlanCardControlRail PhoneShellBottomNavigation ShellCompactBottomNav EagerDayContentStrip ShellSideNavItem TimelineRecordCard TimelineHeaderControls LazyIndexedStack AppSettingsSectionCard AppHeaderPage AppHeaderSection AppHeaderSheet EditorV45MetadataRow'.split())
def md(s):return str(s).replace('|','\\|').replace('\n',' ')
def path(r):
 q=r.get('proof') or {}
 return f"{q.get('file','—')}:{q.get('line','—')}" + (f" ({', '.join(r['routes'])})" if r['routes'] else '')
lines=['# R4 — audit of real visual families and playground properties',
'Read-only snapshot: component registry SHA256 4d1a79b4e527bbaaeb6ac8b69195e8c1e89fff3bf7c0ec7511f27ea69f25d335; harness source SHA256 9f0c47737a7175f3c8647ada0254d25bc657c47f9d1bb1a52244593fc728907a. Baseline source graph revision 1ca001b7; candidate actual constructor declarations reread from current isolated workspace (metadata may be stale, e.g. AppButton exact ink fields). No compilation or production modification in audit phase.',
'## Counts and methodological distinction',
'- 49 current ordinary families, 115 actual current classes (live-app, conditional-app, local-role-used). 80 classes have genuine actual Story.demo case and registry live=true; 35 current classes lack a direct case. 47/49 have at least one case; icon picker/day cell missing and delegated. 37/49 have a case for every current class, but **not** necessarily full supported visual property control.',
'- Only 41/80 real class cases have any explicit Story.props() controls; 39 do not. 17/47 supported families have zero explicit panels. A live direct interaction can still be valid without an extra property; static pure divider correctly has no property. Fixed arguments are not configurable, and callback that ignores a value or does nothing is not demonstrated behavior.',
'- Actual default gallery visualGroups(... onlyReference) returns 55 family groups from all visualReference rows. Six extras are unused/unreachable/preview-only references (AppTaskCard, AppHotkeyKeycaps, AppMicLevelBars, editor-shell, time-field, component-playground-page). Separate them from current application ordinary families; retain source/audit status if needed. Do not delete runtime code from this review.',
'- Actual family selector uses all registry live=true implementations, including some dead/unreachable variants (e.g. AppPhysicalDragSurface, TimeViewCompactTagPill, LifeCard). Current visual reference should show current real variants first; unused inventory if retained is explicitly separate. Private feature compositions and contextual internals must be shown through real parent fixtures; do not create misleading new standalone design families.',
'- No raw property options based on guessed implementation: use actual public visual properties, actual enum values and semantic palette, real interactive states. Internal controllers/keys/semantics/callback plumbing are evidence and tested behavior, not independent visible knobs. Typography remains semantic system, not arbitrary TextStyle/fontSize sliders.',
'## 49-family implementation matrix',
'| Priority / family | Actual default representative | Current live cases / current classes | Existing direct property panels | Main remaining scope |',
'|---|---|---:|---:|---|']
for k,f in x.items():
 live=[r for r in f['rows'] if r['actualCase']]
 missing='; '.join(f"{r['name']}: {coverage[r['name']][1]}" for r in live)
 if not live:missing='No actual case; delegated.'
 no=[r['name'] for r in f['rows'] if not r['actualCase']]
 if no:missing+='; contextual/direct uncovered: '+', '.join(no)
 lines.append(f"| {priority[k]} · {md(f['title'])} | {f['representative']} | {len(live)}/{len(f['rows'])} | {sum(r['name'] in props for r in live)} | {md(missing)} |")
lines+=['','## Constructor-level evidence: all 115 current source classes',
'For each actual case: current API field names from real candidate constructor, arguments actually passed in Story and what is really mutable. Parameters absent from case and fixed arguments are covered by explicit remaining scoping below. Complete argument expressions, exact source signatures and baseline route graph are in family-matrix.json (standalone read-only data, not UI).']
for k,f in x.items():
 lines+=['',f"### {f['title']} ({k}) — {priority[k]}"]
 for r in f['rows']:
  con=r['constructor'];actual=r['actualCase'];src=f"{r['source']}:{con['line'] if con else r['declLine']}"
  lines.append(f"- **{r['name']}** — {src}; actual consumer: {path(r)}; registry classification {r['usage']}.")
  if actual:
   lines += [f"  - Actual Story.demo line {actual['line']}; props panel: {'yes' if r['name'] in props else 'no'}. Public constructor: "+', '.join(con['params'] if con else [])+".",
    '  - Actually passed: '+', '.join(r['caseArgs'])+'. Not passed: '+(', '.join(r.get('unpassedParams',[])) or 'none')+'.',
    '  - Current real controls/interactions: '+coverage[r['name']][0],
    '  - Remaining/constraints: '+coverage[r['name']][1]]
  else:
   lines.append('  - No direct Story case, not independently interactive. '+context.get(r['name'],'Actual parent composition required; no fake visual clone.'))
lines += ['','## Immediate verified defects to patch first (review-only)',
'1. TimezonePickerField has current «Доступен» control but demo omits enabled; pass enabled and test actual disabled behavior. Add label control.',
'2. PlanCardProgressRow has fake «Выполняется»: remove from Row, keep actual isRunning on Slot; add real tracked/estimated/compact/track controls only.',
'3. CategoryChip icon toggle mislabels swapping two required IconData; use actual glyph selector or accurately name glyph choice, not absent icon. Expose actual variant/mode/state and semantic category color.',
'4. Actual PlanCard and PlanTimeTaskCard properties: full priority P0 above; fixture state must be independent (done vs selected vs running), actual context density/height, real callbacks/local data.',
'5. EditorV45Collapsible.collapsed currently unchangeable; add explicit switch bound to that actual parameter; no fake internal onTap API.',
'6. EditorV45TimeCard callbacks ignore actual selected time and add arbitrary minutes; wire actual callback results; date/time modal cases discard return; await result and use local fixture.',
'7. EditorV45TagStrip «Доступен» actually switches tags empty/nonempty; rename and expose actual catalogKnown/loading state; do not imply disabled support.',
'8. PlanCardCheckbox/ControlRail conflate isSelected and displayIsDone; separate real values and selection mode; selectors must invoke real callbacks.',
'9. AppSettingsSelectionRow, AppSettingsControlRow, AppSettingsSwitchRow, AppSettingsNavigationRow missing most subtitle/value/divider controls; wire real API and real enabled/selected data; distinguish row navigation vs control.',
'10. Context-only wrappers should never show fake standalone status. Registry can point from family to verified real composite fixture and describe source linkage in folded technical section.',
'']
(p/'family-matrix.md').write_text('\n'.join(lines))
print('report',len(lines),'lines',len((p/'family-matrix.md').read_bytes()),'bytes')
