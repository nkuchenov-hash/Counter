# LIFE OS — инвентарь реально определённых компонентов, main 1ca001b7

Автоматический указатель файлов по точным идентификаторам Dart, не AST и не доказательство использования во всех состояниях. Считаем разные файлы вне Component Lab без файла определения. Включает imports/exports/references; **запреты ещё не накладывает**. Ручная сверка ключевых consumers и нормы — в сопровождающем отчёте.

| Символ | Definition | Файлов вне Lab | Примеры |
|---|---|---:|---|
| `AppSettingsPageBody` | `lib/core/widgets/app_settings_layout.dart` | 8 | `lib/features/profile/tag_default_duration_settings_view.dart`; `lib/features/profile/profile_view.dart` |
| `AppSettingsSectionCard` | `lib/core/widgets/app_settings_layout.dart` | 8 | `lib/features/profile/profile_view.dart`; `lib/features/settings/voice/desktop_voice_settings_section.dart` |
| `AppSettingsNavigationGroup` | `lib/core/widgets/app_settings_layout.dart` | 10 | `lib/features/profile/tag_settings_view.dart`; `lib/features/profile/tag_default_duration_settings_view.dart` |
| `AppSettingsNavigationRow` | `lib/core/widgets/app_settings_layout.dart` | 9 | `lib/features/paths/paths_page.dart`; `lib/features/calendar/calendar_view.dart` |
| `AppSettingsControlRow` | `lib/core/widgets/app_settings_layout.dart` | 5 | `lib/features/profile/settings/security_settings_section.dart`; `lib/features/profile/menu/life_os_sync_status_page.dart` |
| `AppSettingsSwitchRow` | `lib/core/widgets/app_settings_layout.dart` | 2 | `lib/features/settings/voice/desktop_voice_settings_section.dart`; `lib/features/settings/voice/desktop_voice_settings_desktop.dart` |
| `AppSettingsInfoRow` | `lib/core/widgets/app_settings_layout.dart` | 2 | `lib/features/settings/voice/desktop_voice_settings_section.dart`; `lib/features/profile/menu/life_os_sync_status_page.dart` |
| `AppSettingsActionRow` | `lib/core/widgets/app_settings_layout.dart` | 2 | `lib/features/settings/voice/desktop_voice_settings_section.dart`; `lib/features/settings/voice/desktop_voice_settings_desktop.dart` |
| `AppSettingsMenuIcon` | `lib/core/widgets/app_settings_layout.dart` | 6 | `lib/features/paths/paths_page.dart`; `lib/features/calendar/calendar_view.dart` |
| `AppSettingsSelectionRow` | `lib/core/widgets/app_settings_layout.dart` | 4 | `lib/features/profile/tag_settings_view.dart`; `lib/features/paths/paths_page.dart` |
| `AppSettingsGridCard` | `lib/core/widgets/app_settings_layout.dart` | 2 | `lib/features/settings/voice/desktop_voice_settings_desktop.dart`; `lib/features/settings/people/people_sources_section.dart` |
| `AppSettingsThemeModePicker` | `lib/core/widgets/app_settings_layout.dart` | 1 | `lib/features/profile/profile_view.dart` |
| `AppSettingsBackHeader` | `lib/core/widgets/app_settings_breadcrumb_bar.dart` | 4 | `lib/features/paths/paths_page.dart`; `lib/features/settings/categories/category_list_view.dart` |
| `AppSettingsBreadcrumbBar` | `lib/core/widgets/app_settings_breadcrumb_bar.dart` | 11 | `lib/features/viktor/viktor_chat_layout.dart`; `lib/features/profile/tag_settings_view.dart` |
| `AppSettingsShellBackScope` | `lib/core/widgets/app_settings_breadcrumb_bar.dart` | 2 | `lib/features/paths/paths_page.dart`; `lib/features/settings/categories/category_list_view.dart` |
| `AppMenuActionTile` | `lib/core/widgets/app_settings_layout.dart` | 2 | `lib/features/settings/categories/category_list_view.dart`; `lib/features/notes/widgets/notes_library_production_shell.dart` |
| `AppMenuIcons` | `lib/core/widgets/app_menu_icons.dart` | 9 | `lib/features/profile/menu/life_os_sync_status_page.dart`; `lib/features/profile/menu/life_os_settings_tabs_page.dart` |
| `AppControlTokens` | `lib/core/app_control_tokens.dart` | 6 | `lib/core/theme.dart`; `lib/features/settings/categories/category_tag_input_field.dart` |
| `AppButton` | `lib/core/widgets/app_button.dart` | 44 | `lib/shared/categories/picker/create_category_from_picker.dart`; `lib/features/voice/desktop_voice_correction_sheet.dart` |
| `AppIconButton` | `lib/core/widgets/app_icon_button.dart` | 22 | `lib/shared/categories/tree/category_tree_body.dart`; `lib/features/viktor/viktor_duration_review_dialog.dart` |
| `AppTextField` | `lib/core/widgets/app_text_field.dart` | 38 | `lib/shared/categories/picker/create_category_from_picker.dart`; `lib/shared/categories/picker/category_tree_picker.dart` |
| `AppQuickEntryRow` | `lib/core/widgets/compact_nav_controls.dart` | 3 | `lib/features/timeline/timeline_header_controls.dart`; `lib/features/calendar/calendar_day_panel.dart` |
| `AppCompactSegmentLabel` | `lib/core/widgets/compact_nav_controls.dart` | 1 | `lib/features/stats/stats_view.dart` |
| `AppCompactTextTab` | `lib/core/widgets/compact_nav_controls.dart` | 2 | `lib/features/shared/timeline_record_edit_sheet.dart`; `lib/features/shared/planning_task_edit_sheet.dart` |
| `AppTextModeTab` | `lib/core/widgets/compact_nav_controls.dart` | 2 | `lib/features/timeline/timeline_header_controls.dart`; `lib/features/planning/widgets/planning_filter_controls.dart` |
| `AppDesktopSectionControlRow` | `lib/core/widgets/compact_nav_controls.dart` | 3 | `lib/features/timeline/timeline_header_controls.dart`; `lib/features/paths/paths_page.dart` |
| `GlobalAppHeader` | `lib/core/widgets/global_app_header.dart` | 1 | `lib/app/shell/shared/shell_chrome.dart` |
| `ShellSideNavigation` | `lib/app/shell/desktop/shell_side_navigation.dart` | 1 | `lib/app/shell/desktop/desktop_shell_frame.dart` |
| `ShellCompactBottomNav` | `lib/app/shell/phone/shell_bottom_navigation.dart` | 1 | `lib/app/shell/phone/phone_shell_frame.dart` |
| `AppGlassEdgeFade` | `lib/core/widgets/app_glass_edge_fade.dart` | 4 | `lib/features/settings/categories/category_list_view.dart`; `lib/features/profile/menu/life_os_settings_tabs_page.dart` |
| `AppLoading` | `lib/core/widgets/app_loading.dart` | 15 | `lib/main.dart`; `lib/features/wear/wear_timer_screen.dart` |
| `AppEmptyState` | `lib/core/widgets/app_state_views.dart` | 4 | `lib/features/profile/tag_manager_page.dart`; `lib/features/paths/paths_page.dart` |
| `AppErrorState` | `lib/core/widgets/app_state_views.dart` | 5 | `lib/features/timeline/timeline_view.dart`; `lib/features/profile/tag_manager_page.dart` |
| `AppTaskCard` | `lib/core/widgets/life_card.dart` | 0 | нет найденных вне Lab |
| `LifeCard` | `lib/core/widgets/life_card.dart` | 0 | нет найденных вне Lab |
| `CategoryChip` | `lib/core/widgets/chip_component.dart` | 5 | `lib/features/profile/tag_settings_view.dart`; `lib/features/profile/tag_default_duration_settings_view.dart` |
| `TagQuickPickStrip` | `lib/core/widgets/chip_component.dart` | 2 | `lib/features/shared/edit_sheet/editor_v45_chrome.dart`; `lib/features/planning/widgets/planning_quick_add_strip.dart` |
| `PlanCard` | `lib/core/widgets/plan_card.dart` | 2 | `lib/features/planning/planning_page.dart`; `lib/features/planning/widgets/planning_frozen_day_list.dart` |
| `PlanTimeTaskCard` | `lib/core/widgets/plan_time_task_card/plan_time_task_card.dart` | 5 | `lib/features/calendar/calendar_task_group_sheet.dart`; `lib/features/calendar/calendar_day_panel.dart` |
| `showConfirmDialog` | `lib/core/widgets/confirm_dialog.dart` | 1 | `lib/features/profile/calendar_integrations/calendar_integrations_section.dart` |
| `showAppDateOnlyPicker` | `lib/core/widgets/omni_date_time_picker_dialog.dart` | 2 | `lib/features/planning/bulk_planning_edit_sheet.dart`; `lib/features/profile/menu/life_os_sync_status_page.dart` |
| `showAppTimeOnlyPicker` | `lib/core/widgets/omni_date_time_picker_dialog.dart` | 3 | `lib/features/timeline/timeline_morning_start.dart`; `lib/features/planning/time_view/time_view_search_delegate.dart` |
| `showOmniDateTimePickerDialog` | `lib/core/widgets/omni_date_time_picker_dialog.dart` | 3 | `lib/core/picker_entry_modes.dart`; `lib/features/shared/edit_sheet/sheet_time_picker.dart` |
| `showCategoryTreeSheet` | `lib/shared/categories/picker/category_tree_picker.dart` | 2 | `lib/features/lists/category_filter_tree_field.dart`; `lib/features/settings/categories/category_list_view.dart` |
| `CategoryTreeFormField` | `lib/shared/categories/picker/category_tree_picker.dart` | 1 | `lib/features/shared/planning_task_edit_sheet.dart` |
| `CategoryTreeBody` | `lib/shared/categories/tree/category_tree_body.dart` | 3 | `lib/shared/categories/picker/category_tree_picker.dart`; `lib/features/paths/paths_page.dart` |
| `showCategoryIconPicker` | `lib/features/settings/categories/category_icon_picker.dart` | 2 | `lib/features/settings/categories/category_editor_sheet.dart`; `lib/features/settings/categories/category_appearance_sheet.dart` |
| `CategoryIconCollectionPreference` | `lib/features/settings/categories/category_icon_collection_preference.dart` | 1 | `lib/features/profile/menu/life_os_settings_tabs_page.dart` |
| `CategoryIconStore` | `lib/core/category_icon_system.dart` | 5 | `lib/main.dart`; `lib/features/settings/categories/category_icon_picker.dart` |
| `PlanningTimelineBoundsSheet` | `lib/features/planning/settings/planning_timeline_bounds_sheet.dart` | 1 | `lib/features/profile/menu/life_os_planning_settings_page.dart` |
| `TimezonePickerField` | `lib/core/widgets/timezone_quick_picker.dart` | 1 | `lib/features/profile/profile_view.dart` |
| `showTimezoneQuickPicker` | `lib/core/widgets/timezone_quick_picker.dart` | 0 | нет найденных вне Lab |
| `NotesCanonicalEditor` | не найдено по этому имени | 0 | нет найденных вне Lab |
| `AppSheetScaffold` | не найдено по этому имени | 0 | нет найденных вне Lab |

