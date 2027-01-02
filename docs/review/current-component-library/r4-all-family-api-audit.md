# R4 — audit of real visual families and playground properties
Read-only snapshot: component registry SHA256 4d1a79b4e527bbaaeb6ac8b69195e8c1e89fff3bf7c0ec7511f27ea69f25d335; harness source SHA256 9f0c47737a7175f3c8647ada0254d25bc657c47f9d1bb1a52244593fc728907a. Baseline source graph revision 1ca001b7; candidate actual constructor declarations reread from current isolated workspace (metadata may be stale, e.g. AppButton exact ink fields). No compilation or production modification in audit phase.
## Counts and methodological distinction
- 49 current ordinary families, 115 actual current classes (live-app, conditional-app, local-role-used). 80 classes have genuine actual Story.demo case and registry live=true; 35 current classes lack a direct case. 47/49 have at least one case; icon picker/day cell missing and delegated. 37/49 have a case for every current class, but **not** necessarily full supported visual property control.
- Only 41/80 real class cases have any explicit Story.props() controls; 39 do not. 17/47 supported families have zero explicit panels. A live direct interaction can still be valid without an extra property; static pure divider correctly has no property. Fixed arguments are not configurable, and callback that ignores a value or does nothing is not demonstrated behavior.
- Actual default gallery visualGroups(... onlyReference) returns 55 family groups from all visualReference rows. Six extras are unused/unreachable/preview-only references (AppTaskCard, AppHotkeyKeycaps, AppMicLevelBars, editor-shell, time-field, component-playground-page). Separate them from current application ordinary families; retain source/audit status if needed. Do not delete runtime code from this review.
- Actual family selector uses all registry live=true implementations, including some dead/unreachable variants (e.g. AppPhysicalDragSurface, TimeViewCompactTagPill, LifeCard). Current visual reference should show current real variants first; unused inventory if retained is explicitly separate. Private feature compositions and contextual internals must be shown through real parent fixtures; do not create misleading new standalone design families.
- No raw property options based on guessed implementation: use actual public visual properties, actual enum values and semantic palette, real interactive states. Internal controllers/keys/semantics/callback plumbing are evidence and tested behavior, not independent visible knobs. Typography remains semantic system, not arbitrary TextStyle/fontSize sliders.
## 49-family implementation matrix
| Priority / family | Actual default representative | Current live cases / current classes | Existing direct property panels | Main remaining scope |
|---|---|---:|---:|---|
| P1 · Перетаскивание | AppHoldToReorderListener | 3/3 | 1 | AppHoldToReorderListener: Delay (use actual named preset/range), item count/content. index/key/child are fixture composition, not arbitrary controls.; AppReorderHandle: Tooltip and list order; fixture onReorder is a no-op, make it update the same sample list. index follows actual item position.; AppPhysicalDragVisual: verticalVelocity (drag phases), resizeAlignment and borderRadius from existing approved geometry presets; select actual child specimen. Do not invent physical states outside AppPhysicalCardPhase. |
| P1 · Перетаскиваемый список | AppReorderableList | 1/1 | 0 | AppReorderableList: Header/footer, item count/content, spacing/padding presets, drag handle variant, callbacks start/end. physics/primary/shrinkWrap are host integration; use actual scroll layouts rather than raw technical switches. |
| P1 · Иконка | CategorySvgIcon | 3/5 | 3 | AppTimezoneIcon: color semantic tint; no unrelated icon families.; CategorySvgIcon: Full actual CategoryIconStore picker (respect supportsFill); semantic app tint/color. SemanticLabel is accessibility, not visual.; PlanCardRecurringGlyph: All declared visual props covered; no arbitrary glyph/style controls.; contextual/direct uncovered: CategoryGlyph, PlanCardWatermark |
| P2 · Лента дней | EagerDayContentStrip | 1/1 | 1 | EagerDayContentStrip: Active/initial day and date count/content preview; show blocked reveal via actual canRevealDate/onRevealBlocked if used. physics/controller/drag callbacks are host integration, not styling. |
| P2 · Оболочка экрана | LazyIndexedStack | 2/4 | 1 | LazyIndexedStack: Use actual component examples as children and choose sample count/index. No custom visual appearance API.; AppSettingsPageBody: transparentBackground, content variants/length and real width/breakpoint; actual page shell fixture. No invented custom margins.; contextual/direct uncovered: AppSettingsShellBackScope, PhoneShellFrame |
| P1 · Границы видимого дня | PlanningTimelineBoundsSheet | 1/1 | 0 | PlanningTimelineBoundsSheet: embedded/standalone contexts, initialStart/End reset, actual title/helper/header/day markers. valueSummary format derived from selected real hours; do not make persistence callbacks fake. |
| P1 · Значок | AppIconOnSurface | 1/1 | 1 | AppIconOnSurface: Use full approved icon picker; all actual visual fields otherwise wired. Fixed art size/radius from shared component not user arbitrary. |
| P1 · Путь категории | CategoryBreadcrumb | 1/1 | 0 | CategoryBreadcrumb: breadcrumbPath text, theme/category accent, showPlate, optional leadingIcon using real glyph selector. |
| P1 · Метка / тег | CategoryChip | 1/2 | 1 | CategoryChip: Actual mode enum and variant compactCard/largePicker, color family, glyph selector, compactGlyphLayout, prominentVisuals, syntheticNoTagsMonochrome, editorInteraction. Rename misleading «Показывать иконку» (IconData required; no hide API) or show actual two glyph choices; all display modes available.; contextual/direct uncovered: _CategoryBadge |
| P1 · Полоса тегов | TagQuickPickStrip | 3/4 | 1 | TagQuickPickStrip: Actual tags count/content/color, selected via click, variant, prominentVisuals, externalSelectionRing, editorInteraction, fallbackColor; onReorder and onTagLongPress with actual local interactions where applicable.; PlanCardTagsRow: Change tag data and optional trailing real component, empty/list variants; no added visual API.; EditorV45TagStrip: Independent loading/catalogKnown/empty tags/selected; real retry/create local action. Current enabled label is wrong (no enabled param): rename to catalog content/availability or show real mode.; contextual/direct uncovered: TimeViewTagsRow |
| P0 · Карточка плана | PlanCard | 2/14 | 1 | PlanCard: All visual: title/category/tags/time/repeat/metadata through real PlanningTask, tracked/estimated progress, done, selection mode and independently selected, running, toggleDoneEnabled, real play/menu/long press, timelineBlock/interacting/conflict/timeLabel/blockHeight. Use actual list/time contexts and approved widths/schemas; no per-card arbitrary styling.; PlanTimeTaskCard: surface list/timeline/calendar, actual timelineVisualDensity/blockHeight/timelineFillHeight, done vs selected independent, selectMode, running, interacting, done availability, progress tracked/estimated, scheduleConflict, metaIcons, showFooterBreadcrumb/showProgressBar, time label, real play/select/menu/tap/longpress. Use actual density thresholds/contexts, no artificial variants.; contextual/direct uncovered: PlanCardBodyTapShell, PlanCardInvariantBody, PlanCardRailShell, TimeViewCompactLayout, TimeViewDensityBody, TimeViewMediumLayout, TimeViewMoreCompactLayout, TimeViewSmallLayout, TimeViewVerySmallLayout, TimelinePlanCardLarge, TimelinePlanCardMedium, TimelinePlanCardSmall |
| P0 · Флажок | PlanCardCheckbox | 1/1 | 1 | PlanCardCheckbox: selectMode independently, isSelected vs displayIsDone independently, onSelectToggle when selectMode, actual approved control size presets; avoid fake callback state. |
| P0 · Действия внутри карточки плана | PlanCardControlRail | 1/1 | 1 | PlanCardControlRail: Separate selected/done state, expandSpacer, controlSize only actual layouts; play, select and done callbacks independently. |
| P1 · Нижняя строка плана | PlanCardFooterRow | 1/1 | 1 | PlanCardFooterRow: categoryTrail and timeLabel text, categoryColor; actual empty/optional handling if field types allow. |
| P0 · Кнопка с иконкой | AppIconButton | 3/7 | 1 | PlanCardMenuButton: subtleBackground, actual size presets; onOpenMenu demonstrates actual canonical menu context using returned anchor. No fake generic menu contents.; PlanCardPlayButton: Enabled from nullable onPlay and actual size presets; actual press feedback; use parent real playback/running context for result, not invented selected state.; AppIconButton: Full approved Fluent glyph picker. Actual constructor visual API otherwise covered; no extra unsupported M3 variants.; contextual/direct uncovered: _CheckboxModeButton, _HtmlViewButton, _NoteCardMenuButton, PathOptionsButton |
| P0 · Прогресс плана | PlanCardProgressRow | 2/2 | 2 | PlanCardProgressRow: Remove running flag for Row (Slot only); independent estimated/tracked, categoryColor, compact, alwaysShowTrack, supported trackHeight presets.; PlanCardProgressSlot: Estimated seconds (nullable) and categoryColor, spacing actual shared preset; progress zero/partial/overrun states. |
| P2 · Текстовая метка | PlanCardTimeText | 3/4 | 0 | PlanCardTimeText: Editable label, empty/long values as real text data. No arbitrary font API.; AppBarLiveClock: textStyle optionally selects actual approved semantic roles (no custom sizes or component typography); time is real clock source, do not add fake editable clock value absent from API.; AppCompactSegmentLabel: Editable text, long/short. No font variant API.; contextual/direct uncovered: _AxisLabel |
| P0 · Название плана | PlanCardTitleRow | 1/1 | 0 | PlanCardTitleRow: Editable title, displayIsDone, hasRepeat, supported maxLines and real metaIcons (notes/checklist/parent etc). |
| P0 · Кнопка | AppButton | 1/2 | 1 | AppButton: Actual visual API covered; expand is alias of fullWidth, not separate duplicate; leadingInkInsets/trailingInkInsets are engineering metadata for custom art, not user style controls. Extend glyph picker to complete approved Fluent/Category choices, expose role not raw codepoint.; contextual/direct uncovered: _NewNoteButton |
| P0 · Быстрый ввод | AppQuickEntryRow | 1/1 | 0 | AppQuickEntryRow: hintText/actionLabel/actionIcon, loading, onAction enabled/disabled via nullable actual callback, onSubmitted actual local submission; text field directly editable, actual focus. |
| P0 · Строка переключателя | AppSettingsControlRow | 2/2 | 2 | AppSettingsControlRow: subtitle, genuine icon selection; value switch direct and real.; AppSettingsSwitchRow: subtitle; no leading icon API, do not invent one. |
| P0 · Строка выбора | AppSettingsSelectionRow | 2/2 | 2 | AppSettingsSelectionRow: subtitle, actual glyph selector instead of fixed folder; real tap selection.; TimezonePickerOptionRow: All declared visual props covered; no onTap API here (picker parent owns it). |
| P0 · Поле ввода | AppTextField | 1/1 | 1 | AppTextField: minLines (actual supported values, respect maxLines); semantic inlineTitleStyle roles only if exposed by actual context; onTap readOnly selector fixture and submit/action behavior; keyboardType/input formatters/suggestions/autocorrect/etc nonvisual behavior test, not artificial visual controls. Hide incompatible multiline lines when obscureText true or inlineTitle lacks ordinary error/label/chrome. |
| P1 · Вкладка | AppTextModeTab | 2/2 | 1 | AppCompactTextTab: editable text, inheritWeight; fontSize only actual approved semantic role/current usages, no arbitrary micro-text.; AppTextModeTab: Declared visual props covered; no disabled API (onTap required), do not pretend. |
| P0 · Заголовок | AppHeaderPage | 5/11 | 4 | AppHeaderSection: Select actual controls composition (none if actual API Widget supports empty, icon/button/actions); no variable title style.; AppHeaderPage: parentLabel (tooltip/accessibility), real optional actions list, standalone navigation return fixture. No header geometry overrides.; AppSettingsBreadcrumbBar: title/parentLabel, actions, bottom real tab/control if present, alignWithSettingsBody; actual back in host. Do not change pending glass.; AppHeaderEditor: contextLabel/contextTime, linked local onChanged/onSubmitted and actual close/back fixture. No separate duplicated editor style.; AppHeaderSheet: Declared visual props covered; actual simple header, no fake back icon.; contextual/direct uncovered: PlanningSelectModeHeader, CalendarChromeHeader, _NotesLibraryHeader, _HtmlNotesHeader, _NotesListHeader, _CategoryTreePickerSheet.title |
| P1 · Стеклянная поверхность | AppFrostedNavigationPanel | 2/2 | 0 | AppFrostedNavigationPanel: surfaceColor semantic role, actual nav content and light/dark/background fixture.; AppGlassEdgeFade: edge available enum, semantic surface color, real blurSigma presets, scrolling underlying content. Do not alter production glass/spacer. |
| P1 · Панель даты и времени | GlobalAppHeader | 1/1 | 0 | GlobalAppHeader: enabled, compact, date initial/change, foregroundColor semantic contrast, actual timezone context without accessing real profile. Live clock not editable absent API. |
| P0 · Выбор часового пояса | TimezonePickerField | 1/3 | 1 | TimezonePickerField: Pass enabled:enabled immediately; editable label; actual modal selection. No fake unavailable state.; contextual/direct uncovered: HeaderTimezoneQuickSwitcher, showTimezoneQuickPicker |
| P1 · Нижняя навигация | PhoneShellBottomNavigation | 2/2 | 2 | PhoneShellBottomNavigation: Use actual destination labels instead of raw numbers, allow supported viewport/breakpoint preview; no custom label/icon API.; ShellCompactBottomNav: Same real selected destination and responsive width; no duplicated artificial variants. |
| P0 · Переход в раздел | AppSettingsNavigationRow | 3/3 | 3 | ShellSideNavItem: editable label, real icon/selectedIcon variants via Fluent selector. No disabled API (callback required).; AppMenuActionTile: subtitle, destructive, actual leading glyph; local callback demonstration.; AppSettingsNavigationRow: editable value/subtitle, showDivider, real glyph selector. Actual navigation callback should show local route/child, not unseen selected toggle. |
| P1 · Выбор цветовой темы | AppSettingsThemeModePicker | 1/1 | 0 | AppSettingsThemeModePicker: saving state, actual value and optional localized label data; direct click remains live. |
| P0 (delegated) · Выбор иконки | CategoryIconCollectionPreference | 0/2 | 0 | No actual case; delegated.; contextual/direct uncovered: CategoryIconCollectionPreference, showCategoryIconPicker |
| P0 · Выбор категории | CategoryTreeBody | 4/4 | 0 | CategoryTreeBody: checkedCategoryIds/onCheckedChanged multiselect, expandSelectionPath/expandAll, selected id, showEditChrome/showPickerCreateChrome; genuine local callbacks add/edit/appearance on synthetic data only.; CategoryTreeFormField: enabled, label/hint semantic decoration, selected/empty via actual picker; no raw custom InputDecoration styling beyond canonical API.; showCategoryTreeSheet: initialCategoryId and showAllCategoriesRow, await result and update local selected fixture.; EditorV45CategoryRow: Selection/empty via real picker, display fallback data; no artificial appearance parameters; no fake editor actions. |
| P0 · Выбор даты и времени | showAppDateOnlyPicker | 3/3 | 0 | showAppDateOnlyPicker: initialDate, firstDate/lastDate, heading; await and display chosen value in actual local field, keep adaptive host.; showAppTimeOnlyPicker: initialTime/heading, await result and bind actual local value.; showOmniDateTimePickerDialog: initial/range/heading incl actual month-day sentinel range 2000-01-01..2000-12-31 if relevant; await result, real adaptive route. sourceRect is legacy ignored by current function, not an actual visual option. |
| P1 · Диалог подтверждения | showConfirmDialog | 1/1 | 0 | showConfirmDialog: title/body/confirmText/cancelText, destructive, barrierDismissible real behavioral option; await actual confirm/cancel local callback. |
| P1 · Действия редактора | EditorV45ActionOverlay | 3/3 | 0 | EditorV45ActionOverlay: visible toggle and actual action/content composition.; EditorV45Actions: primaryLabel, optional onCancel/onDelete/onStop presence and genuine local actions.; AppSettingsActionRow: Actual child action count/types/labels and responsive wrapping; child properties from each actual shared AppButton. |
| P0 · Сворачиваемый блок редактора | EditorV45Collapsible | 1/1 | 0 | EditorV45Collapsible: collapsed control wired directly; actual child specimen/content size; wrapper is state-driven, no invented internal onTap API. |
| P0 · Строка значения | EditorV45MetadataRow | 2/2 | 1 | EditorV45MetadataRow: value text (nullable? source type), glyph, nullable onTap/availability if actual API allows; real localized fixture action.; AppSettingsInfoRow: two editable text values. Read-only data row; no tap/disabled API, no fake states. |
| P1 · Карточка времени редактора | EditorV45TimeCard | 1/1 | 1 | EditorV45TimeCard: Respect actual picked callback value; start/end editable or null, fallbackDate, running/compact. Use real picker interactions. |
| P1 · Пустое состояние | AppEmptyState | 1/1 | 1 | AppEmptyState: icon selection, action actual label/type and nullable presence; local callback effect. Do not label presence as «disabled»: actual null hides CTA. |
| P1 · Ошибка | AppErrorState | 1/1 | 1 | AppErrorState: icon selection, retryLabel, nullable retry action presence, substantive retry local transition. No fake disabled visual. Actual error text role still bodyMedium14 in production source, separate DS migration. |
| P1 · Загрузка | AppLoading | 1/1 | 1 | AppLoading: color semantic tint. No enabled/selected variant API. |
| P1 · Сетка карточек | AppSettingsCardGrid | 1/1 | 0 | AppSettingsCardGrid: Actual child count (1–3+), child card types/content, viewport widths/breakpoints; no manual columns property if API doesn’t have one. |
| P1 · Нейтральная карточка | AppSettingsGridCard | 1/1 | 0 | AppSettingsGridCard: Optional title, subtitle, leading, trailing real action, child content family. Actual card has no arbitrary radius/spacing props. |
| P0 · Группа настроек | AppSettingsNavigationGroup | 2/2 | 1 | AppSettingsNavigationGroup: optional header, real row list count/variants/dividers and local route interactions; children composition, no local styling/spacing.; AppSettingsSectionCard: subtitle and actual child example choice/count; no custom radii. |
| P1 · Панель быстрого ввода записей | TimelineHeaderControls | 1/1 | 1 | TimelineHeaderControls: visibleDate, visibleIsFuture, inputActive, actual quick input/start/planning/past-day actions and live focus; no fake screens. |
| P0 · Карточка записи · обычная и активная | TimelineRecordCard | 1/1 | 1 | TimelineRecordCard: real VM title/subtitle/categoryPath/color, planned vs running vs completed, notes/checklist/parent/linked flags, currentActivityFromDate, synthetic raw record start/category/tags to show actual metadata and live timer; local edit/delete result. No production DB access. |
| P0 (delegated) · Ячейка даты | _CalendarDayNumberBadge | 0/1 | 0 | No actual case; delegated.; contextual/direct uncovered: _CalendarDayNumberBadge |
| P2 · Разделитель | NotesDividerBlock | 1/1 | 0 | NotesDividerBlock: No configurable public visual properties beyond key; complete standalone reference; no fake controls. |

