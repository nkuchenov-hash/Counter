#!/usr/bin/env python3
"""P0 invariant: one canonical mobile nav and no overlapping action layer."""
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[2]
def read(name):
    return (root / name).read_text(encoding="utf-8")

shell = read("lib/app/shell/shared/shell_chrome.dart")
nav = read("lib/app/shell/phone/shell_bottom_navigation.dart")
phone = read("lib/app/shell/phone/phone_shell_frame.dart")
settings = read("lib/features/profile/menu/life_os_settings_tabs_page.dart")
glass = read("lib/core/widgets/app_glass_edge_fade.dart")
issues = []
def require(condition, message):
    if not condition:
        issues.append(message)

primary = [p for p in (root / "lib").rglob("*.dart")
           if "class ShellCompactBottomNav" in p.read_text(encoding="utf-8")]
require(len(primary) == 1 and primary[0].as_posix().endswith(
    "/app/shell/phone/shell_bottom_navigation.dart"),
    "CANONICAL_NAV_OWNER: exactly one ShellCompactBottomNav owner")
require(shell.count("bottomNavigationBar: LayoutBuilder(") == 1,
        "SHELL_NAV_SINGLE_INSTANCE")
require(shell.count("PhoneShellBottomNavigation(") == 1,
        "SHELL_NAV_SINGLE_CONSTRUCTOR")
require(phone.count("ShellCompactBottomNav(") == 1,
        "PHONE_NAV_MUST_DELEGATE_TO_CANONICAL_COMPONENT")
require("extendBody: !desktopShell" in shell and
        "extendBody: false" not in shell,
        "FROSTED_DOCK_MUST_SAMPLE_SCROLLING_BODY_UNDERNEATH")
require("AppGlassEdgeFade(" not in shell and
        "AppGlassEdge.bottom" not in shell and
        "extendBody: !desktopShell" in shell,
        "SHELL_MUST_NOT_BUILD_DUPLICATE_NAV_BACKDROP")
require(phone.count("AppGlassEdgeFade(") == 1 and
        phone.count("Positioned(") == 1 and
        "AppGlassEdge.bottom" in phone and
        "kPhoneShellDockFadeHeight = 176" in phone and
        "blurSigma: 14" in phone and
        "StackFit.expand" in phone and
        nav.count("AppGlassEdgeFade(") == 0 and
        nav.count("Positioned(") == 0 and
        nav.count("AppFrostedNavigationPanel(") == 1,
        "FULL_HEIGHT_PHONE_SHELL_OWNS_FADE_DOCK_OWNS_ONLY_CAPSULE")
require("AppGlassEdgeFade(" in settings and
        "AppGlassEdge.top" in settings,
        "TOP_HEADER_MUST_USE_CANONICAL_EDGE_FADE")
require(glass.count("class AppGlassEdgeFade") == 1 and
        glass.count("class AppFrostedNavigationPanel") == 1 and
        "ClipRRect(" in glass and "BackdropFilter(" in glass,
        "GLASS_COMPONENTS_MUST_BE_CENTRALIZED_AND_CLIPPED")
require("seamlessGlass" not in nav and
        "seamlessGlass" not in phone and
        "seamlessGlass:" not in shell and
        "surfaceColor: AppGlassEdgeFade.bottomNavigationFadeColor(scheme)" in phone and
        "IgnorePointer(" in glass,
        "ONE_DOCK_MATERIAL_ACROSS_ALL_MOBILE_DESTINATIONS")
# Feature pages cannot reimplement the root navigation or its full-width fade.
for feature in ("timeline", "lists", "planning", "calendar"):
    for file in (root / "lib/features" / feature).rglob("*.dart"):
        content = file.read_text(encoding="utf-8")
        if "ShellCompactBottomNav(" in content or "PhoneShellBottomNavigation(" in content:
            issues.append("DUPLICATE_FEATURE_NAV: " + str(file.relative_to(root)))