## Кандидаты локальных примитивов в feature-коде

Количество файлов с constructor/call-like совпадением; не количество доказанных нарушений. Проверять resolved AST + реальную семантику UI.

| Примитив | Файлов | Примеры |
|---|---:|---|
| `TextStyle` | 45 | `lib/features/viktor/viktor_threads_ui.dart`; `lib/features/viktor/viktor_duration_review_dialog.dart`; `lib/features/viktor/viktor_duration_conflict_dialog.dart`; `lib/features/viktor/viktor_composer.dart` |
| `ListTile` | 22 | `lib/features/wear/wear_timer_screen.dart`; `lib/features/viktor/viktor_threads_ui.dart`; `lib/features/stats/stats_detail_tree.dart`; `lib/features/shared/timeline_record_edit_sheet.dart` |
| `SwitchListTile` | 11 | `lib/features/profile/profile_view.dart`; `lib/features/planning/bulk_planning_edit_sheet.dart`; `lib/features/lists/lists_filters.dart`; `lib/features/settings/people/people_sources_section.dart` |
| `DropdownButtonFormField` | 6 | `lib/features/viktor/viktor_chat_page.dart`; `lib/features/shared/planning_task_edit_sheet.dart`; `lib/features/lists/lists_filters.dart`; `lib/features/settings/notifications/unfilled_time_notifications_section.dart` |
| `DropdownMenu` | 3 | `lib/features/profile/profile_view.dart`; `lib/features/settings/voice/desktop_voice_settings_desktop.dart`; `lib/features/profile/menu/life_os_locale_timezone_section.dart` |
| `SegmentedButton` | 10 | `lib/features/stats/stats_view.dart`; `lib/features/lists/lists_filters.dart`; `lib/features/auth/auth_view.dart`; `lib/features/settings/people/people_settings_page_impl.dart` |
| `ChoiceChip` | 7 | `lib/features/timeline/timeline_morning_start.dart`; `lib/features/settings/categories/category_icon_picker.dart`; `lib/features/settings/categories/category_icon_collection_preference.dart`; `lib/features/profile/settings/context_awareness_settings_section.dart` |
| `FilterChip` | 3 | `lib/features/settings/people/people_person_editor.dart`; `lib/features/profile/menu/life_os_locale_timezone_section.dart`; `lib/features/planning/time_view/time_view_fixed_time_settings.dart` |
| `IconButton` | 26 | `lib/features/voice/desktop_voice_capsule.dart`; `lib/features/viktor/viktor_threads_ui.dart`; `lib/features/timeline/timeline_record_card.dart`; `lib/features/shared/planning_task_edit_sheet.dart` |
| `ElevatedButton` | 0 | — |
| `FilledButton` | 17 | `lib/features/wear/wear_timer_screen.dart`; `lib/features/timeline/timeline_record_card.dart`; `lib/features/timeline/timeline_morning_start.dart`; `lib/features/shared/planning_task_edit_sheet.dart` |
| `OutlinedButton` | 7 | `lib/features/shared/empty_state_placeholder.dart`; `lib/features/auth/auth_view.dart`; `lib/features/shared/edit_sheet/sheet_time_picker.dart`; `lib/features/shared/edit_sheet/editor_v45_chrome.dart` |
| `TextButton` | 26 | `lib/features/wear/wear_timer_screen.dart`; `lib/features/timeline/timeline_record_card.dart`; `lib/features/timeline/timeline_morning_start.dart`; `lib/features/shared/planning_task_edit_sheet.dart` |
| `TextField` | 6 | `lib/features/viktor/viktor_composer.dart`; `lib/features/notes/widgets/notes_editor_screen.dart`; `lib/features/notes/widgets/notes_component_text_blocks.dart`; `lib/features/notes/widgets/notes_component_structural_blocks.dart` |
| `TextFormField` | 1 | `lib/features/shared/planning_task_edit_sheet.dart` |
| `Slider` | 1 | `lib/features/notes/widgets/notes_component_media_blocks.dart` |
| `RangeSlider` | 1 | `lib/features/planning/settings/planning_timeline_bounds_sheet.dart` |
| `Checkbox` | 5 | `lib/features/lists/lists_filters.dart`; `lib/features/lists/lists_card.dart`; `lib/features/shared/edit_sheet/parallel_record_panels.dart`; `lib/features/settings/voice/desktop_voice_settings_desktop.dart` |
| `Switch` | 1 | `lib/features/settings/voice/desktop_voice_settings_desktop.dart` |
| `RadioListTile` | 0 | — |
| `showDialog` | 28 | `lib/features/wear/wear_timer_screen.dart`; `lib/features/viktor/viktor_chat_page.dart`; `lib/features/timeline/timeline_record_card.dart`; `lib/features/profile/tag_manager_page.dart` |
| `showModalBottomSheet` | 25 | `lib/features/voice/desktop_voice_correction_sheet.dart`; `lib/features/timeline/unfilled_time_gap_banner.dart`; `lib/features/timeline/timeline_morning_start.dart`; `lib/features/shared/timeline_record_edit_sheet.dart` |
| `showDatePicker` | 0 | — |
| `showTimePicker` | 0 | — |
| `BoxDecoration` | 52 | `lib/features/voice/desktop_voice_correction_sheet.dart`; `lib/features/voice/desktop_voice_capsule.dart`; `lib/features/viktor/viktor_duration_review_dialog.dart`; `lib/features/viktor/viktor_composer.dart` |
| `MouseRegion` | 5 | `lib/features/planning/time_view/time_view_interaction_block.dart`; `lib/features/paths/widgets/path_edit_sheet.dart`; `lib/features/notes/widgets/notes_folder_pane.dart`; `lib/features/notes/widgets/notes_component_tools.dart` |
| `InkWell` | 38 | `lib/features/voice/desktop_voice_capsule.dart`; `lib/features/viktor/viktor_composer.dart`; `lib/features/timeline/timeline_record_card.dart`; `lib/features/timeline/timeline_morning_start.dart` |