## Constructor-level evidence: all 115 current source classes
For each actual case: current API field names from real candidate constructor, arguments actually passed in Story and what is really mutable. Parameters absent from case and fixed arguments are covered by explicit remaining scoping below. Complete argument expressions, exact source signatures and baseline route graph are in family-matrix.json (standalone read-only data, not UI).

### Перетаскивание (reorder) — P1
- **AppHoldToReorderListener** — lib/core/widgets/mouse_drag_scroll_behavior.dart:34; actual consumer: lib/features/paths/widgets/path_stage_card.dart:136 (Пути); registry classification live-app.
  - Actual Story.demo line 454; props panel: no. Public constructor: key, index, child, delay.
  - Actually passed: key, index, child. Not passed: delay.
  - Current real controls/interactions: No panel; real reorder list with drag delay default.
  - Remaining/constraints: Delay (use actual named preset/range), item count/content. index/key/child are fixture composition, not arbitrary controls.
- **AppReorderHandle** — lib/core/widgets/mouse_drag_scroll_behavior.dart:129; actual consumer: lib/core/widgets/mouse_drag_scroll_behavior.dart:105 (Пути); registry classification live-app.
  - Actual Story.demo line 466; props panel: no. Public constructor: key, index, tooltip.
  - Actually passed: index, tooltip. Not passed: none.
  - Current real controls/interactions: No panel; actual handle inside list.
  - Remaining/constraints: Tooltip and list order; fixture onReorder is a no-op, make it update the same sample list. index follows actual item position.
