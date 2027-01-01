# Actual completeness acceptance — records first, all screens, no placeholder acceptance

User explicit correction 01.01.2027 22:19:33 UTC (02.01 MSK), Sentinel_763ce7b28c3c8191bc9823eb37fab3cc: «Нихуя не готово. Я захожу в экран записей. Мало того, что там уродство, расположенное не по порядку сверху до низа как в реальном приложении, так ещё и куча стендов готовится. Всё должно быть готово!!!!».

**The previous catalogue is not complete.** R10 only contains previously approved PlanCard and single-row tabs. A successful test of existing stands does not prove complete coverage. This work reopens the initial plan's full audit and acceptance gate; do not mark complete or release main until actual screen-by-screen visual confirmation and tests.

## Verified cause and scope

R10 frozen registry `78fa360177bb2ff97531f5207c4b02a436db0a71b108d34666621124137730af` has 274 declaration records, 126 live (125 direct +1 host-only), 148 nonlive. 51 ordinary visual reference families, 83 total live family IDs including context/internal; declaration count is not count of design components. `lib/component_library_main.dart:114–128` matches all records with screen key even when live false, `visualGroups` restricts reference families only on unfiltered atomic catalogue, `groupCard` falls back to first nonlive and `EntryCard` renders «Стенд готовится». Previous matrix iterated only live=true, so it was necessary but **not a complete admission test**. Per-screen sort put TimelineRecordCard/header before actual source order, then registry/group order; no ordered screen composition.

Raw current screen admission counts (source-derived registry grouping, before objective semantic classification; not all are actual independently meaningful visual families):

| Screen | Declaration records | Current family cards | Live declarations | Nonlive declarations | Entire placeholder groups |
|---|---:|---:|---:|---:|---:|
| Записи |42|39|25|17|16|
| Планы |78|55|45|33|19|
| Календарь |75|55|40|35|20|
| Заметки |75|67|22|53|46|
| Настройки |42|31|30|12|11|
| Профиль |46|38|29|17|16|
| Статистика |8|7|1|7|6|
| Общая навигация |10|9|7|3|3|
| Категории |20|16|14|6|5|
| Пути |26|21|17|9|7|
| Теги |15|14|12|3|3|
| Люди и связи |18|16|13|5|5|
| Заметки · настройки |13|11|12|1|1|
| Планирование · настройки |26|22|22|4|4|
| Вложенные настройки |34|27|26|8|7|
| Диагностика синхронизации |9|7|8|1|1|
| Гостевая заметка |1|1|0|1|1|
| Component Lab |61|38|37|24|9|
| Виктор |7|6|7|0|0|
| Wear |1|1|1|0|0|
| Каталог дизайн-системы |20|17|20|0|0|

Records missing 16 groups: ActivityDetailSheet, TimelineRecordSheetContent, TimelineSwipeWrapper, TimelinePage, MorningStartGate, TimelineDayCardList, MorningStartSheet, _MountedDaySlot, TimelineLazyRecordList, _TimeTile, NoteEditorPage, NotesEditorBlockItem, _NotesBlockHoldDragStartListener, _LocalNotesImagePreview, _NotesLeadingTextRow, _NotesCheckbox. CategoryGlyph also nonlive but grouped under existing icon live representative. Some are actual visible contextual components; some are internal lifecycle/layout/gesture wrappers that should have composition/host proof, not an independent visual card. Do not blanket-hide or mark them ready. No technical registry exposed to user, no dead code removal without source-confirmed absence of real consumer.

## Execution and acceptance checklist

1. **Actual Records screen first**: trace production shell/timeline sources and real synthetic Flutter runtime at390/1440, identify actual visible visual hierarchy top→bottom per normal route, list/statistics, empty/loading and conditional morning start; identify branching sheets/dialog/editor/note launched by actual controls in parent context. Map every semantic component family and meaningful presentation/context to actual source chain; keep underlying helper composition factual but do not expose nonvisual logic as fake stand. Use existing common widgets only. Prepare before→after actual screen-ordered catalogue view, genuine safe host route interactions and screenshots for explicit visual assent. No change until exact described approval.
2. **All declarations classify objectively**: production route reachability proof, actual declaration/constructor/state/consumer and visual-semantic ownership. Categorize independently visible semantic family/variant, meaningful contextual host, nonvisual private wrapper/helper, actual conditional/admin, genuinely dead or unresolved. Nonvisual implementations link to real owning composition or context, do not get fake visual card. Real used families cannot be hidden to improve counts. Confirm dead references and runtime conditions before any removal; no separate user-facing technical registry. Preserve graph route identity and actual evidence.
3. **Per-screen ordered composition for every screen**: Records → Plans → Calendar → Notes → Statistics → Settings/profile/subpages/categories/paths/tags/people → remaining navigation/cross-feature/admin/conditional routes. Order by actual runtime layout, with branch/context groups nested under the actual activating control/visible parent, not alphabetical class names or global family IDs. Same shared canonical library and screen map, no per-screen design systems. Cross-route editor/media controls must be reachable and real.
4. **Stand completion**: each visible semantic family and every meaningful variant has a real shared component playground or real feature/context host with isolated synthetic state, not fake screenshot or nonfunctional button. Inventory supported constructor parameters, visible variants, interactive states (normal/hover/pressed/focus/disabled/loading/selected/error), value mutation, keyboard/pointer, normal/responsive geometry and meaningful context. Mark unavailable real scenario explicitly in internal audit until resolved; never user-facing «Готовится» as completed result. Parameter coverage by actual API and real runtime callbacks, not raw code only.
5. **Typography**: user new explicit one Typography only, no separate Fonts, one Onest; actual source-backed named roles and sizes, direct role usage links, separate precise visual proposals for unresolved local roles; don't stamp arbitrary tokens approved. Existing scoped exceptions only. Cover all current direct source role refs and identify unresolved/dynamic, actual role samples verified. No fake typography components.
6. **Acceptance gate**: each screen actual ordered view rendered and clicked at320/390/1440 light/dark (system max text separately where required). Mandatory test iterates exact **all admitted semantic families/contexts**, regardless of prior live flag; no visible placeholder/unverified preview, no inaccessible route action, no unknown semantic omission, genuine real component links, no unsupported property or state falsely claimed. Include per-screen exact count of required/completed/missing and proof. Graph membership and ordering validated against production composition, all current data synthetic and strict no external requests/storage. Only after user visual approval apply exact candidates and do full native/browser/route safety checks. No production release without separate consent.

## Status
Records actual order/host fixture and independent full registry audit started. R10 approved scope broad native69/69 and source safety PASS; Web candidate verification ongoing. New compact calendar and typography proposal remain separate pending visual agreement. This plan is incomplete by design at this point; no false readiness claim.
