# Read-only R8 catalogue naming audit — not an approved change

29 actual live entries still expose a raw implementation class as title and/or family title. These are not new R8 components; names should be made human-readable and class/source kept in folded details, after a concrete visual assent. Several implementation-specific wrappers may be family variants rather than separate visual components; verify semantics before relabeling. The existing newly-added AppQuickEntryRow playground currently shows two labels «Кнопка» (layout and label); the exact change proposal «Расположение» was auto-review denied, not applied. No source modifications in this audit.

| Actual class | Current title | Current family title | Actual owner file |
|---|---|---|---|
| `SemicirclePlanningMenuOverlay` | SemicirclePlanningMenuOverlay | SemicirclePlanningMenuOverlay | `lib/features/planning/widgets/planning_menu_overlay.dart` |
| `PlanCardReorderSettle` | PlanCardReorderSettle | PlanCardReorderSettle | `lib/features/planning/widgets/plan_card_reorder_settle.dart` |
| `PlanningTagGroupedList` | PlanningTagGroupedList | PlanningTagGroupedList | `lib/features/planning/widgets/planning_tag_grouped_list.dart` |
| `PlanningDayEmptyState` | PlanningDayEmptyState | PlanningDayEmptyState | `lib/features/planning/widgets/planning_empty_states.dart` |
| `PlanningBulkBottomBar` | PlanningBulkBottomBar | PlanningBulkBottomBar | `lib/features/planning/widgets/planning_bulk_bar.dart` |
| `PlanningQuickAddTagStrip` | PlanningQuickAddTagStrip | PlanningQuickAddTagStrip | `lib/features/planning/widgets/planning_quick_add_strip.dart` |
| `PlanningQuickAddChrome` | PlanningQuickAddChrome | PlanningQuickAddChrome | `lib/features/planning/widgets/planning_filter_controls.dart` |
| `PlanningCategoryGroupHeader` | PlanningCategoryGroupHeader | PlanningCategoryGroupHeader | `lib/features/planning/widgets/planning_group_section.dart` |
| `PlanningGroupedReorderBucket` | PlanningGroupedReorderBucket | PlanningGroupedReorderBucket | `lib/features/planning/widgets/planning_group_section.dart` |
| `PlanningFrozenListEmptyState` | PlanningFrozenListEmptyState | PlanningFrozenListEmptyState | `lib/features/planning/widgets/planning_empty_states.dart` |
| `CalendarWeekCompactStrip` | CalendarWeekCompactStrip | CalendarWeekCompactStrip | `lib/features/calendar/calendar_week_grid.dart` |
| `CalendarMonthGrid` | CalendarMonthGrid | CalendarMonthGrid | `lib/features/calendar/calendar_month_grid.dart` |
| `CalendarWeekPlannerGrid` | CalendarWeekPlannerGrid | CalendarWeekPlannerGrid | `lib/features/calendar/calendar_week_grid.dart` |
| `CalendarSelectedDayTaskPanel` | CalendarSelectedDayTaskPanel | CalendarSelectedDayTaskPanel | `lib/features/calendar/calendar_day_panel.dart` |
| `CalendarDayEventList` | CalendarDayEventList | CalendarDayEventList | `lib/features/calendar/calendar_day_events.dart` |
| `CalendarWeekTimeViewDrag` | CalendarWeekTimeViewDrag | CalendarWeekTimeViewDrag | `lib/features/calendar/calendar_week_timeview_drag.dart` |
| `ListsQuadraticChip` | ListsQuadraticChip | ListsQuadraticChip | `lib/features/lists/lists_card.dart` |
| `ListsTagFilterChip` | ListsTagFilterChip | ListsTagFilterChip | `lib/features/lists/lists_filters.dart` |
| `NoteCard` | NoteCard | NoteCard | `lib/features/notes/widgets/note_card.dart` |
| `NotesTextBlock` | NotesTextBlock | NotesTextBlock | `lib/features/notes/widgets/notes_component_text_blocks.dart` |
| `NotesListBlock` | NotesListBlock | NotesListBlock | `lib/features/notes/widgets/notes_component_text_blocks.dart` |
| `NotesChecklistBlock` | NotesChecklistBlock | NotesChecklistBlock | `lib/features/notes/widgets/notes_component_text_blocks.dart` |
| `NotesQuoteBlock` | NotesQuoteBlock | NotesQuoteBlock | `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `NotesDividerBlock` | NotesDividerBlock | Разделитель | `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `NotesTableBlock` | NotesTableBlock | NotesTableBlock | `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `NotesMediaBlock` | NotesMediaBlock | NotesMediaBlock | `lib/features/notes/widgets/notes_component_media_blocks.dart` |
| `NotesAudioBlock` | NotesAudioBlock | NotesAudioBlock | `lib/features/notes/widgets/notes_component_media_blocks.dart` |
| `TagInputField` | TagInputField | TagInputField | `lib/features/settings/categories/category_tag_input_field.dart` |
| `HotkeyCaptureDialog` | HotkeyCaptureDialog | HotkeyCaptureDialog | `lib/features/settings/voice/desktop_voice_settings_section.dart` |