## Список всех найденных файлов ссылок

### AppSettingsPageBody
- `lib/features/profile/tag_default_duration_settings_view.dart`
- `lib/features/profile/profile_view.dart`
- `lib/features/settings/people/people_settings_page_impl.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`

### AppSettingsSectionCard
- `lib/features/profile/profile_view.dart`
- `lib/features/settings/voice/desktop_voice_settings_section.dart`
- `lib/features/settings/people/people_sources_section.dart`
- `lib/features/settings/people/people_settings_page_impl.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_locale_timezone_section.dart`
- `lib/features/planning/settings/default_plan_times_settings_block.dart`

### AppSettingsNavigationGroup
- `lib/features/profile/tag_settings_view.dart`
- `lib/features/profile/tag_default_duration_settings_view.dart`
- `lib/features/settings/categories/category_list_view.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`
- `lib/features/planning/settings/default_plan_times_settings_block.dart`
- `lib/features/notes/widgets/notes_library_production_shell.dart`

### AppSettingsNavigationRow
- `lib/features/paths/paths_page.dart`
- `lib/features/calendar/calendar_view.dart`
- `lib/features/profile/settings/account_settings_section.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`
- `lib/features/planning/settings/default_plan_times_settings_block.dart`

### AppSettingsControlRow
- `lib/features/profile/settings/security_settings_section.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`