- **AppPhysicalDragVisual** — lib/core/widgets/life_card.dart:66; actual consumer: lib/features/planning/widgets/planning_list_helpers.dart:15; registry classification live-app.
  - Actual Story.demo line 455; props panel: yes. Public constructor: key, phase, progress, child, verticalVelocity, resizeAlignment, borderRadius.
  - Actually passed: phase, progress, child. Not passed: borderRadius, resizeAlignment, verticalVelocity.
  - Current real controls/interactions: phase selector; progress slider.
  - Remaining/constraints: verticalVelocity (drag phases), resizeAlignment and borderRadius from existing approved geometry presets; select actual child specimen. Do not invent physical states outside AppPhysicalCardPhase.

### Перетаскиваемый список (AppReorderableList) — P1
- **AppReorderableList** — lib/core/widgets/mouse_drag_scroll_behavior.dart:57; actual consumer: lib/features/paths/paths_page.dart:905 (Пути); registry classification live-app.
  - Actual Story.demo line 453; props panel: no. Public constructor: key, itemCount, itemKeyBuilder, itemBuilder, onReorder, dragLabelBuilder, dragHandleBuilder, header, footer, padding, spacing, physics, primary, shrinkWrap, onReorderStart, onReorderEnd.
  - Actually passed: itemCount, itemKeyBuilder, itemBuilder, onReorder, dragLabelBuilder. Not passed: dragHandleBuilder, footer, header, onReorderEnd, onReorderStart, padding, physics, primary, shrinkWrap, spacing.
  - Current real controls/interactions: No panel; actual reorder updates synthetic orderItems.
  - Remaining/constraints: Header/footer, item count/content, spacing/padding presets, drag handle variant, callbacks start/end. physics/primary/shrinkWrap are host integration; use actual scroll layouts rather than raw technical switches.

### Иконка (icon) — P1
- **CategoryGlyph** — lib/core/category_icon_system.dart:795; actual consumer: lib/features/settings/categories/category_list_view.dart:640 (Записи, Заметки, Категории, Пути); registry classification live-app.
  - No direct Story case, not independently interactive. Category-specific bound glyph with category data/store. Use real synthetic CategoryRule and existing picker/category host; do not read user preferences.
- **AppTimezoneIcon** — lib/core/widgets/app_timezone_icon.dart:8; actual consumer: lib/core/widgets/timezone_quick_picker.dart:152 (Профиль, Component Lab); registry classification live-app.
  - Actual Story.demo line 426; props panel: yes. Public constructor: timezoneKey, size, color, key.
  - Actually passed: timezoneKey, size. Not passed: color.
  - Current real controls/interactions: All real AppTimezoneIconKey values; 20/24/32 size.
  - Remaining/constraints: color semantic tint; no unrelated icon families.
- **CategorySvgIcon** — lib/core/category_icon_system.dart:758; actual consumer: lib/core/category_icon_system.dart:782 (Записи, Заметки, Категории, Пути, Настройки); registry classification live-app.
  - Actual Story.demo line 442; props panel: yes. Public constructor: key, selection, size, color, semanticLabel.
  - Actually passed: selection, size. Not passed: color, semanticLabel.
  - Current real controls/interactions: 6 glyph keys, 20/24/32 size, Regular/Filled.
  - Remaining/constraints: Full actual CategoryIconStore picker (respect supportsFill); semantic app tint/color. SemanticLabel is accessibility, not visual.
- **PlanCardRecurringGlyph** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:281; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_controls.dart:428 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 436; props panel: yes. Public constructor: displayIsDone.
  - Actually passed: displayIsDone. Not passed: none.
  - Current real controls/interactions: displayIsDone toggle.
  - Remaining/constraints: All declared visual props covered; no arbitrary glyph/style controls.
- **PlanCardWatermark** — lib/core/widgets/plan_time_task_card/plan_card_sections.dart:150; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:465 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual visual leaf; standalone can use its genuine category/icon input, or prove inside PlanTimeTaskCard surface.

### Лента дней (EagerDayContentStrip) — P2
- **EagerDayContentStrip** — lib/core/widgets/day_content_strip.dart:82; actual consumer: lib/features/timeline/timeline_view.dart:593 (Записи); registry classification live-app.
  - Actual Story.demo line 393; props panel: yes. Public constructor: key, screen, dates, initialIndex, activeIndex, itemBuilder, onIndexChanged, controller, physics, scrollLocked, onUserDragStart, onUserDragEnd, onScrollTick, canRevealDate, onRevealBlocked.
  - Actually passed: screen, dates, initialIndex, activeIndex, scrollLocked, itemBuilder, onIndexChanged. Not passed: canRevealDate, controller, onRevealBlocked, onScrollTick, onUserDragEnd, onUserDragStart, physics.
  - Current real controls/interactions: scrollLocked toggle; real swipe/index callback.
  - Remaining/constraints: Active/initial day and date count/content preview; show blocked reveal via actual canRevealDate/onRevealBlocked if used. physics/controller/drag callbacks are host integration, not styling.

### Оболочка экрана (shell-page) — P2
- **LazyIndexedStack** — lib/core/widgets/lazy_indexed_stack.dart:6; actual consumer: lib/app/shell/shared/shell_chrome.dart:254; registry classification live-app.
  - Actual Story.demo line 452; props panel: yes. Public constructor: key, index, children.
  - Actually passed: index, children. Not passed: none.
  - Current real controls/interactions: index 0/1 selector, children static 0/1.
  - Remaining/constraints: Use actual component examples as children and choose sample count/index. No custom visual appearance API.
- **AppSettingsShellBackScope** — lib/core/widgets/app_settings_breadcrumb_bar.dart:92; actual consumer: lib/features/settings/categories/category_list_view.dart:983 (Категории, Пути); registry classification live-app.
  - No direct Story case, not independently interactive. Behavioral router wrapper, not visual primitive. Actual shell/back route fixture; no standalone fake rectangle.
- **PhoneShellFrame** — lib/app/shell/phone/phone_shell_frame.dart:7; actual consumer: lib/app/shell/shared/shell_chrome.dart:289; registry classification live-app.
  - No direct Story case, not independently interactive. Whole shell template, actual shell and viewport/back/nav context with synthetic pages.
