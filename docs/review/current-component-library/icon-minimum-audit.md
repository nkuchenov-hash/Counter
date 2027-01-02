# Visible icon size minimum: source-backed review

Baseline: 1ca001b7f1d83ef087ae707b36ba4a3e61e35fef. Review-only branch; no production merge/release.

AST scan: 328 app-owned render/size-related constructor sites excluding generated artwork lookup; 46 literal sub-20 argument occurrences (one map control had both Icon and IconButton size), 27 nonliteral sizing arguments.

Rule: visible UI glyph box ≥20 logical dp. 20 / 24 / 32 reference sizes match DS optical artwork QC. A glyph’s natural inner whitespace is not the box size. Keep larger known visual sizes, touch targets, text, font artwork, saved icon keys and colors; this is not a request to change all to one size.

## Explicit below 20

| Source | Widget/property | Before |
|---|---|---:|
| [lib/features/viktor/viktor_duration_review_dialog.dart:77](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/viktor/viktor_duration_review_dialog.dart#L77) | `Icon.size` | 16 |
| [lib/features/timeline/timeline_record_card.dart:184](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/timeline/timeline_record_card.dart#L184) | `CategoryGlyph.size` | 17 |
| [lib/features/timeline/timeline_record_card.dart:185](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/timeline/timeline_record_card.dart#L185) | `Icon.size` | 17 |
| [lib/features/timeline/timeline_morning_start.dart:482](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/timeline/timeline_morning_start.dart#L482) | `Icon.size` | 19 |
| [lib/features/timeline/timeline_morning_start.dart:554](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/timeline/timeline_morning_start.dart#L554) | `Icon.size` | 19 |
| [lib/features/timeline/timeline_helpers.dart:54](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/timeline/timeline_helpers.dart#L54) | `Icon.size` | 15 |
| [lib/features/timeline/timeline_continuous_history.dart:433](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/timeline/timeline_continuous_history.dart#L433) | `Icon.size` | 16 |
| [lib/features/stats/stats_visual_overview.dart:404](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/stats/stats_visual_overview.dart#L404) | `Icon.size` | 17 |
| [lib/features/stats/stats_visual_overview.dart:618](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/stats/stats_visual_overview.dart#L618) | `Icon.size` | 15 |
| [lib/features/shared/empty_state_placeholder.dart:71](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/shared/empty_state_placeholder.dart#L71) | `Icon.size` | 18 |
| [lib/features/shared/edit_sheet/sheet_time_picker.dart:32](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/shared/edit_sheet/sheet_time_picker.dart#L32) | `Icon.size` | 18 |
| [lib/features/shared/edit_sheet/editor_v45_chrome.dart:171](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/shared/edit_sheet/editor_v45_chrome.dart#L171) | `Icon.size` | 17 |
| [lib/features/shared/edit_sheet/editor_v45_chrome.dart:207](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/shared/edit_sheet/editor_v45_chrome.dart#L207) | `Icon.size` | 16 |
| [lib/features/shared/edit_sheet/editor_v45_chrome.dart:245](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/shared/edit_sheet/editor_v45_chrome.dart#L245) | `Icon.size` | 18 |
| [lib/features/settings/categories/category_icon_collection_preference.dart:317](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/settings/categories/category_icon_collection_preference.dart#L317) | `Icon.size` | 13 |
| [lib/features/settings/categories/category_editor_sheet.dart:366](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/settings/categories/category_editor_sheet.dart#L366) | `CategorySvgIcon.size` | 18 |
| [lib/features/settings/categories/category_editor_sheet.dart:665](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/settings/categories/category_editor_sheet.dart#L665) | `Icon.size` | 18 |
| [lib/features/profile/menu/life_os_settings_tabs_page.dart:797](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/profile/menu/life_os_settings_tabs_page.dart#L797) | `Icon.size` | 18 |
| [lib/features/planning/time_view/time_view_canvas.dart:226](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/planning/time_view/time_view_canvas.dart#L226) | `IconButton.iconSize` | 18 |
| [lib/features/paths/widgets/path_edit_sheet.dart:73](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/paths/widgets/path_edit_sheet.dart#L73) | `Icon.size` | 19 |
| [lib/features/paths/widgets/path_edit_sheet.dart:558](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/paths/widgets/path_edit_sheet.dart#L558) | `Icon.size` | 19 |
| [lib/features/paths/paths_page.dart:762](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/paths/paths_page.dart#L762) | `Icon.size` | 19 |
| [lib/features/notes/widgets/notes_library_production_shell.dart:910](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_library_production_shell.dart#L910) | `Icon.size` | 18 |
| [lib/features/notes/widgets/notes_library_production_shell.dart:989](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_library_production_shell.dart#L989) | `Icon.size` | 16 |
| [lib/features/notes/widgets/notes_folder_pane.dart:457](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_folder_pane.dart#L457) | `CategoryGlyph.size` | 16 |
| [lib/features/notes/widgets/notes_folder_pane.dart:464](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_folder_pane.dart#L464) | `Icon.size` | 16 |
| [lib/features/notes/widgets/notes_editor_screen.dart:468](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_editor_screen.dart#L468) | `Icon.size` | 18 |
| [lib/features/notes/widgets/notes_component_tools.dart:696](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_component_tools.dart#L696) | `Icon.size` | 18 |
| [lib/features/notes/widgets/notes_component_text_blocks.dart:235](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/notes_component_text_blocks.dart#L235) | `Icon.size` | 14 |
| [lib/features/notes/widgets/note_editor_block_widgets.dart:331](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/note_editor_block_widgets.dart#L331) | `Icon.size` | 14 |
| [lib/features/notes/widgets/note_editor_block_widgets.dart:591](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/note_editor_block_widgets.dart#L591) | `Icon.size` | 18 |
| [lib/features/notes/widgets/note_card.dart:484](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/note_card.dart#L484) | `Icon.size` | 13 |
| [lib/features/notes/widgets/note_card.dart:597](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/note_card.dart#L597) | `Icon.size` | 13 |
| [lib/features/notes/widgets/note_card.dart:682](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/widgets/note_card.dart#L682) | `Icon.size` | 18 |
| [lib/features/notes/notes_glm_surface.dart:229](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/notes_glm_surface.dart#L229) | `Icon.size` | 18 |
| [lib/features/notes/note_editor_page.dart:1651](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/features/notes/note_editor_page.dart#L1651) | `Icon.size` | 12 |
| [lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:182](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/plan_time_task_card/plan_time_task_card.dart#L182) | `IconButton.iconSize` | 18 |
| [lib/core/widgets/plan_time_task_card/plan_time_task_card.dart:183](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/plan_time_task_card/plan_time_task_card.dart#L183) | `Icon.size` | 18 |
| [lib/core/widgets/plan_time_task_card/plan_card_sections.dart:124](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/plan_time_task_card/plan_card_sections.dart#L124) | `Icon.size` | 12 |
| [lib/core/widgets/plan_time_task_card/plan_card_layouts.dart:471](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/plan_time_task_card/plan_card_layouts.dart#L471) | `Icon.size` | 13 |
| [lib/core/widgets/plan_time_task_card/plan_card_controls.dart:335](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/plan_time_task_card/plan_card_controls.dart#L335) | `Icon.size` | 18 |
| [lib/core/widgets/plan_card.dart:24](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/plan_card.dart#L24) | `Icon.size` | 15 |
| [lib/core/widgets/life_card.dart:542](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/life_card.dart#L542) | `Icon.size` | 13 |
| [lib/core/widgets/app_text_field.dart:219](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/app_text_field.dart#L219) | `Icon.size` | 18 |
| [lib/core/widgets/app_text_field.dart:298](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/core/widgets/app_text_field.dart#L298) | `Icon.size` | 18 |
| [lib/app/shell/shared/shell_chrome.dart:187](https://github.com/nkuchenov-hash/Counter/blob/1ca001b7f1d83ef087ae707b36ba4a3e61e35fef/lib/app/shell/shared/shell_chrome.dart#L187) | `Icon.size` | 17 |

## Nonliteral sizing references (baseline)

| Source | Widget/property | Expression |
|---|---|---|
| lib/features/shared/empty_state_placeholder.dart:38 | `Icon.size` | `iconSize` |
| lib/features/shared/edit_sheet/quill_toolbar_config.dart:12 | `QuillToolbarBaseButtonOptions.iconSize` | `kPlanningEditQuillToolbarIconSize` |
| lib/features/settings/categories/category_row_widget.dart:92 | `CategoryDepthLayout.addGlyphSize` | `28 * scale` |
| lib/features/settings/categories/category_row_widget.dart:104 | `CategoryDepthLayout.addGlyphSize` | `24 * scale` |
| lib/features/settings/categories/category_row_widget.dart:115 | `CategoryDepthLayout.addGlyphSize` | `20 * scale` |
| lib/features/settings/categories/category_row_widget.dart:216 | `CategoryGlyph.size` | `layout.iconBrowse` |
| lib/features/settings/categories/category_row_widget.dart:269 | `Icon.size` | `layout.addGlyphSize` |
| lib/features/notes/widgets/notes_editor_screen.dart:434 | `Icon.size` | `native ? 28 : 26` |
| lib/features/notes/widgets/notes_editor_screen.dart:558 | `Icon.size` | `NotesFigmaTokens.nativeNotesLayout(context) ? 26 : 19` |
| lib/features/notes/widgets/notes_editor_screen.dart:640 | `Icon.size` | `compact ? 18 : NotesFigmaTokens.nativeNotesLayout(context) ? 26 : 17` |
| lib/features/notes/widgets/notes_component_tools.dart:90 | `Icon.size` | `native ? NotesFigmaTokens.nativeToolbarIconSize : NotesFigmaTokens.toolbarIconSize` |
| lib/features/notes/widgets/notes_component_tools.dart:324 | `Icon.size` | `NotesFigmaTokens.toolbarIconSize` |
| lib/features/notes/widgets/note_card.dart:566 | `Icon.size` | `size >= 30 ? 18 : 13` |
| lib/core/widgets/plan_time_task_card/plan_card_sections.dart:188 | `Icon.size` | `size` |
| lib/core/widgets/plan_time_task_card/plan_card_controls.dart:123 | `Icon.size` | `widget.size * 0.56` |
| lib/core/widgets/plan_time_task_card/plan_card_controls.dart:282 | `Icon.size` | `PlanCardGeom.recurringIconSize` |
| lib/core/widgets/life_card.dart:443 | `Icon.size` | `density == LifeCardDensity.compact ? 17 : 20` |
| lib/core/widgets/chip_component.dart:174 | `Icon.size` | `large ? 34 : 26` |
| lib/core/widgets/chip_component.dart:407 | `Icon.size` | `large ? 24 : 18` |
| lib/core/widgets/app_icon_button.dart:168 | `Icon.size` | `_iconSize` |
| lib/core/widgets/app_icon_button.dart:170 | `IconButton.iconSize` | `_iconSize` |
| lib/core/widgets/app_button.dart:181 | `Icon.size` | `_iconSize` |
| lib/core/category_icon_system.dart:746 | `SvgPicture.string.width` | `size` |
| lib/core/category_icon_system.dart:746 | `SvgPicture.string.height` | `size` |
| lib/core/category_icon_system.dart:760 | `Icon.size` | `size` |
| lib/core/category_icon_system.dart:782 | `CategorySvgIcon.size` | `size` |
| lib/app/shell/phone/shell_bottom_navigation.dart:152 | `Icon.size` | `ShellCompactBottomNav._iconSize` |

## Resolved common owners and inherited dimensions

- AppButton S/M/L 16/18/20 → 20/20/20, existing capsule heights 32/44/48 unchanged. AppIconButton S/M/L glyph 18/20/24 → 20/20/24; existing hit geometry unchanged.
- AppTextField search prefix has two render branches with 18 → 20; 40dp prefix slot and 44dp outer height unchanged. Notes legacy search also 18 → 20, outer 42 unchanged.
- CategoryGlyph and CategorySvgIcon share one Fluent/SVG rendering implementation. Explicit size requests are clamped at render owner; SVG width/height and Fluent Icon size both use same token. AppTimezoneIcon and dynamic empty-state icon clamp caller sizes.
- CategoryDepthLayout scales 36/28/22 and 28/24/20 by 0.55–1.55, resulting possible sub-20. Clamp both real glyph fields; smallest 48dp tile retains icon and adapts label to one line only when its allotted height is insufficient for two.
- Recurring plan glyph 15 → 20; remove 1dp top padding in fixed 20dp title row. Plan/task metadata, category glyph, recurrence, warnings and clock were 12–19. Map IconButton uses explicit minimum and retains 28dp slot. Conflict indicator fits enlarged 20dp footer when real duration permits; otherwise existing 20dp title metadata rail keeps warning visible without overlap or shrinking the time block. The ordinary text-only 14dp footer height is unchanged when no warning. Checkbox custom check is min 20; animation pulses 1.0→1.10→1.0 (was .72→1), so it never shrinks the 20dp box in motion.
- Notes checked custom glyphs 12–18 →20; 20dp check box, 25/30/36dp note checkbox and 26dp menu slot remain. Bulk-selection marker was 18×18 with 12dp glyph; its noninteractive circle is 22×22, repositioned within same left gutter.
- Statistics session bar height <30dp (20 glyph + 8 padding + 2 border) retains label but no oversized/clipped icon; larger actual activity glyph 20. Chart color swatches/dots are not icons and were untouched.
- Collection grid selected 26dp glyph was overlaid with 13dp check; enlarging check makes it overlap central glyph in 45×45 tile. Owner previously requested simple soft selection without frame+check. Candidate removes check overlay and frame, retains existing 35% primaryContainer tint and Semantics.selected, same tile/hit geometry. Separate visual consent scope.
- Flutter SDK Material3 FilledButton, OutlinedButton, TextButton, ElevatedButton style defaults: iconSize 18.0; Chip default IconThemeData 18.0 for avatar/delete icons. App ThemeData changes only these inherited icon-size properties to shared minimum; explicit per-call sizes still audited. Actual widget tests then exposed the InputChip / FilterChip M3 hardcoded delete Icon(Icons.clear,size:18), independent of the global theme. Both production removable consumers (category tags and person relationships) now use shared AppRemovableChip with the already-pinned Fluent dismiss_24_regular artwork at the minimum. Real tag removal callback and semantics verified. Guard rejects new raw InputChip/FilterChip default delete icons. Default plain IconTheme fallback and IconButton 24, navigation 24, MenuItemButton 24, DropdownButton 24, FAB normal 24/large36. Ordinary theme colors unchanged.
- Quill toolbar config base iconSize=17, iconButtonFactor=1.42; pinned Flutter Quill 11.5.0 actual Icon size formula = base × factor = 24.14. This is not a 17dp rendered glyph and should not be visually enlarged. Source: toolbar/buttons/toggle_style_button.dart / colors and checklist buttons. Keep existing base and guard the product.
- Larger specialized custom timezone silhouettes, plan play painter 24×26, category watermarks ≥102.68dp, loading indicators and chart dots are distinct geometry (not small interactive icon glyphs). Generated Fluent catalog maps IconData; source font glyph artwork not a size request. Literal `TextStyle(fontSize:16)` and touch/control sizes remain untouched.

## Remaining limitations / verification contract

A source scan is not proof of every device’s painted box. Require actual widget render tests in both modes and focused Notes/Plan/settings regressions. Material internal checkbox/radio, choice-chip selection painter, native/platform glyphs and plugin-owned UI do not expose all per-mark dimensions through app code; treat these as host state/indicator geometry, not an app-owned `Icon` call. Arbitrary future constraining ancestors/FittedBox cannot be proven from AST alone. Decorative watermarks intentionally clip. Pinned Quill and Flutter-derived values are SDK-specific and should be rechecked on dependency upgrades. Audit gate catches source-owned explicit/derived expressions, not all host painter internals.

Do not merge or publish until owner visual review and required CI checks; no complete-app/physical-device claim.

## Checked exact candidate

- Branch: `review/min-icon20-2026-12-30`.
- HEAD: `6c03f0e6139df0d547d47cbe3e33f283e26116e8`, tree `3adf51a32ec27b35c57f13cd3ab5dffc09423f33` (54 changed paths).
- Final AST guard: **333 sites PASS**, three explicitly reviewed bounded/decorative expressions. Negative probe rejects literal16, conditional16 and unknown local size; source guard additionally rejects a raw InputChip/FilterChip onDeleted with no sized delete icon. The simple baseline/final inventory lists explicit render arguments; final literal <20 count: 0.
- Native candidate final 6/6 PASS: `test/icon_size_contract_test.dart` (portable) and review fixture `test/icon_minimum_review_test.dart`; actual render bounds >=20 across 320/390/1440 light and dark, inherited Material actions, SvgPicture/Fluent clamping, actual TagInputField removal, actual collection UI. Baseline identical fixture 4/4 PASS with legacy size expectation and original chip. Category icon pack suite 15/15 PASS (single untouched Fluent art, original keys, actual collection selected semantics without overlapping check), before final change of chip dismiss glyph only. Repository hygiene / structure-growth strict baseline PASS.
- Existing AppButton optical-offset/trailing/pressed patch is a separate review branch; this isolated candidate is exactly main baseline + icon-size patch, not combined with unrelated changes.
- Evidence: original native PNGs in each review fixture directory. Montage crops preserve original pixels without rescaling; captions outside the app. Plan title uses an existing raw TextStyle without font family and the headless tester displays fallback boxes; full original PNGs preserved, clean comparison crop shows actual warning, recurrence and menu at original pixels. This is a fixture environment limitation, not an asserted production font bug. Comparison source code is the same actual widgets; no mock UI.
- Raster ink in controlled search prefix crop: 48→50 thresholded pixels (13×13 bounding box both; nominal render size is 18→20). Small plus 28→44 pixels, 8×8→12×12 measured ink bounding box (nominal 16→20). Art optical whitespace means ink boxes are not logical widget boxes; do not claim identical line widths/paint coverage. Geometry tests use UI logical bounds, not these raster pixels.
- Collection retains the prior subtle tint strength (no added frame or check; actual selected semantics); stronger tint is an optional future visual change, not part of this verified candidate.
- No main or gh-pages mutation, no push, no app release, no user/account access. Physical Android and production Web full release remain unverified, require owner visual approval.

- Exact candidate full-lib analyzer completed in 92.9s: 0 errors, 135 warnings, 486 informational findings (warnings/infos not fatal per repo command; no baseline diagnostic count comparison).