### AppSettingsSwitchRow
- `lib/features/settings/voice/desktop_voice_settings_section.dart`
- `lib/features/settings/voice/desktop_voice_settings_desktop.dart`

### AppSettingsInfoRow
- `lib/features/settings/voice/desktop_voice_settings_section.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`

### AppSettingsActionRow
- `lib/features/settings/voice/desktop_voice_settings_section.dart`
- `lib/features/settings/voice/desktop_voice_settings_desktop.dart`

### AppSettingsMenuIcon
- `lib/features/paths/paths_page.dart`
- `lib/features/calendar/calendar_view.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`
- `lib/features/notes/widgets/notes_library_production_shell.dart`

### AppSettingsSelectionRow
- `lib/features/profile/tag_settings_view.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`

### AppSettingsGridCard
- `lib/features/settings/voice/desktop_voice_settings_desktop.dart`
- `lib/features/settings/people/people_sources_section.dart`

### AppSettingsThemeModePicker
- `lib/features/profile/profile_view.dart`

### AppSettingsBackHeader
- `lib/features/paths/paths_page.dart`
- `lib/features/settings/categories/category_list_view.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`

### AppSettingsBreadcrumbBar
- `lib/features/viktor/viktor_chat_layout.dart`
- `lib/features/profile/tag_settings_view.dart`
- `lib/features/profile/tag_settings_hub.dart`
- `lib/features/profile/tag_manager_page.dart`
- `lib/features/profile/tag_default_duration_settings_view.dart`
- `lib/features/profile/profile_view.dart`
- `lib/features/notes/notes_image_tools.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/features/settings/people/people_settings_page_impl.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`