- **AppSettingsPageBody** — lib/core/widgets/app_settings_layout.dart:158; actual consumer: lib/features/profile/menu/life_os_settings_tabs_page.dart:822 (Настройки, Люди и связи, Профиль, Теги, Планирование · настройки, Заметки · настройки, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 413; props panel: no. Public constructor: key, children, transparentBackground.
  - Actually passed: children. Not passed: transparentBackground.
  - Current real controls/interactions: No panel; static two-text body.
  - Remaining/constraints: transparentBackground, content variants/length and real width/breakpoint; actual page shell fixture. No invented custom margins.

### Границы видимого дня (PlanningTimelineBoundsSheet) — P1
- **PlanningTimelineBoundsSheet** — lib/features/planning/settings/planning_timeline_bounds_sheet.dart:3; actual consumer: lib/features/profile/menu/life_os_planning_settings_page.dart:282 (Планирование · настройки); registry classification live-app.
  - Actual Story.demo line 467; props panel: no. Public constructor: key, initialStart, initialEnd, onBoundsChanged, title, helper, valueSummaryBuilder, prevDayMarker, nextDayMarker, header, embedded.
  - Actually passed: embedded, initialStart, initialEnd, onBoundsChanged, title, helper, valueSummaryBuilder, prevDayMarker, nextDayMarker. Not passed: header.
  - Current real controls/interactions: No panel; real range sliders live, callback writes start/end without setState.
  - Remaining/constraints: embedded/standalone contexts, initialStart/End reset, actual title/helper/header/day markers. valueSummary format derived from selected real hours; do not make persistence callbacks fake.

### Значок (icon-badge) — P1
- **AppIconOnSurface** — lib/core/widgets/app_settings_layout.dart:745; actual consumer: lib/features/profile/menu/life_os_planning_settings_page.dart:279 (Календарь, Заметки, Пути, Профиль, Планирование · настройки, Заметки · настройки); registry classification live-app.
  - Actual Story.demo line 409; props panel: yes. Public constructor: key, icon, accentFamily.
  - Actually passed: icon, accentFamily. Not passed: none.
  - Current real controls/interactions: six Fluent UI role glyphs; actual accent family including neutral.
  - Remaining/constraints: Use full approved icon picker; all actual visual fields otherwise wired. Fixed art size/radius from shared component not user arbitrary.

### Путь категории (CategoryBreadcrumb) — P1
- **CategoryBreadcrumb** — lib/core/widgets/chip_component.dart:48; actual consumer: lib/features/timeline/timeline_record_card.dart:179 (Записи); registry classification live-app.
  - Actual Story.demo line 427; props panel: no. Public constructor: key, breadcrumbPath, accentColor, showPlate, leadingIcon.
  - Actually passed: breadcrumbPath, accentColor. Not passed: leadingIcon, showPlate.
  - Current real controls/interactions: No panel; static Work > Project, blue.
  - Remaining/constraints: breadcrumbPath text, theme/category accent, showPlate, optional leadingIcon using real glyph selector.

### Метка / тег (badge) — P1
- **CategoryChip** — lib/core/widgets/chip_component.dart:133; actual consumer: lib/features/profile/tag_default_duration_settings_view.dart:241 (Планы, Календарь, Теги, Планирование · настройки, Component Lab); registry classification live-app.
  - Actual Story.demo line 428; props panel: yes. Public constructor: key, mode, label, color, icon, selected, onTap, compactGlyphLayout, variant, prominentVisuals, syntheticNoTagsMonochrome, editorInteraction.
  - Actually passed: mode, label, color, icon, selected, onTap. Not passed: compactGlyphLayout, editorInteraction, prominentVisuals, syntheticNoTagsMonochrome, variant.
  - Current real controls/interactions: mode selector, editable label, selected, availability; glyph toggle actually swaps briefcase/tag always non-null.
  - Remaining/constraints: Actual mode enum and variant compactCard/largePicker, color family, glyph selector, compactGlyphLayout, prominentVisuals, syntheticNoTagsMonochrome, editorInteraction. Rename misleading «Показывать иконку» (IconData required; no hide API) or show actual two glyph choices; all display modes available.
- **_CategoryBadge** — lib/features/notes/widgets/note_card.dart:468; actual consumer: lib/features/notes/widgets/note_card.dart:161 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private note-card composition, show genuine NoteCard fixture with category badge; not duplicate private design family.

### Полоса тегов (tag-strip) — P1
- **TagQuickPickStrip** — lib/core/widgets/chip_component.dart:465; actual consumer: lib/features/planning/widgets/planning_quick_add_strip.dart:46 (Планы, Component Lab); registry classification live-app.
  - Actual Story.demo line 429; props panel: no. Public constructor: key, tags, selected, onToggle, fallbackColor, variant, prominentVisuals, externalSelectionRing, editorInteraction, onReorder, onTagLongPress.
  - Actually passed: tags, selected, onToggle. Not passed: editorInteraction, externalSelectionRing, fallbackColor, onReorder, onTagLongPress, prominentVisuals, variant.
  - Current real controls/interactions: No panel; tap toggles selected items in real list.
  - Remaining/constraints: Actual tags count/content/color, selected via click, variant, prominentVisuals, externalSelectionRing, editorInteraction, fallbackColor; onReorder and onTagLongPress with actual local interactions where applicable.
- **PlanCardTagsRow** — lib/core/widgets/plan_time_task_card/plan_card_sections.dart:13; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:770 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 457; props panel: no. Public constructor: tags, trailing.
  - Actually passed: tags. Not passed: trailing.
  - Current real controls/interactions: No panel; static two tags.
  - Remaining/constraints: Change tag data and optional trailing real component, empty/list variants; no added visual API.
- **TimeViewTagsRow** — lib/core/widgets/plan_time_task_card/plan_card_tags.dart:9; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:452 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Visual subcomponent in TimeView card; exercise through actual density/card tags or real row directly if standalone API exists.
- **EditorV45TagStrip** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:230; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:965; registry classification live-app.
  - Actual Story.demo line 465; props panel: yes. Public constructor: key, tags, selected, loading, catalogKnown, onToggle, onRetry, onCreate.
  - Actually passed: tags, selected, loading, catalogKnown, onToggle, onRetry, onCreate. Not passed: none.
  - Current real controls/interactions: loading, enabled flag changes catalog to empty; actual toggle.
  - Remaining/constraints: Independent loading/catalogKnown/empty tags/selected; real retry/create local action. Current enabled label is wrong (no enabled param): rename to catalog content/availability or show real mode.

### Карточка плана (plan-card) — P0
- **PlanCard** — lib/core/widgets/plan_card.dart:39; actual consumer: lib/features/planning/widgets/planning_frozen_day_list.dart:51 (Планы, Component Lab); registry classification live-app.
  - Actual Story.demo line 432; props panel: no. Public constructor: key, task, planTrackedSeconds, planEstimatedSeconds, displayIsDone, selectMode, isSelected, highlightAsRunning, toggleDoneEnabled, onToggleDone, onBodyTap, onLongPress, onPlay, onOpenMenu, timelineBlock, timelineInteracting, timelineScheduleConflict, timelineTimeLabel, timelineBlockHeightPx.
  - Actually passed: task, planTrackedSeconds, planEstimatedSeconds, displayIsDone, selectMode, isSelected, highlightAsRunning, toggleDoneEnabled, onToggleDone, onBodyTap, onOpenMenu. Not passed: onLongPress, onPlay, timelineBlock, timelineBlockHeightPx, timelineInteracting, timelineScheduleConflict, timelineTimeLabel.
  - Current real controls/interactions: No panel; task/title fixed via generic state never exposed; toggle done live, onBodyTap/onOpenMenu no-op.
  - Remaining/constraints: All visual: title/category/tags/time/repeat/metadata through real PlanningTask, tracked/estimated progress, done, selection mode and independently selected, running, toggleDoneEnabled, real play/menu/long press, timelineBlock/interacting/conflict/timeLabel/blockHeight. Use actual list/time contexts and approved widths/schemas; no per-card arbitrary styling.
- **PlanCardBodyTapShell** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:450; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:721 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **PlanCardInvariantBody** — lib/core/widgets/plan_time_task_card/plan_card_progress.dart:133; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:865 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **PlanCardRailShell** — lib/core/widgets/plan_time_task_card/plan_card_progress.dart:301; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:854 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **PlanTimeTaskCard** — lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:29; actual consumer: lib/features/calendar/calendar_day_panel.dart:134 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 433; props panel: yes. Public constructor: key, task, density, timeLabel, surface, timelineVisualDensity, timelineBlockHeightPx, displayIsDone, selectMode, isSelected, highlightAsRunning, interacting, toggleDoneEnabled, planTrackedSeconds, planEstimatedSeconds, scheduleConflict, metaIcons, showFooterBreadcrumb, showProgressBar, timelineFillHeight, onToggleDone, onSelectToggle, onPlay, onOpenMenu, onTap, onLongPress.
  - Actually passed: task, density, timeLabel, displayIsDone, planTrackedSeconds, planEstimatedSeconds, onToggleDone, onTap. Not passed: highlightAsRunning, interacting, isSelected, metaIcons, onLongPress, onOpenMenu, onPlay, onSelectToggle, scheduleConflict, selectMode, showFooterBreadcrumb, showProgressBar, surface, timelineBlockHeightPx, timelineFillHeight, timelineVisualDensity, toggleDoneEnabled.
  - Current real controls/interactions: density selector; selected writes done, actual toggle; task content static.
  - Remaining/constraints: surface list/timeline/calendar, actual timelineVisualDensity/blockHeight/timelineFillHeight, done vs selected independent, selectMode, running, interacting, done availability, progress tracked/estimated, scheduleConflict, metaIcons, showFooterBreadcrumb/showProgressBar, time label, real play/select/menu/tap/longpress. Use actual density thresholds/contexts, no artificial variants.
- **TimeViewCompactLayout** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:352; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:105 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimeViewDensityBody** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:16; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:271 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimeViewMediumLayout** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:370; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:109 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimeViewMoreCompactLayout** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:331; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:101 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimeViewSmallLayout** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:313; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:97 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimeViewVerySmallLayout** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:297; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:93 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimelinePlanCardLarge** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:913; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:370 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimelinePlanCardMedium** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:820; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:344 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.
- **TimelinePlanCardSmall** — lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:661; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:300 (Планы, Календарь, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual PlanCard/PlanTimeTaskCard internal density/layout composition. Reach via real surface, width/height, density, selection and visual data; verify each actual branch through containing component. Do not invent 12 additional visual families or separate screen mockups.

### Флажок (checkbox) — P0
- **PlanCardCheckbox** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:12; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:701 (Планы, Календарь, Пути, Component Lab); registry classification live-app.
  - Actual Story.demo line 434; props panel: yes. Public constructor: selectMode, isSelected, displayIsDone, toggleDoneEnabled, onToggleDone, onSelectToggle, size.
  - Actually passed: selectMode, isSelected, displayIsDone, toggleDoneEnabled, onToggleDone. Not passed: onSelectToggle, size.
  - Current real controls/interactions: selected flag currently drives both isSelected and displayIsDone; availability toggle.
  - Remaining/constraints: selectMode independently, isSelected vs displayIsDone independently, onSelectToggle when selectMode, actual approved control size presets; avoid fake callback state.

### Действия внутри карточки плана (plan-controls) — P0
- **PlanCardControlRail** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:478; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_progress.dart:341 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 390; props panel: yes. Public constructor: showPlay, selectMode, isSelected, displayIsDone, toggleDoneEnabled, onToggleDone, onSelectToggle, onPlay, expandSpacer, controlSize.
  - Actually passed: showPlay, selectMode, isSelected, displayIsDone, toggleDoneEnabled, onToggleDone, onSelectToggle, onPlay. Not passed: controlSize, expandSpacer.
  - Current real controls/interactions: showPlay, selectMode, selected and enabled; selected also drives displayIsDone.
  - Remaining/constraints: Separate selected/done state, expandSpacer, controlSize only actual layouts; play, select and done callbacks independently.

### Нижняя строка плана (plan-footer) — P1
- **PlanCardFooterRow** — lib/core/widgets/plan_time_task_card/plan_card_sections.dart:90; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:742 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 459; props panel: yes. Public constructor: categoryTrail, timeLabel, scheduleConflict, categoryColor.
  - Actually passed: categoryTrail, timeLabel, scheduleConflict, categoryColor. Not passed: none.
  - Current real controls/interactions: scheduleConflict toggle.
  - Remaining/constraints: categoryTrail and timeLabel text, categoryColor; actual empty/optional handling if field types allow.

### Кнопка с иконкой (icon-button) — P0
- **PlanCardMenuButton** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:299; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:493 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 437; props panel: no. Public constructor: onOpenMenu, size, subtleBackground.
  - Actually passed: onOpenMenu. Not passed: size, subtleBackground.
  - Current real controls/interactions: No panel; callback only increments counter, menu not shown.
  - Remaining/constraints: subtleBackground, actual size presets; onOpenMenu demonstrates actual canonical menu context using returned anchor. No fake generic menu contents.
- **PlanCardPlayButton** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:148; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:489 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 435; props panel: no. Public constructor: onPlay, size.
  - Actually passed: onPlay. Not passed: size.
  - Current real controls/interactions: No panel; action toggles unseen selected variable.
  - Remaining/constraints: Enabled from nullable onPlay and actual size presets; actual press feedback; use parent real playback/running context for result, not invented selected state.
- **AppIconButton** — lib/core/widgets/app_icon_button.dart:42; actual consumer: lib/features/calendar/calendar_view.dart:631 (Записи, Планы, Календарь, Заметки, Категории, Пути, Настройки, Люди и связи, Профиль, Теги, Планирование · настройки, Заметки · настройки, Виктор, Component Lab, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 396; props panel: yes. Public constructor: key, icon, tooltip, onPressed, variant, size, shape, selected, loading.
  - Actually passed: icon, tooltip, onPressed, variant, size, shape, selected, loading. Not passed: none.
  - Current real controls/interactions: editable tooltip, variant, size, shape, six role glyphs, selected, loading, enabled; native interaction.
  - Remaining/constraints: Full approved Fluent glyph picker. Actual constructor visual API otherwise covered; no extra unsupported M3 variants.
- **_CheckboxModeButton** — lib/features/notes/widgets/notes_library_production_shell.dart:925; actual consumer: lib/features/notes/widgets/notes_library_production_shell.dart:786 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private notes production shell wrapper; actual notes library synthetic header/context.
- **_HtmlViewButton** — lib/features/notes/widgets/notes_library_production_shell.dart:885; actual consumer: lib/features/notes/widgets/notes_library_production_shell.dart:866 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private notes production shell wrapper; actual HTML notes context (no private notes data).
- **_NoteCardMenuButton** — lib/features/notes/widgets/note_card.dart:658; actual consumer: lib/features/notes/widgets/note_card.dart:164 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private NoteCard wrapper; genuine card overflow fixture.
- **PathOptionsButton** — lib/features/paths/widgets/path_edit_sheet.dart:49; actual consumer: lib/features/paths/paths_page.dart:913 (Пути); registry classification live-app.
  - No direct Story case, not independently interactive. Public actual path menu button; add actual standalone with synthetic action context.

### Прогресс плана (plan-progress) — P0
- **PlanCardProgressRow** — lib/core/widgets/plan_time_task_card/plan_card_progress.dart:360; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_progress.dart:103 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 461; props panel: yes. Public constructor: trackedSeconds, estimatedSeconds, categoryColor, compact, alwaysShowTrack, trackHeight.
  - Actually passed: trackedSeconds, estimatedSeconds, categoryColor. Not passed: alwaysShowTrack, compact, trackHeight.
  - Current real controls/interactions: slider level → trackedSeconds. A «running» flag is falsely displayed; row has no running input.
  - Remaining/constraints: Remove running flag for Row (Slot only); independent estimated/tracked, categoryColor, compact, alwaysShowTrack, supported trackHeight presets.
- **PlanCardProgressSlot** — lib/core/widgets/plan_time_task_card/plan_card_progress.dart:11; actual consumer: lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:260 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 460; props panel: yes. Public constructor: planTrackedSeconds, categoryColor, planEstimatedSeconds, isRunning, spacing.
  - Actually passed: planTrackedSeconds, planEstimatedSeconds, isRunning, categoryColor. Not passed: spacing.
  - Current real controls/interactions: slider tracked; running toggle actually passed.
  - Remaining/constraints: Estimated seconds (nullable) and categoryColor, spacing actual shared preset; progress zero/partial/overrun states.

### Текстовая метка (text-label) — P2
- **PlanCardTimeText** — lib/core/widgets/plan_time_task_card/plan_card_sections.dart:55; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_sections.dart:120 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 458; props panel: no. Public constructor: label.
  - Actually passed: label. Not passed: none.
  - Current real controls/interactions: No panel; constant 09:00—10:00.
  - Remaining/constraints: Editable label, empty/long values as real text data. No arbitrary font API.
- **AppBarLiveClock** — lib/core/widgets/app_bar_live_clock.dart:12; actual consumer: lib/core/widgets/global_app_header.dart:221 (Component Lab); registry classification live-app.
  - Actual Story.demo line 444; props panel: no. Public constructor: key, textStyle.
  - Actually passed: . Not passed: textStyle.
  - Current real controls/interactions: No panel; actual live clock.
  - Remaining/constraints: textStyle optionally selects actual approved semantic roles (no custom sizes or component typography); time is real clock source, do not add fake editable clock value absent from API.
- **AppCompactSegmentLabel** — lib/core/widgets/compact_nav_controls.dart:34; actual consumer: lib/features/stats/stats_view.dart:195 (Статистика); registry classification conditional-app.
  - Actual Story.demo line 419; props panel: no. Public constructor: key, text.
  - Actually passed: text. Not passed: none.
  - Current real controls/interactions: No panel; fixed «Сегмент».
  - Remaining/constraints: Editable text, long/short. No font variant API.
- **_AxisLabel** — lib/features/stats/stats_visual_overview.dart:687; actual consumer: lib/features/stats/stats_visual_overview.dart:560 (Статистика); registry classification conditional-app.
  - No direct Story case, not independently interactive. Private stats chart label; exercise actual chart with synthetic stats, no unrelated text clone.

### Название плана (PlanCardTitleRow) — P0
- **PlanCardTitleRow** — lib/core/widgets/plan_time_task_card/plan_card_controls.dart:386; actual consumer: lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:732 (Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 438; props panel: no. Public constructor: title, displayIsDone, hasRepeat, maxLines, metaIcons.
  - Actually passed: title, displayIsDone, hasRepeat, maxLines. Not passed: metaIcons.
  - Current real controls/interactions: No panel; hardcoded title/done/repeat/maxLines.
  - Remaining/constraints: Editable title, displayIsDone, hasRepeat, supported maxLines and real metaIcons (notes/checklist/parent etc).

### Кнопка (button) — P0
- **AppButton** — lib/core/widgets/app_button.dart:20; actual consumer: lib/features/calendar/calendar_view.dart:626 (Записи, Планы, Календарь, Категории, Пути, Настройки, Люди и связи, Профиль, Теги, Планирование · настройки, Виктор, Component Lab, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 395; props panel: yes. Public constructor: key, label, onPressed, variant, size, icon, leading, leadingInkInsets, trailingIcon, trailing, trailingInkInsets, loading, expand, fullWidth.
  - Actually passed: label, onPressed, variant, size, loading, icon, leading, trailingIcon, trailing, fullWidth. Not passed: expand, leadingInkInsets, trailingInkInsets.
  - Current real controls/interactions: Text, variant, S/M/L, independent leading/trailing glyph picker, normal/disabled/loading, content/full width. Real callback/hover/focus/press.
  - Remaining/constraints: Actual visual API covered; expand is alias of fullWidth, not separate duplicate; leadingInkInsets/trailingInkInsets are engineering metadata for custom art, not user style controls. Extend glyph picker to complete approved Fluent/Category choices, expose role not raw codepoint.
- **_NewNoteButton** — lib/features/notes/widgets/notes_library_production_shell.dart:970; actual consumer: lib/features/notes/widgets/notes_library_production_shell.dart:778 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private Notes library wrapper; actual library shell fixture, not new button family.

### Быстрый ввод (AppQuickEntryRow) — P0
- **AppQuickEntryRow** — lib/core/widgets/compact_nav_controls.dart:186; actual consumer: lib/features/calendar/calendar_day_panel.dart:217 (Записи, Планы, Календарь, Component Lab); registry classification live-app.
  - Actual Story.demo line 423; props panel: no. Public constructor: key, controller, focusNode, hintText, actionLabel, actionIcon, onAction, onSubmitted, loading.
  - Actually passed: controller, focusNode, hintText, actionLabel, actionIcon, onAction. Not passed: loading, onSubmitted.
  - Current real controls/interactions: No panel; editable input in specimen, fixed hint/actionLabel/actionIcon; action toggles invisible variable.
  - Remaining/constraints: hintText/actionLabel/actionIcon, loading, onAction enabled/disabled via nullable actual callback, onSubmitted actual local submission; text field directly editable, actual focus.

### Строка переключателя (switch-row) — P0
- **AppSettingsControlRow** — lib/core/widgets/app_settings_layout.dart:540; actual consumer: lib/features/profile/menu/life_os_planning_settings_page.dart:319 (Настройки, Профиль, Планирование · настройки, Заметки · настройки); registry classification live-app.
  - Actual Story.demo line 403; props panel: yes. Public constructor: key, title, value, onChanged, subtitle, leading.
  - Actually passed: title, leading, value, onChanged. Not passed: subtitle.
  - Current real controls/interactions: title, leading toggle, value switch and enabled.
  - Remaining/constraints: subtitle, genuine icon selection; value switch direct and real.
- **AppSettingsSwitchRow** — lib/core/widgets/app_settings_layout.dart:256; actual consumer: lib/features/settings/voice/desktop_voice_settings_section.dart:123 (Профиль); registry classification live-app.
  - Actual Story.demo line 404; props panel: yes. Public constructor: key, title, subtitle, value, onChanged.
  - Actually passed: title, value, onChanged. Not passed: subtitle.
  - Current real controls/interactions: title, value switch, enabled.
  - Remaining/constraints: subtitle; no leading icon API, do not invent one.

### Строка выбора (selection-row) — P0
- **AppSettingsSelectionRow** — lib/core/widgets/app_settings_layout.dart:961; actual consumer: lib/features/profile/menu/life_os_notes_settings_page.dart:121 (Пути, Настройки, Теги, Планирование · настройки, Заметки · настройки); registry classification live-app.
  - Actual Story.demo line 405; props panel: yes. Public constructor: key, title, selected, onTap, leading, subtitle.
  - Actually passed: title, leading, selected, onTap. Not passed: subtitle.
  - Current real controls/interactions: title, leading toggle, selected and enabled.
  - Remaining/constraints: subtitle, actual glyph selector instead of fixed folder; real tap selection.
- **TimezonePickerOptionRow** — lib/core/widgets/timezone_quick_picker.dart:361; actual consumer: lib/core/widgets/timezone_quick_picker.dart:238 (Профиль, Component Lab); registry classification live-app.
  - Actual Story.demo line 394; props panel: yes. Public constructor: key, entry, selected.
  - Actually passed: entry, selected. Not passed: none.
  - Current real controls/interactions: timezone entry from actual catalog, selected flag.
  - Remaining/constraints: All declared visual props covered; no onTap API here (picker parent owns it).

### Поле ввода (input) — P0
- **AppTextField** — lib/core/widgets/app_text_field.dart:18; actual consumer: lib/features/calendar/calendar_view.dart:337 (Записи, Планы, Календарь, Заметки, Категории, Настройки, Люди и связи, Профиль, Теги, Планирование · настройки, Виктор, Component Lab); registry classification live-app.
  - Actual Story.demo line 400; props panel: yes. Public constructor: key, controller, focusNode, hintText, labelText, errorText, textInputAction, textCapitalization, keyboardType, onChanged, onSubmitted, onEditingComplete, onTap, suffixIcon, prefixIcon, suffixText, enableSuggestions, showSearchIcon, variant, surface, inlineTitleStyle, obscureText, autofocus, enabled, readOnly, autocorrect, autofillHints, inputFormatters, minLines, maxLines, validator.
  - Actually passed: controller, focusNode, hintText, labelText, variant, surface, enabled, readOnly, errorText, obscureText, showSearchIcon, prefixIcon, suffixIcon, suffixText, validator, maxLines, onChanged. Not passed: autocorrect, autofillHints, autofocus, enableSuggestions, inlineTitleStyle, inputFormatters, keyboardType, minLines, onEditingComplete, onSubmitted, onTap, textCapitalization, textInputAction.
  - Current real controls/interactions: variant, normal/disabled/readOnly, value/hint/label/suffix/error, real focus, prefix/suffix glyphs, clear, validation, surface, obscure/search, multiline maxLines 3/6.
  - Remaining/constraints: minLines (actual supported values, respect maxLines); semantic inlineTitleStyle roles only if exposed by actual context; onTap readOnly selector fixture and submit/action behavior; keyboardType/input formatters/suggestions/autocorrect/etc nonvisual behavior test, not artificial visual controls. Hide incompatible multiline lines when obscureText true or inlineTitle lacks ordinary error/label/chrome.

### Вкладка (tab) — P1
- **AppCompactTextTab** — lib/core/widgets/compact_nav_controls.dart:70; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:733; registry classification live-app.
  - Actual Story.demo line 420; props panel: no. Public constructor: key, text, fontSize, inheritWeight.
  - Actually passed: text. Not passed: fontSize, inheritWeight.
  - Current real controls/interactions: No panel; fixed text.
  - Remaining/constraints: editable text, inheritWeight; fontSize only actual approved semantic role/current usages, no arbitrary micro-text.
- **AppTextModeTab** — lib/core/widgets/compact_nav_controls.dart:110; actual consumer: lib/features/timeline/timeline_header_controls.dart:58 (Записи, Планы); registry classification live-app.
  - Actual Story.demo line 421; props panel: yes. Public constructor: key, label, selected, onTap.
  - Actually passed: label, selected, onTap. Not passed: none.
  - Current real controls/interactions: editable label, selected toggle, real tap.
  - Remaining/constraints: Declared visual props covered; no disabled API (onTap required), do not pretend.

### Заголовок (header) — P0
- **AppHeaderSection** — lib/core/widgets/app_header.dart:22; actual consumer: lib/features/settings/categories/category_list_view.dart:931 (Записи, Категории, Пути); registry classification live-app.
  - Actual Story.demo line 422; props panel: yes. Public constructor: key, title, controls.
  - Actually passed: title, controls. Not passed: none.
  - Current real controls/interactions: editable title, fixed Add ghost controls.
  - Remaining/constraints: Select actual controls composition (none if actual API Widget supports empty, icon/button/actions); no variable title style.
- **AppHeaderPage** — lib/core/widgets/app_header.dart:14; actual consumer: lib/features/profile/menu/life_os_settings_tabs_page.dart:824 (Категории, Пути, Настройки, Люди и связи, Профиль, Теги, Планирование · настройки, Заметки · настройки, Виктор, Component Lab, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 416; props panel: yes. Public constructor: key, parentLabel, title, onBack, actions.
  - Actually passed: parentLabel, title, onBack. Not passed: actions.
  - Current real controls/interactions: editable title; back callback toggles invisible selected.
  - Remaining/constraints: parentLabel (tooltip/accessibility), real optional actions list, standalone navigation return fixture. No header geometry overrides.
- **AppSettingsBreadcrumbBar** — lib/core/widgets/app_settings_breadcrumb_bar.dart:13; actual consumer: lib/features/settings/people/people_settings_page_impl.dart:145 (Люди и связи, Профиль, Теги, Планирование · настройки, Заметки · настройки, Виктор, Component Lab, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 418; props panel: no. Public constructor: key, parentLabel, title, onBack, actions, bottom, alignWithSettingsBody.
  - Actually passed: parentLabel, title, onBack. Not passed: actions, alignWithSettingsBody, bottom.
  - Current real controls/interactions: No panel; fixed heading and 72 host, back toggles invisible selected.
  - Remaining/constraints: title/parentLabel, actions, bottom real tab/control if present, alignWithSettingsBody; actual back in host. Do not change pending glass.
- **AppHeaderEditor** — lib/core/widgets/app_header.dart:31; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:625; registry classification live-app.
  - Actual Story.demo line 447; props panel: yes. Public constructor: key, controller, onChanged, onClose, creating, writing, contextLabel, contextTime, onSubmitted.
  - Actually passed: controller, onChanged, onClose, creating, writing. Not passed: contextLabel, contextTime, onSubmitted.
  - Current real controls/interactions: creating and writing flags, directly editable real controller in header.
  - Remaining/constraints: contextLabel/contextTime, linked local onChanged/onSubmitted and actual close/back fixture. No separate duplicated editor style.
- **PlanningSelectModeHeader** — lib/features/planning/widgets/planning_select_mode_header.dart:9; actual consumer: lib/features/planning/planning_page.dart:1271 (Планы); registry classification live-app.
  - No direct Story case, not independently interactive. Actual planning screen selection composition; show through synthetic planning selection fixture, one header role.
- **CalendarChromeHeader** — lib/features/calendar/calendar_chrome_header.dart:15; actual consumer: lib/features/calendar/calendar_view.dart:559 (Календарь); registry classification live-app.
  - No direct Story case, not independently interactive. Actual calendar-specific heading composition; show real calendar fixture and its header variant.
- **_NotesLibraryHeader** — lib/features/lists/lists_view.dart:1059; actual consumer: lib/features/lists/lists_view.dart:952 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private notes/list header; actual parent shell fixture.
- **_HtmlNotesHeader** — lib/features/notes/widgets/notes_library_production_shell.dart:743; actual consumer: lib/features/notes/widgets/notes_library_production_shell.dart:143 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private notes shell header; actual parent fixture.
- **_NotesListHeader** — lib/features/notes/widgets/notes_library_body.dart:393; actual consumer: lib/features/notes/widgets/notes_library_body.dart:294 (Заметки); registry classification live-app.
  - No direct Story case, not independently interactive. Private notes library body header; actual parent fixture.
- **_CategoryTreePickerSheet.title** — lib/shared/categories/picker/category_tree_picker.dart:165; actual consumer: lib/shared/categories/picker/category_tree_picker.dart:56; registry classification local-role-used.
  - No direct Story case, not independently interactive. Local role inside real sheet, not public class; actual showCategoryTreeSheet already calls new AppHeader.sheet, control heading only if public sheet API exposes it.
- **AppHeaderSheet** — lib/core/widgets/app_header.dart:28; actual consumer: lib/shared/categories/picker/category_tree_picker.dart:56; registry classification local-role-used.
  - Actual Story.demo line 417; props panel: yes. Public constructor: key, title.
  - Actually passed: title. Not passed: none.
  - Current real controls/interactions: editable title.
  - Remaining/constraints: Declared visual props covered; actual simple header, no fake back icon.

### Стеклянная поверхность (glass) — P1
- **AppFrostedNavigationPanel** — lib/core/widgets/app_glass_edge_fade.dart:141; actual consumer: lib/app/shell/phone/shell_bottom_navigation.dart:80; registry classification live-app.
  - Actual Story.demo line 425; props panel: no. Public constructor: key, surfaceColor, child.
  - Actually passed: surfaceColor, child. Not passed: none.
  - Current real controls/interactions: No panel; fixed surfaceColor/child.
  - Remaining/constraints: surfaceColor semantic role, actual nav content and light/dark/background fixture.
- **AppGlassEdgeFade** — lib/core/widgets/app_glass_edge_fade.dart:13; actual consumer: lib/features/settings/categories/category_list_view.dart:885 (Категории, Настройки, Люди и связи, Профиль, Теги, Планирование · настройки, Заметки · настройки, Виктор, Component Lab, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 424; props panel: no. Public constructor: key, edge, surfaceColor, blurSigma.
  - Actually passed: edge, surfaceColor. Not passed: blurSigma.
  - Current real controls/interactions: No panel; fixed edge:top, surfaceColor and default blurSigma.
  - Remaining/constraints: edge available enum, semantic surface color, real blurSigma presets, scrolling underlying content. Do not alter production glass/spacer.

### Панель даты и времени (date-time-chrome) — P1
- **GlobalAppHeader** — lib/core/widgets/global_app_header.dart:144; actual consumer: lib/app/shell/shared/shell_chrome.dart:220 (Component Lab); registry classification live-app.
  - Actual Story.demo line 387; props panel: no. Public constructor: key, selectedDate, onDateSelected, enabled, compact, foregroundColor.
  - Actually passed: selectedDate, onDateSelected, compact, foregroundColor. Not passed: enabled.
  - Current real controls/interactions: No panel; actual date selection updates date; compact fixed true, color fixed.
  - Remaining/constraints: enabled, compact, date initial/change, foregroundColor semantic contrast, actual timezone context without accessing real profile. Live clock not editable absent API.

### Выбор часового пояса (timezone-picker) — P0
- **HeaderTimezoneQuickSwitcher** — lib/core/widgets/timezone_quick_picker.dart:17; actual consumer: lib/core/widgets/global_app_header.dart:223 (Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Public context-dependent header action; use actual header synthetic timezone catalog, no profile access.
- **TimezonePickerField** — lib/core/widgets/timezone_quick_picker.dart:104; actual consumer: lib/features/profile/profile_view.dart:432 (Профиль); registry classification live-app.
  - Actual Story.demo line 443; props panel: yes. Public constructor: key, currentTimezone, label, onSelected, enabled.
  - Actually passed: currentTimezone, label, onSelected. Not passed: enabled.
  - Current real controls/interactions: timezone selection changes tz, a «Доступен» control falsely unused in demo.
  - Remaining/constraints: Pass enabled:enabled immediately; editable label; actual modal selection. No fake unavailable state.
- **showTimezoneQuickPicker** — lib/core/widgets/timezone_quick_picker.dart:174; actual consumer: lib/core/widgets/timezone_quick_picker.dart:117 (Профиль, Component Lab); registry classification live-app.
  - No direct Story case, not independently interactive. Actual modal function, add direct real launch/local result without changing profile.

### Нижняя навигация (shell-mobile-nav) — P1
- **PhoneShellBottomNavigation** — lib/app/shell/phone/phone_shell_frame.dart:63; actual consumer: lib/app/shell/shared/shell_chrome.dart:305; registry classification live-app.
  - Actual Story.demo line 391; props panel: yes. Public constructor: key, viewportWidth, selectedIndex, onDestinationSelected.
  - Actually passed: viewportWidth, selectedIndex, onDestinationSelected. Not passed: none.
  - Current real controls/interactions: index choice (0..4), real navigation destination tap, viewport follows actual width.
  - Remaining/constraints: Use actual destination labels instead of raw numbers, allow supported viewport/breakpoint preview; no custom label/icon API.
- **ShellCompactBottomNav** — lib/app/shell/phone/shell_bottom_navigation.dart:15; actual consumer: lib/app/shell/phone/phone_shell_frame.dart:76; registry classification live-app.
  - Actual Story.demo line 392; props panel: yes. Public constructor: key, selectedIndex, onDestinationSelected, viewportWidth.
  - Actually passed: viewportWidth, selectedIndex, onDestinationSelected. Not passed: none.
  - Current real controls/interactions: same index choice and real tap.
  - Remaining/constraints: Same real selected destination and responsive width; no duplicated artificial variants.

### Переход в раздел (navigation-item) — P0
- **ShellSideNavItem** — lib/app/shell/desktop/shell_side_navigation.dart:110; actual consumer: lib/app/shell/desktop/shell_side_navigation.dart:39; registry classification live-app.
  - Actual Story.demo line 384; props panel: yes. Public constructor: icon, selectedIcon, label, selected, onTap.
  - Actually passed: icon, selectedIcon, label, selected, onTap. Not passed: none.
  - Current real controls/interactions: selected toggle and real tap; fixed Settings label/icon/selectedIcon same.
  - Remaining/constraints: editable label, real icon/selectedIcon variants via Fluent selector. No disabled API (callback required).
- **AppMenuActionTile** — lib/core/widgets/app_settings_layout.dart:582; actual consumer: lib/features/settings/categories/category_list_view.dart:564 (Заметки, Категории); registry classification live-app.
  - Actual Story.demo line 410; props panel: yes. Public constructor: key, title, onTap, subtitle, leading, destructive.
  - Actually passed: title, onTap, leading. Not passed: destructive, subtitle.
  - Current real controls/interactions: title, leading toggle, availability.
  - Remaining/constraints: subtitle, destructive, actual leading glyph; local callback demonstration.
- **AppSettingsNavigationRow** — lib/core/widgets/app_settings_layout.dart:438; actual consumer: lib/features/profile/menu/life_os_notes_settings_page.dart:208 (Календарь, Пути, Настройки, Профиль, Планирование · настройки, Заметки · настройки); registry classification live-app.
  - Actual Story.demo line 401; props panel: yes. Public constructor: key, title, onTap, subtitle, leading, value, showDivider, compact.
  - Actually passed: title, value, leading, onTap, compact. Not passed: showDivider, subtitle.
  - Current real controls/interactions: title, compact, leading toggle, availability; value fixed «10 мин».
  - Remaining/constraints: editable value/subtitle, showDivider, real glyph selector. Actual navigation callback should show local route/child, not unseen selected toggle.

### Выбор цветовой темы (AppSettingsThemeModePicker) — P1
- **AppSettingsThemeModePicker** — lib/core/widgets/app_settings_layout.dart:780; actual consumer: lib/features/profile/profile_view.dart:369 (Профиль); registry classification live-app.
  - Actual Story.demo line 414; props panel: no. Public constructor: key, value, lightLabel, darkLabel, systemLabel, onChanged, saving.
  - Actually passed: value, lightLabel, darkLabel, systemLabel, onChanged. Not passed: saving.
  - Current real controls/interactions: No panel; actual segmented selection changes fixture index.
  - Remaining/constraints: saving state, actual value and optional localized label data; direct click remains live.

### Выбор иконки (icon-picker) — P0 (delegated)
- **CategoryIconCollectionPreference** — lib/features/settings/categories/category_icon_collection_preference.dart:12; actual consumer: lib/features/profile/menu/life_os_settings_tabs_page.dart:408 (Настройки); registry classification live-app.
  - No direct Story case, not independently interactive. Actual picker collection preference component; delegated real isolated preview with synthetic data.
- **showCategoryIconPicker** — lib/features/settings/categories/category_icon_picker.dart:9; actual consumer: lib/features/settings/categories/category_editor_sheet.dart:347 (Категории); registry classification live-app.
  - No direct Story case, not independently interactive. Actual public icon chooser function; delegated fixture (no production icon collection persistence).

### Выбор категории (category-picker) — P0
- **CategoryTreeBody** — lib/shared/categories/tree/category_tree_body.dart:25; actual consumer: lib/features/paths/paths_page.dart:276 (Категории, Пути); registry classification live-app.
  - Actual Story.demo line 440; props panel: no. Public constructor: key, roots, selectedCategoryId, checkedCategoryIds, onCheckedChanged, expandSelectionPath, expandAll, onSelect, showEditChrome, showPickerCreateChrome, onPickerAddChild, onFullSettingsTap, onAppearanceTap, onAddChild.
  - Actually passed: roots, selectedCategoryId, onSelect, showEditChrome, expandAll. Not passed: checkedCategoryIds, expandSelectionPath, onAddChild, onAppearanceTap, onCheckedChanged, onFullSettingsTap, onPickerAddChild, showPickerCreateChrome.
  - Current real controls/interactions: No panel; actual select with synthetic roots, expandAll true, edit chrome false.
  - Remaining/constraints: checkedCategoryIds/onCheckedChanged multiselect, expandSelectionPath/expandAll, selected id, showEditChrome/showPickerCreateChrome; genuine local callbacks add/edit/appearance on synthetic data only.
- **CategoryTreeFormField** — lib/shared/categories/picker/category_tree_picker.dart:480; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:695; registry classification live-app.
  - Actual Story.demo line 441; props panel: no. Public constructor: key, value, onChanged, decoration, enabled.
  - Actually passed: value, onChanged, decoration. Not passed: enabled.
  - Current real controls/interactions: No panel; real picker changes category value, fixed decoration label.
  - Remaining/constraints: enabled, label/hint semantic decoration, selected/empty via actual picker; no raw custom InputDecoration styling beyond canonical API.
- **showCategoryTreeSheet** — lib/shared/categories/picker/category_tree_picker.dart:40; actual consumer: lib/features/settings/categories/category_list_view.dart:211 (Категории); registry classification live-app.
  - Actual Story.demo line 472; props panel: no. Public constructor: initialCategoryId, showAllCategoriesRow.
  - Actually passed: showAllCategoriesRow. Not passed: initialCategoryId.
  - Current real controls/interactions: No panel; real sheet launch, selected result ignored.
  - Remaining/constraints: initialCategoryId and showAllCategoriesRow, await result and update local selected fixture.
- **EditorV45CategoryRow** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:142; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:954; registry classification live-app.
  - Actual Story.demo line 464; props panel: no. Public constructor: key, value, display, onChanged.
  - Actually passed: value, display, onChanged. Not passed: none.
  - Current real controls/interactions: No panel; actual picker updates category and derived display.
  - Remaining/constraints: Selection/empty via real picker, display fallback data; no artificial appearance parameters; no fake editor actions.

### Выбор даты и времени (date-time-picker) — P0
- **showAppDateOnlyPicker** — lib/core/widgets/omni_date_time_picker_dialog.dart:40; actual consumer: lib/features/profile/menu/life_os_sync_status_page.dart:288 (Настройки); registry classification live-app.
  - Actual Story.demo line 469; props panel: no. Public constructor: context, initialDate, firstDate, lastDate, heading.
  - Actually passed: context, initialDate, firstDate, lastDate, heading. Not passed: none.
  - Current real controls/interactions: No panel; actual dialog launch, returns ignored.
  - Remaining/constraints: initialDate, firstDate/lastDate, heading; await and display chosen value in actual local field, keep adaptive host.
- **showAppTimeOnlyPicker** — lib/core/widgets/omni_date_time_picker_dialog.dart:55; actual consumer: lib/features/planning/settings/default_plan_times_settings_block.dart:76 (Записи, Настройки, Планирование · настройки); registry classification live-app.
  - Actual Story.demo line 470; props panel: no. Public constructor: context, initialTime, heading.
  - Actually passed: context, initialTime, heading. Not passed: none.
  - Current real controls/interactions: No panel; actual time picker launched at 09:00, result ignored.
  - Remaining/constraints: initialTime/heading, await result and bind actual local value.
- **showOmniDateTimePickerDialog** — lib/core/widgets/omni_date_time_picker_dialog.dart:15; actual consumer: lib/features/settings/people/people_person_editor.dart:174; registry classification live-app.
  - Actual Story.demo line 471; props panel: no. Public constructor: initial, firstDate, lastDate, sourceRect, heading.
  - Actually passed: initial, firstDate, lastDate, heading. Not passed: sourceRect.
  - Current real controls/interactions: No panel; actual combined sheet, date range fixed, result ignored.
  - Remaining/constraints: initial/range/heading incl actual month-day sentinel range 2000-01-01..2000-12-31 if relevant; await result, real adaptive route. sourceRect is legacy ignored by current function, not an actual visual option.

### Диалог подтверждения (showConfirmDialog) — P1
- **showConfirmDialog** — lib/core/widgets/confirm_dialog.dart:28; actual consumer: lib/features/profile/calendar_integrations/calendar_integrations_section.dart:76 (Профиль); registry classification live-app.
  - Actual Story.demo line 468; props panel: no. Public constructor: title, body, confirmText, cancelText, destructive, barrierDismissible.
  - Actually passed: title, body, confirmText. Not passed: barrierDismissible, cancelText, destructive.
  - Current real controls/interactions: No panel; real dialog launch fixed title/body and confirm text, result ignored.
  - Remaining/constraints: title/body/confirmText/cancelText, destructive, barrierDismissible real behavioral option; await actual confirm/cancel local callback.

### Действия редактора (editor-actions) — P1
- **EditorV45ActionOverlay** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:212; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:1008; registry classification live-app.
  - Actual Story.demo line 451; props panel: no. Public constructor: key, content, actions, visible.
  - Actually passed: visible, content, actions. Not passed: none.
  - Current real controls/interactions: No panel; visible fixed true, fixed child/actions.
  - Remaining/constraints: visible toggle and actual action/content composition.
- **EditorV45Actions** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:154; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:1009; registry classification live-app.
  - Actual Story.demo line 449; props panel: no. Public constructor: key, primaryLabel, onPrimary, onCancel, onDelete, onStop.
  - Actually passed: primaryLabel, onPrimary, onCancel. Not passed: onDelete, onStop.
  - Current real controls/interactions: No panel; fixed Save, cancel shown, callbacks no-op.
  - Remaining/constraints: primaryLabel, optional onCancel/onDelete/onStop presence and genuine local actions.
- **AppSettingsActionRow** — lib/core/widgets/app_settings_layout.dart:327; actual consumer: lib/features/settings/voice/desktop_voice_settings_section.dart:135 (Профиль); registry classification live-app.
  - Actual Story.demo line 408; props panel: no. Public constructor: key, children.
  - Actually passed: children. Not passed: none.
  - Current real controls/interactions: No panel; fixed two buttons.
  - Remaining/constraints: Actual child action count/types/labels and responsive wrapping; child properties from each actual shared AppButton.

### Сворачиваемый блок редактора (EditorV45Collapsible) — P0
- **EditorV45Collapsible** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:190; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:936; registry classification live-app.
  - Actual Story.demo line 450; props panel: no. Public constructor: key, collapsed, child.
  - Actually passed: collapsed, child. Not passed: none.
  - Current real controls/interactions: No panel; collapsed:selected default false, no toggle or direct interaction.
  - Remaining/constraints: collapsed control wired directly; actual child specimen/content size; wrapper is state-driven, no invented internal onTap API.

### Строка значения (value-row) — P0
- **EditorV45MetadataRow** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:121; actual consumer: lib/features/shared/timeline_record_edit_sheet.dart:465; registry classification live-app.
  - Actual Story.demo line 448; props panel: yes. Public constructor: key, icon, label, value, onTap.
  - Actually passed: icon, label, value, onTap. Not passed: none.
  - Current real controls/interactions: editable label; onTap action fixed enabled, icon/value fixed.
  - Remaining/constraints: value text (nullable? source type), glyph, nullable onTap/availability if actual API allows; real localized fixture action.
- **AppSettingsInfoRow** — lib/core/widgets/app_settings_layout.dart:287; actual consumer: lib/features/settings/voice/desktop_voice_settings_section.dart:131 (Профиль, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 406; props panel: no. Public constructor: key, label, value.
  - Actually passed: label, value. Not passed: none.
  - Current real controls/interactions: No panel; fixed label/value.
  - Remaining/constraints: two editable text values. Read-only data row; no tap/disabled API, no fake states.

### Карточка времени редактора (EditorV45TimeCard) — P1
- **EditorV45TimeCard** — lib/features/shared/edit_sheet/editor_v45_chrome.dart:35; actual consumer: lib/features/shared/planning_task_edit_sheet.dart:941; registry classification live-app.
  - Actual Story.demo line 463; props panel: yes. Public constructor: key, start, end, fallbackDate, onStart, onEnd, running, compact.
  - Actually passed: start, end, running, compact, onStart, onEnd. Not passed: fallbackDate.
  - Current real controls/interactions: running/compact controls; start/end fixed, callbacks disregard picked values and increment by 10/5min.
  - Remaining/constraints: Respect actual picked callback value; start/end editable or null, fallbackDate, running/compact. Use real picker interactions.

### Пустое состояние (AppEmptyState) — P1
- **AppEmptyState** — lib/core/widgets/app_state_views.dart:78; actual consumer: lib/features/paths/paths_page.dart:667 (Календарь, Заметки, Пути, Теги, Планирование · настройки, Component Lab); registry classification live-app.
  - Actual Story.demo line 398; props panel: yes. Public constructor: key, message, icon, action.
  - Actually passed: message, action. Not passed: icon.
  - Current real controls/interactions: editable message; availability toggles presence of CTA.
  - Remaining/constraints: icon selection, action actual label/type and nullable presence; local callback effect. Do not label presence as «disabled»: actual null hides CTA.

### Ошибка (AppErrorState) — P1
- **AppErrorState** — lib/core/widgets/app_state_views.dart:20; actual consumer: lib/features/timeline/timeline_view.dart:310 (Записи, Планы, Пути, Теги, Планирование · настройки, Component Lab); registry classification live-app.
  - Actual Story.demo line 399; props panel: yes. Public constructor: key, message, onRetry, retryLabel, icon.
  - Actually passed: message, onRetry, retryLabel. Not passed: icon.
  - Current real controls/interactions: editable message; availability toggles retry callback presence.
  - Remaining/constraints: icon selection, retryLabel, nullable retry action presence, substantive retry local transition. No fake disabled visual. Actual error text role still bodyMedium14 in production source, separate DS migration.

### Загрузка (AppLoading) — P1
- **AppLoading** — lib/core/widgets/app_loading.dart:31; actual consumer: lib/features/settings/people/people_settings_page_impl.dart:216 (Записи, Календарь, Заметки, Пути, Люди и связи, Профиль, Теги, Планирование · настройки, Wear, Component Lab); registry classification live-app.
  - Actual Story.demo line 397; props panel: yes. Public constructor: key, size, color.
  - Actually passed: size. Not passed: color.
  - Current real controls/interactions: size selector S/M/L semantic names actual enum; real spinner.
  - Remaining/constraints: color semantic tint. No enabled/selected variant API.

### Сетка карточек (card-grid) — P1
- **AppSettingsCardGrid** — lib/core/widgets/app_settings_layout.dart:336; actual consumer: lib/features/settings/people/people_sources_section.dart:308 (Люди и связи); registry classification live-app.
  - Actual Story.demo line 411; props panel: no. Public constructor: key, children.
  - Actually passed: children. Not passed: none.
  - Current real controls/interactions: No panel; fixed 2 cards.
  - Remaining/constraints: Actual child count (1–3+), child card types/content, viewport widths/breakpoints; no manual columns property if API doesn’t have one.

### Нейтральная карточка (neutral-card) — P1
- **AppSettingsGridCard** — lib/core/widgets/app_settings_layout.dart:363; actual consumer: lib/features/settings/people/people_sources_section.dart:348 (Люди и связи); registry classification live-app.
  - Actual Story.demo line 412; props panel: no. Public constructor: key, title, subtitle, leading, trailing, child.
  - Actually passed: title, leading, child. Not passed: subtitle, trailing.
  - Current real controls/interactions: No panel; fixed title leading and child.
  - Remaining/constraints: Optional title, subtitle, leading, trailing real action, child content family. Actual card has no arbitrary radius/spacing props.

### Группа настроек (section-card) — P0
- **AppSettingsNavigationGroup** — lib/core/widgets/app_settings_layout.dart:640; actual consumer: lib/features/profile/menu/life_os_planning_settings_page.dart:275 (Заметки, Категории, Настройки, Теги, Планирование · настройки, Заметки · настройки, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 402; props panel: no. Public constructor: key, children, header.
  - Actually passed: children. Not passed: header.
  - Current real controls/interactions: No panel; fixed four mixed rows; switch live, nav callback toggles invisible selected.
  - Remaining/constraints: optional header, real row list count/variants/dividers and local route interactions; children composition, no local styling/spacing.
- **AppSettingsSectionCard** — lib/core/widgets/app_settings_layout.dart:200; actual consumer: lib/features/settings/people/people_settings_page_impl.dart:276 (Настройки, Люди и связи, Профиль, Планирование · настройки, Диагностика синхронизации); registry classification live-app.
  - Actual Story.demo line 407; props panel: yes. Public constructor: key, title, subtitle, child.
  - Actually passed: title, child. Not passed: subtitle.
  - Current real controls/interactions: editable title, static child.
  - Remaining/constraints: subtitle and actual child example choice/count; no custom radii.

### Панель быстрого ввода записей (TimelineHeaderControls) — P1
- **TimelineHeaderControls** — lib/features/timeline/timeline_header_controls.dart:11; actual consumer: lib/features/timeline/timeline_view.dart:316 (Записи); registry classification live-app.
  - Actual Story.demo line 386; props panel: yes. Public constructor: key, showStatsView, visibleDate, visibleIsFuture, titleController, titleFocus, inputActive, onShowStatsViewChanged, onStart, onPlan, onNewTaskForPastDate.
  - Actually passed: showStatsView, visibleDate, visibleIsFuture, titleController, titleFocus, onShowStatsViewChanged, onStart, onPlan, onNewTaskForPastDate. Not passed: inputActive.
  - Current real controls/interactions: statistics flag controls real tab; editable quick entry directly. Date.now and visibleIsFuture false, inputActive fixed, onPlan/onNewTaskForPastDate no-op.
  - Remaining/constraints: visibleDate, visibleIsFuture, inputActive, actual quick input/start/planning/past-day actions and live focus; no fake screens.

### Карточка записи · обычная и активная (TimelineRecordCard) — P0
- **TimelineRecordCard** — lib/features/timeline/timeline_record_card.dart:16; actual consumer: lib/features/timeline/timeline_day_page.dart:265 (Записи); registry classification live-app.
  - Actual Story.demo line 385; props panel: yes. Public constructor: vm, currentActivityFromDate, onStop, onDelete, onEdit.
  - Actually passed: vm, onStop, onDelete, onEdit. Not passed: currentActivityFromDate.
  - Current real controls/interactions: active-record toggle, stop actual callback drops active; fixed title/subtitle/category and rawData empty; edit toggle, delete only active false.
  - Remaining/constraints: real VM title/subtitle/categoryPath/color, planned vs running vs completed, notes/checklist/parent/linked flags, currentActivityFromDate, synthetic raw record start/category/tags to show actual metadata and live timer; local edit/delete result. No production DB access.

### Ячейка даты (day-cell) — P0 (delegated)
- **_CalendarDayNumberBadge** — lib/features/calendar/calendar_month_grid.dart:280; actual consumer: lib/features/calendar/calendar_month_grid.dart:248 (Календарь); registry classification live-app.
  - No direct Story case, not independently interactive. Private calendar cell role; delegated source-backed actual extracted/shared day-cell fixture; no imitation.

### Разделитель (divider) — P2
- **NotesDividerBlock** — lib/features/notes/widgets/notes_component_structural_blocks.dart:94; actual consumer: lib/features/notes/widgets/note_editor_block_widgets.dart:437 (Component Lab); registry classification live-app.
  - Actual Story.demo line 389; props panel: no. Public constructor: key.
  - Actually passed: . Not passed: none.
  - Current real controls/interactions: No panel; actual static divider.
  - Remaining/constraints: No configurable public visual properties beyond key; complete standalone reference; no fake controls.

## Immediate verified defects to patch first (review-only)
1. TimezonePickerField has current «Доступен» control but demo omits enabled; pass enabled and test actual disabled behavior. Add label control.
2. PlanCardProgressRow has fake «Выполняется»: remove from Row, keep actual isRunning on Slot; add real tracked/estimated/compact/track controls only.
3. CategoryChip icon toggle mislabels swapping two required IconData; use actual glyph selector or accurately name glyph choice, not absent icon. Expose actual variant/mode/state and semantic category color.
4. Actual PlanCard and PlanTimeTaskCard properties: full priority P0 above; fixture state must be independent (done vs selected vs running), actual context density/height, real callbacks/local data.
5. EditorV45Collapsible.collapsed currently unchangeable; add explicit switch bound to that actual parameter; no fake internal onTap API.
6. EditorV45TimeCard callbacks ignore actual selected time and add arbitrary minutes; wire actual callback results; date/time modal cases discard return; await result and use local fixture.
7. EditorV45TagStrip «Доступен» actually switches tags empty/nonempty; rename and expose actual catalogKnown/loading state; do not imply disabled support.
8. PlanCardCheckbox/ControlRail conflate isSelected and displayIsDone; separate real values and selection mode; selectors must invoke real callbacks.
9. AppSettingsSelectionRow, AppSettingsControlRow, AppSettingsSwitchRow, AppSettingsNavigationRow missing most subtitle/value/divider controls; wire real API and real enabled/selected data; distinguish row navigation vs control.
10. Context-only wrappers should never show fake standalone status. Registry can point from family to verified real composite fixture and describe source linkage in folded technical section.
