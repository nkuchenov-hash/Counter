# Fluent-only icon migration — isolated candidate

Baseline 1ca001b7f1d83ef087ae707b36ba4a3e61e35fef. No account data, no production deployment. Owner asked one visual icon style. This review changes only icon presentation and framework substitutions; the independent min20 candidate must be combined and re-tested before approval/release.

- Exact baseline scan: **646 references** to **269 distinct** Material constants, in **119** source files. 34 canonical menu roles; 8 raw legacy category pairs; 3 direct dynamic Material font decode owners (4 call sites). Full source locations in `material-source-locations.tsv`, structured map in `material-source-map.json`.
- All app-owned direct Material constants and dynamic Material font decodes removed from `lib/`. Canonical semantic constants are official `fluentui_system_icons 1.1.273` via `AppUiIcons`; regular ordinary icons, genuine selected Filled pairs where appropriate, RTL mirroring preserved using exact pinned font metadata (not different artwork). Existing geometry, callbacks, colors, and hit areas remain; minimum icon size change belongs to independent candidate.
- Numeric legacy category IDs are still the same hex codes, not new Fluent code points. `fluentLegacyCategoryIcon` maps original known palette subjects and historical variants at presentation time; unknown numeric IDs keep their stored value and display explicit neutral fallback. No DB migration, no changing saved semantic `iconKey` or `iconFilled`. Notes uses actual CategoryGlyph where rule data exists rather than raw historic font decoding.
- 8 previously render-only category keys stay valid, same canonical string, no new picker/favorites eligibility. Door/hanger official Fluent; fridge/microwave/bath/yoga existing approved supplements; exact chair and flower from pinned Phosphor MIT, **new review candidate** with 1.2dp/20.4dp normalization, no ownership approval yet. Other approved optically matched external source artwork unchanged byte-for-byte, including 8 normalized Material-origin SVGs as previously approved Fluent-styled category extensions, never raw Material UI menu glyphs. The two new subjects require visual comparison against genuine Fluent at 20/24/32dp regular/filled and owner consent. License already included for pinned Phosphor version.
- SDK configured defaults: 19 DropdownButtonFormField and 4 DropdownMenu sites explicit Fluent disclosure; selected segment check and Back/Close/Drawer icons use ThemeData hooks; all 5 PopupMenuButton have explicit Fluent icon/child; all 7 ReorderableListView builders disable SDK default handle; common AppExpansionTile wrapper carries original Flutter expansion/state with single Fluent disclosure.
- Remaining **not claimed solved**: 2 CalendarDatePicker calls (SDK private Material arrow_drop_down and previous/next chevrons, no public icon override; must migrate canonical calendar implementation with separate visual/state regression, do not fork Flutter framework). 2 InputChip default removable glyph render paths (hardcoded SDK Material 18dp; parallel min20 candidate implements AppRemovableChip, integrate). Selection checkmarks painted by SDK checkbox/chip/radio vector painters are structural state indicators, not icon-font glyphs; replacing those would change controls and needs separate component-review scope. Dormant Quill toolbar config has no consumer in current lib, third-party editor platform components may provide defaults; retain Material font while unresolved SDK consumers exist, do not claim no Material glyph anywhere on runtime/platform.
- Auth OAuth Google removed Material letter pseudo-logo, uses canonical enter arrow with existing named provider text; no brand identity claim. Other explicit nonidentical semantic substitutions disclosed below. No new unrelated icons, colors, UI explanations, or screen designs.
- Guard `scripts/audit/fluent_icon_law.py` rejects app-owned Material/secondary catalogs, raw IconData, unconfigured accessible framework defaults, new dependency-bound calendar/removable chip sites. Lexical source check only; actual runtime screenshots and platform checks needed. Root review gate prevents shipping.

## Complete semantic source mapping

Pin: Microsoft Flutter package 1.1.273, `FluentIcons.<name>` in the package's generated `src/fluent_icons.dart`. The table references actual constants, not imagined names. A blank alias means render-only category artwork mapping; no raw legacy Material glyph remains. Exact usage paths/line numbers in TSV.