### AppSettingsShellBackScope
- `lib/features/paths/paths_page.dart`
- `lib/features/settings/categories/category_list_view.dart`

### AppMenuActionTile
- `lib/features/settings/categories/category_list_view.dart`
- `lib/features/notes/widgets/notes_library_production_shell.dart`

### AppMenuIcons
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/features/profile/menu/life_os_planning_settings_page.dart`
- `lib/features/profile/menu/life_os_notes_settings_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`
- `lib/features/notes/widgets/notes_library_production_shell.dart`
- `lib/core/widgets/app_settings_layout.dart`
- `lib/app/shell/phone/shell_bottom_navigation.dart`
- `lib/app/shell/desktop/shell_side_navigation.dart`

### AppControlTokens
- `lib/core/theme.dart`
- `lib/features/settings/categories/category_tag_input_field.dart`
- `lib/core/widgets/compact_nav_controls.dart`
- `lib/core/widgets/app_text_field.dart`
- `lib/core/widgets/app_icon_button.dart`
- `lib/core/widgets/app_button.dart`

### AppButton
- `lib/shared/categories/picker/create_category_from_picker.dart`
- `lib/features/voice/desktop_voice_correction_sheet.dart`
- `lib/features/viktor/viktor_duration_review_dialog.dart`
- `lib/features/viktor/viktor_duration_conflict_dialog.dart`
- `lib/features/viktor/viktor_chat_page.dart`
- `lib/features/viktor/viktor_chat_layout.dart`
- `lib/features/timeline/unfilled_time_gap_banner.dart`
- `lib/features/profile/tag_manager_page.dart`
- `lib/features/profile/tag_default_duration_settings_view.dart`
- `lib/features/profile/profile_view.dart`
- `lib/features/planning/bulk_planning_edit_sheet.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/notes/notes_image_tools.dart`
- `lib/features/notes/drawing_canvas_page.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/features/dev/component_lab_notes_demo.dart`
- `lib/features/dev/component_lab_inputs_demo.dart`
- `lib/features/calendar/calendar_view.dart`
- `lib/features/calendar/calendar_day_panel.dart`
- `lib/features/shared/edit_sheet/parallel_record_panels.dart`
- `lib/features/shared/edit_sheet/editor_v45_chrome.dart`
- `lib/features/settings/voice/desktop_voice_settings_section.dart`
- `lib/features/settings/voice/desktop_voice_settings_desktop.dart`
- `lib/features/settings/people/people_sources_section.dart`
- `lib/features/settings/people/people_settings_page_impl.dart`
- `lib/features/settings/people/people_person_editor.dart`
- `lib/features/settings/health/health_connect_settings_section.dart`
- `lib/features/settings/categories/category_tag_input_field.dart`
- `lib/features/settings/categories/category_editor_sheet.dart`
- `lib/features/profile/settings/security_settings_section.dart`
- `lib/features/profile/settings/notification_settings_section.dart`
- `lib/features/profile/settings/context_awareness_settings_section.dart`
- `lib/features/profile/settings/account_settings_section.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/calendar_integrations/calendar_integrations_section.dart`
- `lib/features/planning/widgets/planning_bulk_bar.dart`
- `lib/features/planning/time_view/time_view_search_delegate.dart`
- `lib/features/planning/settings/default_plan_times_settings_block.dart`
- `lib/features/paths/widgets/path_stage_card.dart`
- `lib/features/paths/widgets/path_edit_sheet.dart`
- `lib/features/notes/widgets/notes_share_dialog.dart`
- `lib/features/notes/widgets/notes_editor_tools.dart`
- `lib/features/notes/widgets/notes_component_media_blocks.dart`
- `lib/core/widgets/confirm_dialog.dart`
- `lib/core/widgets/compact_nav_controls.dart`
- `lib/core/widgets/app_state_views.dart`
- `lib/core/widgets/app_icon_button.dart`

### AppIconButton
- `lib/shared/categories/tree/category_tree_body.dart`
- `lib/features/viktor/viktor_duration_review_dialog.dart`
- `lib/features/viktor/viktor_composer.dart`
- `lib/features/viktor/viktor_chat_layout.dart`
- `lib/features/timeline/timeline_workspace_day_arrows.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/notes/drawing_canvas_page.dart`
- `lib/features/lists/lists_view.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/features/calendar/calendar_view.dart`
- `lib/features/calendar/calendar_chrome_header.dart`
- `lib/features/shared/edit_sheet/editor_v45_chrome.dart`
- `lib/features/settings/people/people_person_editor.dart`
- `lib/features/settings/categories/category_list_view.dart`
- `lib/features/profile/settings/security_settings_section.dart`
- `lib/features/planning/widgets/planning_filter_controls.dart`
- `lib/features/planning/widgets/planning_day_swipe_region.dart`
- `lib/features/planning/widgets/planning_bulk_bar.dart`
- `lib/features/notes/widgets/notes_library_production_shell.dart`
- `lib/features/notes/widgets/notes_editor_navigation_header.dart`
- `lib/features/notes/widgets/notes_component_media_blocks.dart`
- `lib/core/widgets/app_settings_breadcrumb_bar.dart`
- `lib/app/shell/shared/shell_chrome.dart`

### AppTextField
- `lib/shared/categories/picker/create_category_from_picker.dart`
- `lib/shared/categories/picker/category_tree_picker.dart`
- `lib/features/voice/desktop_voice_correction_sheet.dart`
- `lib/features/viktor/viktor_chat_page.dart`
- `lib/features/timeline/unfilled_time_gap_banner.dart`
- `lib/features/timeline/timeline_morning_start.dart`
- `lib/features/shared/planning_task_edit_sheet.dart`
- `lib/features/profile/tag_manager_page.dart`
- `lib/features/profile/tag_default_duration_settings_view.dart`
- `lib/features/notes/notes_image_tools.dart`
- `lib/features/notes/notes_glm_surface.dart`
- `lib/features/lists/lists_filters.dart`
- `lib/features/dev/component_lab_inputs_demo.dart`
- `lib/features/calendar/calendar_view.dart`
- `lib/features/auth/auth_view.dart`
- `lib/features/shared/edit_sheet/parallel_record_panels.dart`
- `lib/features/shared/edit_sheet/editor_v45_chrome.dart`
- `lib/features/settings/voice/desktop_voice_settings_section.dart`
- `lib/features/settings/people/people_settings_page_impl.dart`
- `lib/features/settings/people/people_person_editor.dart`
- `lib/features/settings/categories/create_category_dialog.dart`
- `lib/features/settings/categories/category_tag_input_field.dart`
- `lib/features/settings/categories/category_list_view.dart`
- `lib/features/settings/categories/category_icon_picker.dart`
- `lib/features/settings/categories/category_icon_collection_preference.dart`
- `lib/features/settings/categories/category_editor_sheet.dart`
- `lib/features/profile/settings/security_settings_section.dart`
- `lib/features/profile/settings/context_awareness_settings_section.dart`
- `lib/features/profile/settings/account_settings_section.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`
- `lib/features/profile/menu/life_os_menu_page.dart`
- `lib/features/paths/widgets/path_edit_sheet.dart`
- `lib/features/notes/widgets/notes_editor_tools.dart`
- `lib/features/notes/widgets/notes_component_structural_blocks.dart`
- `lib/core/widgets/timezone_quick_picker.dart`
- `lib/core/widgets/omni_date_time_picker_dialog.dart`
- `lib/core/widgets/global_app_header.dart`
- `lib/core/widgets/compact_nav_controls.dart`
- `lib/core/widgets/app_button.dart`

### AppQuickEntryRow
- `lib/features/timeline/timeline_header_controls.dart`
- `lib/features/dev/component_lab_inputs_demo.dart`
- `lib/features/calendar/calendar_day_panel.dart`
- `lib/features/planning/widgets/planning_filter_controls.dart`

### AppCompactSegmentLabel
- `lib/features/stats/stats_view.dart`

### AppCompactTextTab
- `lib/features/shared/timeline_record_edit_sheet.dart`
- `lib/features/shared/planning_task_edit_sheet.dart`

### AppTextModeTab
- `lib/features/timeline/timeline_header_controls.dart`
- `lib/features/planning/widgets/planning_filter_controls.dart`

### AppDesktopSectionControlRow
- `lib/features/timeline/timeline_header_controls.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/settings/categories/category_list_view.dart`

### GlobalAppHeader
- `lib/features/dev/component_lab_view.dart`
- `lib/app/shell/shared/shell_chrome.dart`

### ShellSideNavigation
- `lib/app/shell/desktop/desktop_shell_frame.dart`

### ShellCompactBottomNav
- `lib/app/shell/phone/phone_shell_frame.dart`

### AppGlassEdgeFade
- `lib/features/settings/categories/category_list_view.dart`
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`
- `lib/core/widgets/app_settings_breadcrumb_bar.dart`
- `lib/app/shell/phone/phone_shell_frame.dart`

