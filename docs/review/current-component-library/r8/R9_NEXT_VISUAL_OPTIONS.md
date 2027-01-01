# R9 — конкретные визуальные варианты, ожидают согласования

Дата: 01.01.2027. База: проверенная R8, compiled app b3eff6c17205c3f34aa686e435ee9c0591d4ab18, source-identical test successor 3e03d20591ee1ad93700bcb1a7074936afe1ea81. [Текущий тестовый каталог R8](https://nkuchenov-hash.github.io/Counter/design-ideas/component-library/candidate-r8/?v=3a0b1068236a4294b824e06018da31d7477cb8bc). Это визуальные варианты на реальных Flutter widgets с синтетическими данными. Не R9 release; lib/registry проверенной R8 не изменены, main/Web/Android не выпущены. Отдельное согласование каждого показанного сценария необходимо.

## 1. Список планов: Body 16 вместо 10–12 dp

Обычная карточка с заметкой, категорией, временем и прогрессом использует 5 локальных мелких размеров: `lib/core/widgets/plan_time_task_card/plan_card_progress.dart:108,267,447`, `plan_card_sections.dart:67,118`. Предложение: тот же список, данные/действия, единая Body16/24, естественная высота заметки по фактическому переносу. В проверенном примере 320dp высота 155→193 (две строки заметки); 390/1440 155→177, без переполнения. 6/6 assertions: 320/390/1440 × light/dark, реальный tap callback. Сравнения: light `libfile_04aeb97a220481918558134daaa11cfd`, dark `libfile_bbcf8c2ebbb48191872ea0a6a27ad885`. Test-only `test/r9_plan_microtext_proposal_test.dart`, `test/r9_plan_microtext_fixture/`. Временные блоки не входят в утверждаемую геометрию: 48 диагностических отрисовок fixed height 56/68/106/147 без reported errors, но реальный `PlanTimeViewLayoutCalculator.baseHourHeightPx()` связан с измерением карточки; до изменения нужны отдельные geometry/time/drag tests. Не растягивать реальную длительность.

## 2. Месячный календарь: убрать разрывающиеся мелкие HH:mm

`lib/features/calendar/calendar_day_events.dart:54,68,98,141`: 12/13dp. В семи колонках мобильного месяца чистая ширина событий 29–36dp; даже 12dp сейчас ломает 13:00 на 2 строки. Предложение: в месяце на узком мобильном экране цветовые полоски категории + число скрытых событий Body16, время не показывается прямо в ячейке. Нажатие на событие открывает существующий редактор, день ведёт к существующим планам дня; desktop сохраняет существующие плашки с временем, Body16, видимых строк меньше и +N отражает число скрытых. 6/6 actual month tests 320/390/1440 × обе темы, real pointer tap/date callback, mouse/touch drag на соседнюю дату сохранены 09:00 / 5min; ruler/week proportional layout untouched. Узкие ячейки не гарантируют 44dp горизонтального hit target (7 колонок). Мобильное сравнение `libfile_4a784293ffec8191b92e320d59d2df0e`, desktop `libfile_6eb8bf6624f8819185a5133dc29ccc1d`. Fixtures: `test/r9_calendar_microtext_proposal_test.dart`, `test/r9_calendar_microtext_fixture/`.

## 3. Записи: верхний переключатель «Список / Статистика» при 320dp/200%

Сейчас заголовок второй вкладки выходит на 69dp за пределы. Вариант: существующие AppTextModeTab в компактном Wrap только mobile при реальной нехватке ширины. При обычном масштабе тот же один ряд; новый встроенный ввод/Старт, нижняя навигация (действующие 11dp/nav-only) не меняются. 8/8 real full shell tests 320/390 × light/dark × 100/200; 18 записей доступны, сохраняются IME submit/tap и 5 nav callbacks, scroll width unchanged; 8/8 normal IME open/closed frames pixel-identical. Сравнение `libfile_1e9ff8d9f0308191abb55546bbcf40f3`. Detached proposal `lib/features/timeline/timeline_header_controls.dart`, `test/r9_timeline_upper_tabs_proposal_test.dart`. Не прежний отклонённый перенос быстрого поля на отдельную строку.

## 4. Редактор при увеличении системного текста: отдельная нижняя панель

При 320/390dp/200%, клавиатура закрыта, существующая нижняя панель лежит поверх верхней области editor на 16dp. Проверенный вариант: при увеличении Body (scale>16, вне normal) использовать уже существующее поведение action dock как при открытой IME, вместо overlay. 200% prior header/footer overlap16dp → 50dp separation (320 header bottom610/action top660, 390 658/708). 16/16 real editor/save tests, normal/200, 320/390, both themes, IME on/off; actual scroll до tabbar, synthetic local save once с owner/title/30min preserved; ещё 4/4 normal light open/closed captures pixel-identical. Сравнение `libfile_f21f54c60c1c81918e8d9a75b28bfeb4`. Detached `lib/features/shared/timeline_record_edit_sheet.dart`, `test/r9_record_editor_max_font_proposal_test.dart`. Важно: это точечное доказательство отсутствия перекрытия, не финальный max-scale UX — на 200% слова кнопок по-прежнему разбиваются, видимая область Notes всего 46dp, остальные масштабы между 100 и 200 отдельно не тестировались. Можно отложить этот вариант, пока отдельно не согласована более удобная компоновка.

## 5. Каталог: понятные русские названия вместо классов и различимые контроллеры

29 реально используемых названий и 69 связанных display references меняются только в видимом каталоге: NotesChecklistBlock → Чек-лист, NoteCard → Карточка заметки, NotesTableBlock → Таблица, CalendarMonthGrid → Календарь месяца и т.д. Source/class IDs, actual graph, screen filters, components/behavior остаются неизменными. Технические имена доступны в существующем свёрнутом блоке и поиске. Сравнение `libfile_326e4b10b680819189d3ce177abd5d43`. Для стенда «Быстрый ввод» первый из двух контроллеров «Кнопка» переименовать в **«Позиция»** (В поле / Рядом), второй «Кнопка» сохраняется как настройка текста. При 390/1440 оба остаются горизонтальными, center.dy difference<2dp, actual placement callback confirmed. Сравнение `libfile_08f11a1912c081919916ffb44d038ed8`; длинный проверенный вариант «Расположение» `libfile_00ca54d3568c81919cb79b7a9f2a82ed` не рекомендуется, т.к. на 390 переносит контроллер вниз. 11/11 metadata + actual gallery/detail/search/filter/selector (320/390/1440, Notes/Records/Plans/Calendar match, Settings excluded), и 2/2 дополнительных с предпочтительным коротким названием. Проверена отсутствие обрезки трёх представительных новых заголовков, не универсальная проверка всех 29. Test-only `test/r9_catalog_names_proposal_test.dart`, `test/r9_catalog_names_proposal_fixture/`.

### Точная карта 29 названий

| Actual class / current name | New display title | Existing source |
|---|---|---|
| `SemicirclePlanningMenuOverlay` | Меню плана | `lib/features/planning/widgets/planning_menu_overlay.dart` |
| `PlanCardReorderSettle` | Перенос плана | `lib/features/planning/widgets/plan_card_reorder_settle.dart` |
| `PlanningTagGroupedList` | Планы по тегам | `lib/features/planning/widgets/planning_tag_grouped_list.dart` |
| `PlanningDayEmptyState` | День без планов | `lib/features/planning/widgets/planning_empty_states.dart` |
| `PlanningBulkBottomBar` | Действия с планами | `lib/features/planning/widgets/planning_bulk_bar.dart` |
| `PlanningQuickAddTagStrip` | Теги быстрого ввода | `lib/features/planning/widgets/planning_quick_add_strip.dart` |
| `PlanningQuickAddChrome` | Быстрый план | `lib/features/planning/widgets/planning_filter_controls.dart` |
| `PlanningCategoryGroupHeader` | Группа по категории | `lib/features/planning/widgets/planning_group_section.dart` |
| `PlanningGroupedReorderBucket` | Группа планов | `lib/features/planning/widgets/planning_group_section.dart` |
| `PlanningFrozenListEmptyState` | Пустой список планов | `lib/features/planning/widgets/planning_empty_states.dart` |
| `CalendarWeekCompactStrip` | Лента недели | `lib/features/calendar/calendar_week_grid.dart` |
| `CalendarMonthGrid` | Календарь месяца | `lib/features/calendar/calendar_month_grid.dart` |
| `CalendarWeekPlannerGrid` | Календарь недели | `lib/features/calendar/calendar_week_grid.dart` |
| `CalendarSelectedDayTaskPanel` | Планы дня | `lib/features/calendar/calendar_day_panel.dart` |
| `CalendarDayEventList` | События дня | `lib/features/calendar/calendar_day_events.dart` |
| `CalendarWeekTimeViewDrag` | Перенос события | `lib/features/calendar/calendar_week_timeview_drag.dart` |
| `ListsQuadraticChip` | Фильтр по категории | `lib/features/lists/lists_card.dart` |
| `ListsTagFilterChip` | Фильтр по тегу | `lib/features/lists/lists_filters.dart` |
| `NoteCard` | Карточка заметки | `lib/features/notes/widgets/note_card.dart` |
| `NotesTextBlock` | Текст заметки | `lib/features/notes/widgets/notes_component_text_blocks.dart` |
| `NotesListBlock` | Список | `lib/features/notes/widgets/notes_component_text_blocks.dart` |
| `NotesChecklistBlock` | Чек-лист | `lib/features/notes/widgets/notes_component_text_blocks.dart` |
| `NotesQuoteBlock` | Цитата | `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `NotesDividerBlock` | Разделитель | `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `NotesTableBlock` | Таблица | `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `NotesMediaBlock` | Медиа | `lib/features/notes/widgets/notes_component_media_blocks.dart` |
| `NotesAudioBlock` | Аудиозапись | `lib/features/notes/widgets/notes_component_media_blocks.dart` |
| `TagInputField` | Ввод тега | `lib/features/settings/categories/category_tag_input_field.dart` |
| `HotkeyCaptureDialog` | Сочетание клавиш | `lib/features/settings/voice/desktop_voice_settings_section.dart` |


## Evidence / ограничения / gate

49/49 isolated checks complete: 6 Plan list + 6 Month + 8 real Timeline + 16 actual editor + 11 catalogue + 2 short selector. Это не Android физическое устройство и не production; synthetic local save/mock outbox only. R8 lib/registry unchanged, exact HEAD 3e03d205. Основной архив 128 entries, ZIP integrity OK, `libfile_a9079e26cb748191af89f705c8836c0a`, SHA256 `cd04e42f6d87773fdaa62dcb00f0ad8b12796c78ccedd807fa62af643eb9a550`; дополнение preferred short selector `libfile_c4647506a93c81918e1830e21184032e`, SHA256 `e135c16e86912702f489a8706dd38462bf7ac5ac1cec4fe63eebcbf2e73f8493`.

Отдельно не применять без нового точного визуального согласования: tall Notes-grid at 200%; фактическая временная шкала PlanCard с Body16/сохранением duration, layout, drag; более удобная адаптация длинных слов/контролов full editor при 200%; три unresolved derived sites из R8 guard. Предыдущий nav 11dp исключительно navbar и одобренные неинтерактивные календарные/diagnostic исключения остаются. Приложение не выпускать до явного отдельного разрешения.