require("List<Widget> get _stableShellPages" in shell and
        "..._stableShellPages" in shell and
        "_stableLocale == locale" in shell,
        "SWITCHING_MUST_REUSE_STABLE_PRIMARY_SCREENS")
# No second root-nav widget may be silently added to a shell fragment.
for file in (root / "lib/app/shell").rglob("*.dart"):
    if file.name == "shell_bottom_navigation.dart":
        continue
    content = file.read_text(encoding="utf-8")
    if re.search(r"\b(?:BottomNavigationBar|NavigationBar)\s*\(", content):
        issues.append("DUPLICATE_ROOT_NAV: " + str(file.relative_to(root)))

# Ordinary secondary routes must delegate to the one back/title primitive.
# Fullscreen task editors with explicit Cancel/Close, SearchDelegate query
# navigation, the Notes editing toolbar and day pagination are not page titles.
secondary_headers = {
    "settings/categories/category_list_view.dart": "AppHeader.page(",
    "paths/paths_page.dart": "AppHeader.page(",
    "profile/menu/life_os_menu_page.dart": "AppHeader.page(",
    "profile/menu/life_os_settings_tabs_page.dart": "AppHeader.page(",
    "settings/people/people_settings_page_impl.dart": "AppSettingsBreadcrumbBar(",
    "profile/profile_view.dart": "AppSettingsBreadcrumbBar(",
    "profile/tag_settings_hub.dart": "AppSettingsBreadcrumbBar(",
    "profile/tag_manager_page.dart": "AppSettingsBreadcrumbBar(",
    "profile/tag_settings_view.dart": "AppSettingsBreadcrumbBar(",
    "profile/tag_default_duration_settings_view.dart": "AppSettingsBreadcrumbBar(",
    "profile/menu/life_os_planning_settings_page.dart": "AppSettingsBreadcrumbBar(",
    "profile/menu/life_os_notes_settings_page.dart": "AppSettingsBreadcrumbBar(",
    "profile/menu/life_os_sync_status_page.dart": "AppSettingsBreadcrumbBar(",
    "viktor/viktor_chat_layout.dart": "AppSettingsBreadcrumbBar(",
    "notes/notes_image_tools.dart": "AppSettingsBreadcrumbBar(",
    "dev/component_lab_view.dart": "AppSettingsBreadcrumbBar(",
}
for relative, primitive in secondary_headers.items():
    require(primitive in read("lib/features/" + relative),
            "SECONDARY_HEADER_MUST_DELEGATE: " + relative)

header = read("lib/core/widgets/app_settings_breadcrumb_bar.dart")
header_role = read("lib/core/widgets/app_header.dart")
require("final header = AppHeader.page(" in header and
        "typedef AppSettingsBackHeader = AppHeaderPage;" in header and
        header_role.count("class AppHeaderPage ") == 1 and
        header_role.count("icon: Icons.arrow_back_rounded,") == 1 and
        "variant: AppIconButtonVariant.frosted" in header_role and
        "shape: AppIconButtonShape.circular" in header_role and
        "size: AppIconButtonSize.l" in header_role and
        "overflow: TextOverflow.ellipsis" in header_role,
        "ONE_CANONICAL_BACK_TITLE_PRIMITIVE")
require(all(("factory AppHeader." + name + "(") in header_role
            for name in ("page", "section", "sheet", "editor")),
        "HEADER_ROLE_VARIANTS")
header_consumers = {
    "features/paths/paths_page.dart": "AppHeader.section(",
    "features/timeline/timeline_header_controls.dart": "AppHeader.section(",
    "features/settings/categories/category_list_view.dart": "AppHeader.section(",
    "features/shared/planning_task_edit_sheet.dart": "AppHeader.editor(",
    "features/shared/timeline_record_edit_sheet.dart": "AppHeader.editor(",
    "shared/categories/picker/category_tree_picker.dart": "AppHeader.sheet(",
}
for relative, primitive in header_consumers.items():
    require(primitive in read("lib/" + relative),
            "HEADER_VARIANT_MUST_DELEGATE: " + relative)