### AppLoading
- `lib/main.dart`
- `lib/features/wear/wear_timer_screen.dart`
- `lib/features/timeline/timeline_day_page.dart`
- `lib/features/profile/tag_settings_view.dart`
- `lib/features/profile/tag_manager_page.dart`
- `lib/features/profile/profile_view.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/lists/lists_empty_state.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/features/calendar/calendar_day_panel.dart`
- `lib/features/settings/people/people_sources_section.dart`
- `lib/features/settings/people/people_settings_page_impl.dart`
- `lib/features/settings/categories/create_category_dialog.dart`
- `lib/features/settings/categories/category_appearance_sheet.dart`
- `lib/features/profile/calendar_integrations/calendar_integrations_section.dart`
- `lib/features/planning/widgets/planning_empty_states.dart`

### AppEmptyState
- `lib/features/profile/tag_manager_page.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/lists/lists_empty_state.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/features/calendar/calendar_day_panel.dart`

### AppErrorState
- `lib/features/timeline/timeline_view.dart`
- `lib/features/profile/tag_manager_page.dart`
- `lib/features/planning/planning_page.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/features/planning/widgets/planning_empty_states.dart`

### AppTaskCard


### LifeCard


### CategoryChip
- `lib/features/profile/tag_settings_view.dart`
- `lib/features/profile/tag_default_duration_settings_view.dart`
- `lib/features/lists/lists_card.dart`
- `lib/features/dev/component_lab_view.dart`
- `lib/core/widgets/plan_time_task_card/plan_card_tags.dart`
- `lib/core/widgets/plan_time_task_card/plan_card_sections.dart`