| Original Flutter symbol | References | Source-backed Fluent alias/artwork | Scope note |
|---|---:|---|---|
| `access_time_rounded` | 4 | AppUiIcons.clock / clock_24_regular |  |
| `account_balance_wallet_outlined` | 3 | AppUiIcons.wallet / wallet_24_regular |  |
| `account_circle_rounded` | 1 | AppUiIcons.personCircle / person_circle_24_regular |  |
| `account_tree_outlined` | 4 | AppUiIcons.organization / organization_24_regular |  |
| `account_tree_rounded` | 1 | AppUiIcons.organization / organization_24_regular |  |
| `add_circle_outline_rounded` | 1 | AppUiIcons.addCircle / add_circle_24_regular |  |
| `add_rounded` | 36 | AppUiIcons.add / add_24_regular |  |
| `add_task_rounded` | 1 | AppUiIcons.taskListAdd / task_list_add_24_regular |  |
| `align_horizontal_left_rounded` | 1 | AppUiIcons.alignLeft / align_left_24_regular |  |
| `align_horizontal_right_rounded` | 1 | AppUiIcons.alignRight / align_right_24_regular |  |
| `all_inbox_rounded` | 1 | AppUiIcons.mailInboxAll / mail_inbox_all_24_regular |  |
| `alt_route_rounded` | 3 | AppUiIcons.branchFork / branch_fork_24_regular |  |
| `arrow_back_rounded` | 8 | AppUiIcons.arrowLeftDirectional / arrow_left_24_regular |  |
| `arrow_drop_down_rounded` | 3 | AppUiIcons.caretDown / caret_down_24_regular |  |
| `arrow_forward` | 1 | AppUiIcons.arrowRightDirectional / arrow_right_24_regular |  |
| `arrow_forward_rounded` | 1 | AppUiIcons.arrowRightDirectional / arrow_right_24_regular |  |
| `arrow_upward_rounded` | 1 | AppUiIcons.arrowUp / arrow_up_24_regular |  |
| `auto_awesome_outlined` | 1 | AppUiIcons.sparkle / sparkle_24_regular |  |
| `auto_awesome_rounded` | 3 | AppUiIcons.sparkle / sparkle_24_regular |  |
| `auto_stories_rounded` | 1 | AppUiIcons.bookOpen / book_open_24_regular |  |
| `autorenew_rounded` | 1 | AppUiIcons.arrowSync / arrow_sync_24_regular |  |
| `bathtub` | 1 |  / phosphor__bathtub filled approved SVG |  |
| `bathtub_outlined` | 1 |  / phosphor__bathtub outline approved SVG |  |
| `bed_rounded` | 2 | AppUiIcons.bed / bed_24_regular |  |
| `bedtime_outlined` | 4 | AppUiIcons.weatherMoon / weather_moon_24_regular |  |
| `book_rounded` | 2 | AppUiIcons.book / book_24_regular |  |
| `bookmark_rounded` | 1 | AppUiIcons.bookmarkFilled / bookmark_24_filled |  |
| `brightness_6_outlined` | 1 | AppUiIcons.circleHalfFill / circle_half_fill_24_regular |  |
| `broken_image_outlined` | 3 | AppUiIcons.imageOff / image_off_24_regular |  |
| `business_center_rounded` | 1 | AppUiIcons.briefcase / briefcase_24_regular |  |
| `calendar_month_outlined` | 2 | AppUiIcons.calendarMonth / calendar_month_24_regular | Bottom-navigation/calendar menu uses exact calendar_month_24_regular. |
| `calendar_month_rounded` | 5 | AppUiIcons.calendarMonthFilled / calendar_month_24_filled | All baseline month-selected references use genuine calendar_month_24_filled. |
| `calendar_today_rounded` | 1 | AppUiIcons.calendarToday / calendar_today_24_regular |  |
| `calendar_view_month_rounded` | 1 | AppUiIcons.calendarMonth / calendar_month_24_regular |  |
| `calendar_view_week_rounded` | 1 | AppUiIcons.calendarWeekStart / calendar_week_start_24_regular |  |
| `camera_alt_outlined` | 2 | AppUiIcons.camera / camera_24_regular |  |
| `cancel_outlined` | 1 | AppUiIcons.dismissCircle / dismiss_circle_24_regular |  |
| `card_giftcard_outlined` | 1 | AppUiIcons.gift / gift_24_regular |  |
| `category_outlined` | 1 | AppUiIcons.shapes / shapes_24_regular |  |
| `celebration_outlined` | 1 | AppUiIcons.balloon / balloon_24_regular | Old legacy category palette (no current callers): nearest celebration balloon, no data change. |
| `chair` | 1 |  / chair original Phosphor fill, review-only normalization | Exact chair Phosphor source normalized to reviewed Fluent target; not yet approved. |
| `chair_outlined` | 1 |  / chair single normalized Phosphor outline, review-only | Exact chair Phosphor source normalized to reviewed Fluent target; not yet approved. |
| `chat_bubble_outline` | 1 | AppUiIcons.chat / chat_24_regular |  |
| `check` | 2 | AppUiIcons.checkmark / checkmark_24_regular |  |
| `check_box_outline_blank_rounded` | 2 | AppUiIcons.checkboxUnchecked / checkbox_unchecked_24_regular |  |
| `check_box_outlined` | 1 | AppUiIcons.checkboxChecked / checkbox_checked_24_regular | Notes add checklist button now uses official checkbox_checked_24_regular; original visual meant checked square. |
| `check_box_rounded` | 2 | AppUiIcons.checkboxCheckedFilled / checkbox_checked_24_filled |  |
| `check_circle` | 1 | AppUiIcons.checkmarkCircleFilled / checkmark_circle_24_filled |  |
| `check_circle_outline` | 2 | AppUiIcons.checkmarkCircle / checkmark_circle_24_regular |  |
| `check_circle_outline_rounded` | 2 | AppUiIcons.checkmarkCircle / checkmark_circle_24_regular |  |
| `check_circle_rounded` | 2 | AppUiIcons.checkmarkCircleFilled / checkmark_circle_24_filled |  |
| `check_rounded` | 18 | AppUiIcons.checkmark / checkmark_24_regular |  |
| `checklist_outlined` | 1 | AppUiIcons.taskListLtr / task_list_ltr_24_regular |  |
| `checklist_rounded` | 13 | AppUiIcons.taskListLtr / task_list_ltr_24_regular | Ordinary checklist regular. Selected bottom navigation uses task_list_ltr_24_filled. |
| `checkroom` | 1 |  / clothes_hanger_24_filled | Original checkroom glyph depicted hanger; exact Fluent clothes hanger. |
| `checkroom_outlined` | 1 |  / clothes_hanger_24_regular | Original checkroom glyph depicted hanger; exact Fluent clothes hanger. |
| `chevron_left_rounded` | 2 | AppUiIcons.chevronLeftDirectional / chevron_left_24_regular |  |
| `chevron_right_rounded` | 13 | AppUiIcons.chevronRightDirectional / chevron_right_24_regular |  |
| `child_care_rounded` | 1 | AppUiIcons.emoji / emoji_24_regular | Old legacy category palette (no current callers): face subject only, not equivalent baby drawing. |
| `clean_hands_outlined` | 2 | AppUiIcons.handOpenHeart / hand_open_heart_20_regular | Old legacy category palette (no current callers): hand/health subject; the exact wash-hands SVG is already available in modern category picker. |
| `clear_rounded` | 2 | AppUiIcons.dismiss / dismiss_24_regular |  |
| `close` | 5 | AppUiIcons.dismiss / dismiss_24_regular |  |
| `close_rounded` | 28 | AppUiIcons.dismiss / dismiss_24_regular |  |
| `closed_caption_disabled_rounded` | 1 | AppUiIcons.closedCaptionOff / closed_caption_off_24_regular |  |
| `closed_caption_outlined` | 1 | AppUiIcons.closedCaption / closed_caption_24_regular |  |
| `cloud_off_outlined` | 1 | AppUiIcons.cloudOff / cloud_off_24_regular |  |
| `cloud_off_rounded` | 2 | AppUiIcons.cloudOff / cloud_off_24_regular |  |
| `cloud_outlined` | 1 | AppUiIcons.cloud / cloud_24_regular |  |
| `code_rounded` | 1 | AppUiIcons.code / code_24_regular |  |
| `contacts_rounded` | 1 | AppUiIcons.contactCard / contact_card_24_regular |  |
| `copy_rounded` | 5 | AppUiIcons.copy / copy_24_regular |  |
| `create_new_folder_outlined` | 3 | AppUiIcons.folderAdd / folder_add_24_regular |  |
| `crop_rounded` | 1 | AppUiIcons.crop / crop_24_regular |  |
| `delete_outline` | 1 | AppUiIcons.delete / delete_24_regular |  |
| `delete_outline_rounded` | 23 | AppUiIcons.delete / delete_24_regular |  |
| `desktop_windows_outlined` | 1 | AppUiIcons.desktop / desktop_24_regular |  |
| `desktop_windows_rounded` | 1 | AppUiIcons.desktop / desktop_24_regular |  |
| `directions_bike_rounded` | 1 | AppUiIcons.vehicleBicycle / vehicle_bicycle_24_regular |  |
| `directions_car_rounded` | 2 | AppUiIcons.vehicleCar / vehicle_car_24_regular |  |
| `directions_run_rounded` | 1 | AppUiIcons.run / run_24_regular |  |
| `directions_walk_rounded` | 2 | AppUiIcons.personWalking / person_walking_24_regular |  |
| `donut_large_rounded` | 1 | AppUiIcons.dataUsage / data_usage_24_regular | Statistics usage ring uses Fluent data_usage ring; exact visual comparison required. |
| `door_front_door` | 1 |  / door_20_filled | Exact door official 20-grid font variant. |
| `door_front_door_outlined` | 1 |  / door_20_regular | Exact door official 20-grid font variant. |
| `download_outlined` | 1 | AppUiIcons.arrowDownload / arrow_download_24_regular |  |
| `download_rounded` | 1 | AppUiIcons.arrowDownload / arrow_download_24_regular |  |
| `drag_indicator_rounded` | 1 | AppUiIcons.reOrderDotsVertical / re_order_dots_vertical_24_regular |  |
| `draw_rounded` | 6 | AppUiIcons.handDraw / hand_draw_24_regular |  |
| `eco_rounded` | 1 | AppUiIcons.leafOne / leaf_one_24_regular |  |
| `edit_outlined` | 9 | AppUiIcons.edit / edit_24_regular |  |
| `edit_rounded` | 6 | AppUiIcons.edit / edit_24_regular |  |
| `edit_square` | 1 | AppUiIcons.compose / compose_24_regular |  |
| `error_outline` | 1 | AppUiIcons.errorCircle / error_circle_24_regular |  |
| `error_outline_rounded` | 2 | AppUiIcons.errorCircle / error_circle_24_regular |  |
| `event_available_rounded` | 1 | AppUiIcons.calendarCheckmark / calendar_checkmark_24_regular |  |
| `event_note_outlined` | 1 | AppUiIcons.calendarNoteDirectional / calendar_note_24_regular |  |
| `event_outlined` | 1 | AppUiIcons.calendar / calendar_24_regular |  |
| `event_rounded` | 3 | AppUiIcons.calendar / calendar_24_regular |  |
| `expand_more_rounded` | 3 | AppUiIcons.chevronDown / chevron_down_24_regular |  |
| `favorite_border_rounded` | 4 | AppUiIcons.heart / heart_24_regular |  |
| `favorite_rounded` | 3 | AppUiIcons.heartFilled / heart_24_filled |  |
| `feedback_outlined` | 1 | AppUiIcons.comment / comment_24_regular |  |
| `filter_alt_off_rounded` | 1 | AppUiIcons.filterDismiss / filter_dismiss_24_regular |  |
| `fingerprint_rounded` | 2 | AppUiIcons.fingerprint / fingerprint_24_regular |  |
| `fitness_center_rounded` | 3 | AppUiIcons.dumbbell / dumbbell_24_regular |  |
| `flag_rounded` | 1 | AppUiIcons.flagFilled / flag_24_filled |  |
| `flight_rounded` | 1 | AppUiIcons.airplane / airplane_24_regular |  |
| `folder_off_outlined` | 1 | AppUiIcons.folderProhibited / folder_prohibited_24_regular |  |
| `folder_off_rounded` | 2 | AppUiIcons.folderProhibited / folder_prohibited_24_regular |  |
| `folder_open_rounded` | 3 | AppUiIcons.folderOpen / folder_open_24_regular |  |
| `folder_outlined` | 5 | AppUiIcons.folder / folder_24_regular |  |
| `folder_rounded` | 6 | AppUiIcons.folder / folder_24_regular |  |
| `format_list_bulleted_outlined` | 1 | AppUiIcons.textBulletListLtrDirectional / text_bullet_list_ltr_24_regular |  |
| `format_list_bulleted_rounded` | 6 | AppUiIcons.textBulletListLtrDirectional / text_bullet_list_ltr_24_regular | Ordinary bullets regular with original direction behavior. Selected bottom navigation uses text_bullet_list_ltr_24_filled directional. |
| `format_list_numbered_rounded` | 3 | AppUiIcons.textNumberListLtr / text_number_list_ltr_24_regular |  |
| `format_quote_rounded` | 3 | AppUiIcons.textQuote / text_quote_24_regular |  |
| `forum_outlined` | 2 | AppUiIcons.chatMultiple / chat_multiple_24_regular |  |
| `g_mobiledata` | 1 | AppUiIcons.arrowEnter / arrow_enter_20_regular | Google sign-in: the translated Google label identifies provider; gesture gets same sign-in arrow as Yandex rather than a faux brand mark. Not a claim of equivalent brand identity. |
| `gesture_rounded` | 1 | AppUiIcons.gesture / gesture_24_regular |  |
| `graphic_eq_rounded` | 2 | AppUiIcons.soundWaveCircle / sound_wave_circle_24_regular |  |
| `grid_view_rounded` | 3 | AppUiIcons.grid / grid_24_regular |  |
| `groups_outlined` | 1 | AppUiIcons.peopleTeam / people_team_24_regular |  |
| `groups_rounded` | 1 | AppUiIcons.peopleTeam / people_team_24_regular |  |
| `help_outline_rounded` | 1 | AppUiIcons.questionCircleDirectional / question_circle_24_regular |  |
| `home_outlined` | 1 | AppUiIcons.home / home_24_regular |  |
| `home_rounded` | 3 | AppUiIcons.home / home_24_regular |  |
| `horizontal_rule_rounded` | 1 | AppUiIcons.lineHorizontal1 / line_horizontal_1_24_regular |  |
| `hourglass_top_rounded` | 1 | AppUiIcons.hourglassHalf / hourglass_half_24_regular |  |
| `hub_outlined` | 1 | AppUiIcons.connected / connected_24_regular |  |
| `hub_rounded` | 2 | AppUiIcons.connected / connected_24_regular |  |
| `image_outlined` | 2 | AppUiIcons.image / image_24_regular |  |
| `image_rounded` | 4 | AppUiIcons.image / image_24_regular |  |
| `inbox_outlined` | 3 | AppUiIcons.mailInbox / mail_inbox_24_regular |  |
| `info_outline_rounded` | 2 | AppUiIcons.info / info_24_regular |  |
| `key_rounded` | 1 | AppUiIcons.key / key_24_regular |  |
| `keyboard_alt_outlined` | 1 | AppUiIcons.keyboard / keyboard_24_regular |  |
| `keyboard_arrow_down_rounded` | 2 | AppUiIcons.chevronDown / chevron_down_24_regular |  |
| `keyboard_arrow_up_rounded` | 2 | AppUiIcons.chevronUp / chevron_up_24_regular |  |
| `kitchen` | 1 |  / fluent__refrigerator filled approved SVG |  |
| `kitchen_outlined` | 1 |  / fluent__refrigerator outline approved SVG |  |
| `label_outline_rounded` | 2 | AppUiIcons.tagDirectional / tag_24_regular |  |
| `label_rounded` | 1 | AppUiIcons.tagFilledDirectional / tag_24_filled |  |
| `language_rounded` | 1 | AppUiIcons.globe / globe_24_regular |  |
| `laptop_mac_rounded` | 1 | AppUiIcons.laptop / laptop_24_regular |  |
| `layers_outlined` | 1 | AppUiIcons.layer / layer_24_regular |  |
| `lightbulb_outline_rounded` | 1 | AppUiIcons.lightbulb / lightbulb_24_regular |  |
| `link_off_rounded` | 1 | AppUiIcons.linkDismiss / link_dismiss_24_regular |  |
| `link_rounded` | 4 | AppUiIcons.link / link_24_regular |  |
| `local_cafe_rounded` | 2 | AppUiIcons.drinkCoffee / drink_coffee_24_regular |  |
| `local_florist` | 1 |  / flower original Phosphor fill, review-only normalization | Exact flower Phosphor source normalized to reviewed Fluent target; not yet approved. |
| `local_florist_outlined` | 1 |  / flower single normalized Phosphor outline, review-only | Exact flower Phosphor source normalized to reviewed Fluent target; not yet approved. |
| `local_hospital_outlined` | 1 | AppUiIcons.doctor / doctor_24_regular | Old legacy category palette: doctor health-care subject, not a literal hospital building; modern semantic keys preserved. |
| `local_offer_rounded` | 1 | AppUiIcons.tagFilled / tag_24_filled |  |
| `location_off_outlined` | 1 | AppUiIcons.locationOff / location_off_24_regular |  |
| `location_on_outlined` | 2 | AppUiIcons.location / location_24_regular |  |
| `lock_clock_outlined` | 1 | AppUiIcons.clockLock / clock_lock_24_regular |  |
| `lock_outline_rounded` | 1 | AppUiIcons.lockClosed / lock_closed_24_regular |  |
| `lock_rounded` | 1 | AppUiIcons.lockClosedFilled / lock_closed_24_filled |  |
| `login` | 1 | AppUiIcons.arrowEnter / arrow_enter_20_regular |  |
| `logout_rounded` | 1 | AppUiIcons.signOut / sign_out_24_regular |  |
| `mail_outline_rounded` | 1 | AppUiIcons.mail / mail_24_regular |  |
| `manage_accounts_rounded` | 1 | AppUiIcons.personSettings / person_settings_20_regular |  |
| `map_outlined` | 1 | AppUiIcons.map / map_24_regular |  |
| `medical_services_outlined` | 1 | AppUiIcons.briefcaseMedical / briefcase_medical_24_regular |  |
| `menu_book_outlined` | 2 | AppUiIcons.bookOpen / book_open_24_regular |  |
| `menu_open_rounded` | 1 | AppUiIcons.panelLeftExpand / panel_left_expand_24_regular |  |
| `mic_none_outlined` | 1 | AppUiIcons.mic / mic_24_regular |  |
| `mic_none_rounded` | 3 | AppUiIcons.mic / mic_24_regular |  |
| `mic_off_rounded` | 2 | AppUiIcons.micOff / mic_off_24_regular |  |
| `mic_rounded` | 5 | AppUiIcons.mic / mic_24_regular |  |
| `microwave` | 1 |  / fluent__microwave filled approved SVG |  |
| `microwave_outlined` | 1 |  / fluent__microwave outline approved SVG |  |
| `more_horiz_rounded` | 11 | AppUiIcons.moreHorizontal / more_horizontal_24_regular |  |
| `more_vert_rounded` | 2 | AppUiIcons.moreVertical / more_vertical_24_regular |  |
| `movie_outlined` | 1 | AppUiIcons.moviesAndTv / movies_and_tv_24_regular |  |
| `music_note_rounded` | 1 | AppUiIcons.musicNote2 / music_note_2_24_regular |  |
| `nightlight_rounded` | 1 | AppUiIcons.weatherMoon / weather_moon_24_regular |  |
| `north_rounded` | 1 | AppUiIcons.arrowUp / arrow_up_24_regular |  |
| `note_add_outlined` | 1 | AppUiIcons.noteAdd / note_add_24_regular |  |
| `notes_rounded` | 2 | AppUiIcons.note / note_24_regular |  |
| `notifications_active_outlined` | 1 | AppUiIcons.alertOn / alert_on_24_regular |  |
| `notifications_none_rounded` | 1 | AppUiIcons.alert / alert_24_regular |  |
| `open_in_new_rounded` | 2 | AppUiIcons.openDirectional / open_24_regular |  |
| `palette_outlined` | 2 | AppUiIcons.color / color_24_regular |  |
| `park_outlined` | 1 | AppUiIcons.treeDeciduous / tree_deciduous_24_regular |  |
| `pause_rounded` | 2 | AppUiIcons.pauseFilled / pause_24_filled |  |
| `people_alt_rounded` | 2 | AppUiIcons.people / people_24_regular |  |
| `people_outline_rounded` | 2 | AppUiIcons.people / people_24_regular |  |
| `person_add_alt_1_rounded` | 1 | AppUiIcons.personAdd / person_add_24_regular |  |
| `person_off_outlined` | 1 | AppUiIcons.personProhibited / person_prohibited_24_regular |  |
| `person_outline_rounded` | 2 | AppUiIcons.person / person_24_regular |  |
| `person_rounded` | 1 | AppUiIcons.person / person_24_regular |  |
| `pets_rounded` | 1 | AppUiIcons.animalPawPrint / animal_paw_print_24_regular |  |
| `phone_iphone_rounded` | 1 | AppUiIcons.phone / phone_24_regular |  |
| `photo_camera_back_rounded` | 1 | AppUiIcons.cameraSwitch / camera_switch_24_regular |  |
| `photo_camera_outlined` | 1 | AppUiIcons.camera / camera_24_regular |  |
| `photo_library_outlined` | 1 | AppUiIcons.imageMultiple / image_multiple_24_regular |  |
| `place_outlined` | 1 | AppUiIcons.location / location_24_regular |  |
| `play_arrow_rounded` | 5 | AppUiIcons.playFilled / play_24_filled |  |
| `psychology_outlined` | 1 | AppUiIcons.brain / brain_24_regular |  |
| `public_rounded` | 4 | AppUiIcons.earth / earth_24_regular |  |
| `push_pin_outlined` | 3 | AppUiIcons.pin / pin_24_regular |  |
| `push_pin_rounded` | 3 | AppUiIcons.pinFilled / pin_24_filled |  |
| `radio_button_checked_rounded` | 4 | AppUiIcons.radioButton / radio_button_24_regular |  |
| `radio_button_unchecked_rounded` | 3 | AppUiIcons.circle / circle_24_regular |  |
| `redo_rounded` | 1 | AppUiIcons.arrowRedoDirectional / arrow_redo_24_regular |  |
| `refresh` | 2 | AppUiIcons.arrowClockwise / arrow_clockwise_24_regular |  |
| `refresh_rounded` | 8 | AppUiIcons.arrowClockwise / arrow_clockwise_24_regular |  |
| `remove_done_rounded` | 1 | AppUiIcons.checkboxUnchecked / checkbox_unchecked_24_regular | Uncheck-all Notes command uses empty checkbox (command semantics), not pretending to have original two-tick-with-slash. |
| `remove_rounded` | 1 | AppUiIcons.subtract / subtract_24_regular |  |
| `repeat_rounded` | 1 | AppUiIcons.arrowRepeatAll / arrow_repeat_all_24_regular |  |
| `restaurant_rounded` | 3 | AppUiIcons.food / food_24_regular |  |
| `savings_outlined` | 1 | AppUiIcons.savings / savings_24_regular |  |
| `schedule_rounded` | 13 | AppUiIcons.clock / clock_24_regular |  |
| `school_rounded` | 2 | AppUiIcons.hatGraduation / hat_graduation_24_regular |  |
| `search_off_rounded` | 1 | AppUiIcons.search / search_24_regular | No-results message keeps search glyph while negative state is conveyed by actual message text; no fabricated slash. |
| `search_rounded` | 5 | AppUiIcons.search / search_24_regular |  |
| `self_improvement` | 1 |  / health__exercise_yoga filled prepared SVG |  |
| `self_improvement_outlined` | 1 |  / health__exercise_yoga outline approved SVG |  |
| `sell_outlined` | 2 | AppUiIcons.tag / tag_24_regular |  |
| `sell_rounded` | 1 | AppUiIcons.tagFilled / tag_24_filled |  |
| `send_rounded` | 1 | AppUiIcons.sendDirectional / send_24_regular |  |
| `settings_outlined` | 4 | AppUiIcons.settings / settings_24_regular |  |
| `settings_rounded` | 4 | AppUiIcons.settings / settings_24_regular |  |
| `settings_suggest_rounded` | 1 | AppUiIcons.settingsCogMultiple / settings_cog_multiple_24_regular |  |
| `settings_voice_outlined` | 1 | AppUiIcons.micSettings / mic_settings_24_regular |  |
| `share_outlined` | 1 | AppUiIcons.share / share_24_regular |  |
| `shield_outlined` | 2 | AppUiIcons.shield / shield_24_regular |  |
| `shopping_bag_outlined` | 1 | AppUiIcons.shoppingBag / shopping_bag_24_regular |  |
| `shopping_cart_outlined` | 2 | AppUiIcons.cart / cart_24_regular |  |
| `space_dashboard_outlined` | 1 | AppUiIcons.layoutColumnTwo / layout_column_two_24_regular |  |
| `star_outline_rounded` | 2 | AppUiIcons.star / star_24_regular |  |
| `star_rounded` | 2 | AppUiIcons.starFilled / star_24_filled |  |
| `sticky_note_2_outlined` | 3 | AppUiIcons.note / note_24_regular |  |
| `stop_circle_outlined` | 1 | AppUiIcons.recordStop / record_stop_24_regular |  |
| `stop_rounded` | 6 | AppUiIcons.stopFilled / stop_24_filled |  |
| `subdirectory_arrow_right_rounded` | 1 | AppUiIcons.arrowTurnRight / arrow_turn_right_24_regular |  |
| `sync_alt_rounded` | 1 | AppUiIcons.arrowBidirectionalLeftRight / arrow_bidirectional_left_right_24_regular |  |
| `sync_rounded` | 6 | AppUiIcons.arrowSync / arrow_sync_24_regular |  |
| `table_chart_outlined` | 1 | AppUiIcons.table / table_24_regular |  |
| `table_chart_rounded` | 2 | AppUiIcons.table / table_24_regular |  |
| `text_fields_rounded` | 3 | AppUiIcons.textFont / text_font_24_regular |  |
| `timeline_outlined` | 2 | AppUiIcons.timeline / timeline_24_regular |  |
| `timeline_rounded` | 2 | AppUiIcons.timeline / timeline_24_regular | Ordinary timeline role uses regular. Selected bottom nav uses genuine timeline_24_filled. |
| `timer_outlined` | 2 | AppUiIcons.timer / timer_24_regular |  |
| `title_rounded` | 3 | AppUiIcons.textT / text_t_24_regular |  |
| `today_rounded` | 2 | AppUiIcons.calendarToday / calendar_today_24_regular |  |
| `track_changes_rounded` | 1 | AppUiIcons.target / target_24_regular |  |
| `train_rounded` | 1 | AppUiIcons.driveTrain / drive_train_24_regular |  |
| `tune_rounded` | 7 | AppUiIcons.options / options_24_regular |  |
| `undo_rounded` | 4 | AppUiIcons.arrowUndoDirectional / arrow_undo_24_regular |  |
| `unfold_less_rounded` | 2 | AppUiIcons.chevronDownUp / chevron_down_up_24_regular |  |
| `unfold_more_rounded` | 2 | AppUiIcons.chevronUpDown / chevron_up_down_24_regular |  |
| `upload_file_rounded` | 1 | AppUiIcons.documentArrowUp / document_arrow_up_20_regular |  |
| `vertical_align_bottom_rounded` | 1 | AppUiIcons.alignBottom / align_bottom_24_regular |  |
| `vertical_align_top_rounded` | 1 | AppUiIcons.alignTop / align_top_24_regular |  |
| `video_call_rounded` | 1 | AppUiIcons.videoAdd / video_add_24_regular |  |
| `view_agenda_outlined` | 1 | AppUiIcons.layoutRowTwo / layout_row_two_24_regular |  |
| `view_column_outlined` | 1 | AppUiIcons.layoutColumnTwo / layout_column_two_24_regular |  |
| `view_list_rounded` | 3 | AppUiIcons.listDirectional / list_24_regular |  |
| `visibility_off_outlined` | 1 | AppUiIcons.eyeOff / eye_off_24_regular |  |
| `visibility_off_rounded` | 1 | AppUiIcons.eyeOff / eye_off_24_regular |  |
| `visibility_outlined` | 1 | AppUiIcons.eye / eye_24_regular |  |
| `visibility_rounded` | 1 | AppUiIcons.eye / eye_24_regular |  |
| `warning_amber_rounded` | 2 | AppUiIcons.warning / warning_24_regular |  |
| `wb_sunny_outlined` | 3 | AppUiIcons.weatherSunny / weather_sunny_24_regular |  |
| `widgets_outlined` | 1 | AppUiIcons.apps / apps_24_regular |  |
| `work_outline_rounded` | 4 | AppUiIcons.briefcase / briefcase_24_regular |  |
| `work_rounded` | 3 | AppUiIcons.briefcase / briefcase_24_regular |  |