for file in (root / "lib").rglob("*.dart"):
    content = file.read_text(encoding="utf-8")
    require(not re.search(r"\b(?:AppSettingsBackHeader|AppDesktopSectionControlRow|EditorV45Title)\s*\(", content),
            "LEGACY_HEADER_CONSTRUCTOR: " + str(file.relative_to(root)))
    if file.relative_to(root).as_posix() != "lib/core/widgets/app_header.dart":
        require(not re.search(r"\bAppHeader(?:Page|Section|Sheet|Editor)\s*\(", content),
                "HEADER_MUST_USE_NAMED_VARIANT: " + str(file.relative_to(root)))
# Only two feature AppBars have modal-editor Close/Cancel semantics. Match
# their owning editor classes as well as the exact count, so a new raw
# secondary AppBar in the same file cannot inherit a blanket exemption.
raw_appbar_exceptions = {
    "notes/drawing_canvas_page.dart": "class _DrawingCanvasPageState",
    "notes/notes_image_tools.dart": "class _NotesImageCropPageState",
}
raw_arrow_allowance = {
    "dev/component_lab_view.dart": 2,  # canonical button lab example + label
    "notes/widgets/notes_editor_screen.dart": 2,  # special Done/editor toolbar
    "planning/settings/default_plan_category_search.dart": 1,
    "planning/settings/default_plan_timezone_search.dart": 1,
    "timeline/timeline_workspace_day_arrows.dart": 1,
    "planning/widgets/planning_day_swipe_region.dart": 1,
}
raw_arrow = re.compile(r"\bIcons\.(?:arrow_back(?:_ios(?:_new)?)?|chevron_left|keyboard_arrow_left)(?:_rounded|_outlined|_sharp)?\b")
for file in (root / "lib/features").rglob("*.dart"):
    relative = file.relative_to(root / "lib/features").as_posix()
    content = file.read_text(encoding="utf-8")
    direct_bars = list(re.finditer(r"\bAppBar\s*\(", content))
    if direct_bars:
        owner = raw_appbar_exceptions.get(relative)
        require(owner is not None and len(direct_bars) == 1 and
                content.find(owner) >= 0 and
                content.find(owner) < direct_bars[0].start() and
                "Icons.close_rounded" in content[direct_bars[0].start():],
                "RAW_SECONDARY_APPBAR: " + relative)
    require(len(raw_arrow.findall(content)) <= raw_arrow_allowance.get(relative, 0),
            "AD_HOC_SECONDARY_BACK_ARROW: " + relative)

categories = read("lib/features/settings/categories/category_list_view.dart")
paths = read("lib/features/paths/paths_page.dart")
require("AppSettingsShellBackScope(" in categories and
        "AppSettingsShellBackScope(" in paths and
        "activeTab: shellPageIndexListenable" in shell and
        "canPop: selectedTab != tabIndex" in header,
        "SECONDARY_SHELL_BACK_MUST_BE_ACTIVE_TAB_SCOPED")
require("TextButton.icon(" not in categories[categories.index("Widget _mobileHeader()"):],
        "CATEGORY_HEADER_NO_PARENT_BREADCRUMB")
notes_settings = read("lib/features/profile/menu/life_os_notes_settings_page.dart")
require(notes_settings.count("'Заметки и списки' : 'Notes & lists'") == 1,
        "NOTES_SETTINGS_TITLE_MUST_NOT_REPEAT")
list_filters = read("lib/features/lists/lists_filters.dart")
require("builder: (_) => TagManagerPage(" in list_filters and
        "standaloneTitle: t(locale, 'lists_manage_tags')" in list_filters,
        "LIST_TAG_MANAGER_MUST_HAVE_ONE_ROUTE_HEADER")

if issues:
    print("canonical_navigation_law: FAIL")
    for issue in issues:
        print("  - " + issue)
    sys.exit(1)
print("canonical_navigation_law: PASS")