### TagQuickPickStrip
- `lib/features/dev/component_lab_view.dart`
- `lib/features/shared/edit_sheet/editor_v45_chrome.dart`
- `lib/features/planning/widgets/planning_quick_add_strip.dart`

### PlanCard
- `lib/features/planning/planning_page.dart`
- `lib/features/dev/component_lab_cards_demo.dart`
- `lib/features/planning/widgets/planning_frozen_day_list.dart`

### PlanTimeTaskCard
- `lib/features/dev/component_lab_cards_demo.dart`
- `lib/features/calendar/calendar_task_group_sheet.dart`
- `lib/features/calendar/calendar_day_panel.dart`
- `lib/features/planning/widgets/planning_frozen_day_list.dart`
- `lib/core/widgets/plan_card.dart`
- `lib/core/widgets/plan_time_task_card/plan_card_layouts.dart`

### showConfirmDialog
- `lib/features/profile/calendar_integrations/calendar_integrations_section.dart`

### showAppDateOnlyPicker
- `lib/features/planning/bulk_planning_edit_sheet.dart`
- `lib/features/profile/menu/life_os_sync_status_page.dart`

### showAppTimeOnlyPicker
- `lib/features/timeline/timeline_morning_start.dart`
- `lib/features/planning/time_view/time_view_search_delegate.dart`
- `lib/features/planning/settings/default_plan_times_settings_block.dart`

### showOmniDateTimePickerDialog
- `lib/core/picker_entry_modes.dart`
- `lib/features/shared/edit_sheet/sheet_time_picker.dart`
- `lib/features/settings/people/people_person_editor.dart`

### showCategoryTreeSheet
- `lib/features/lists/category_filter_tree_field.dart`
- `lib/features/settings/categories/category_list_view.dart`

### CategoryTreeFormField
- `lib/features/shared/planning_task_edit_sheet.dart`

### CategoryTreeBody
- `lib/shared/categories/picker/category_tree_picker.dart`
- `lib/features/paths/paths_page.dart`
- `lib/features/settings/categories/category_recursive_browse_panel.dart`

### showCategoryIconPicker
- `lib/features/settings/categories/category_editor_sheet.dart`
- `lib/features/settings/categories/category_appearance_sheet.dart`

### CategoryIconCollectionPreference
- `lib/features/profile/menu/life_os_settings_tabs_page.dart`

### CategoryIconStore
- `lib/main.dart`
- `lib/features/settings/categories/category_icon_picker.dart`
- `lib/features/settings/categories/category_icon_collection_preference.dart`
- `lib/features/settings/categories/category_editor_sheet.dart`
- `lib/features/settings/categories/category_appearance_sheet.dart`

### PlanningTimelineBoundsSheet
- `lib/features/profile/menu/life_os_planning_settings_page.dart`

### TimezonePickerField
- `lib/features/profile/profile_view.dart`

### showTimezoneQuickPicker


### NotesCanonicalEditor


### AppSheetScaffold

