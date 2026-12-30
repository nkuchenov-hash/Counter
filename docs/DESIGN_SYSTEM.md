## Header role — consolidated candidate (2026-12-30; review only)

- One heading role owned by `lib/core/widgets/app_header.dart`: `AppHeader.page` (back + title + actions), `AppHeader.section` (desktop section title + controls), `AppHeader.sheet` (ordinary sheet title), `AppHeader.editor` (editable title, close/done, context while writing). Named constructors expose only role-appropriate properties.
- Existing approved geometry, styles, actions, focus and host shell stay unchanged in the consolidation candidate. `AppSettingsBreadcrumbBar` remains the AppBar adapter and owns the approved glass; editors retain host persistence. No pending glass or content-spacer decisions are included.
- Historical names `AppSettingsBackHeader`, `AppDesktopSectionControlRow`, `EditorV45Title` remain aliases for compatibility only; no separate implementations. Do not call them in production code. New equivalent consumers compose the named variant from the common role.
- Variants are implementation contexts, not distinct design-system families. Unification does not authorize a new type scale, spacing system, or changes to other visually/behaviorally different headers. Each further visual change must first be reviewed in its actual scenarios.

## Dark Settings chrome and layered palette (2026-11-19)

- The dark theme is one achromatic graphite system owned by `AppColors.darkColorScheme()`: canvas `#101010`, low `#181818`, container `#212121`, raised card `#282828`, prominent input `#373737`. Primary text/actions use `#F2F2F2`, secondary text `#BDBDBD`, outlines `#5A5A5A`/`#444444`. Light-theme tones are unchanged.
- Dark Settings category icons preserve their existing saved hue families but use a 18% shade-500 tint blended over the raised card, with readable shade-200 pictograms. Do not change persistent category/tag swatches; dark text/icon rendering is presentation-only.
- The mobile Settings Back action is `AppIconButton(size: l, shape: circular, variant: frosted)`: **48dp**, white/high-contrast glyph, 1dp circular rim, 12px backdrop blur fully clipped within the circle. No shadow, top glint, external gradient, or oversized blur region. The canonical `AppGlassEdgeFade` behind the fixed header remains unchanged.
- Appearance/theme previews derive from the actual light/dark `ColorScheme`; screenshots and the theme picker must show the same palette.
- The ordinary secondary page title variant is `AppHeader.page` (inline pinned row or the `AppSettingsBreadcrumbBar` AppBar adapter). Optional inline actions retain their original callbacks; the title ellipsizes before pushing actions out of bounds. Never recreate the arrow/title row or show the parent name as a visible breadcrumb. The canonical navigation guard checks raw AppBars and ad hoc back arrows, with scoped exceptions for modal Close/Cancel editors, Notes editing controls, search delegates, the component lab sample and day paging.

## Approved seamless glass feather — canonical design-system component (2026-11-18)

- The user-approved top and bottom fades are **the single canonical `AppGlassEdgeFade`**, owned by `lib/core/widgets/app_glass_edge_fade.dart`. Never implement new or per-screen replacement gradients, flat opacity masks, full-width navigation backplates, or independent frosted-header effects.
- Preserve the approved ten-stop continuous fade curve (0, .12, .32, .48, .62, .74, .83, .90, .95, 1), its distinct top/bottom tints, and its near-zero tail *before* the visual boundary. Preserve the `ShaderMask` and `BackdropFilter` layering; this prevents horizontal fade seams while scrolling. Header blur remains 16, Settings footer blur 14.
- On phone Settings, the title remains pinned and the scroll content may pass behind it. The noninteractive top glass extends to `topInset + 162`. The **single `ShellCompactBottomNav` component** now owns the bottom fade (176 logical px, blur sigma 14) AND its floating capsule on every compact tab (Timeline, Planning, Calendar, Lists, Settings). It uses the surrounding canvas color but never tab-specific geometry or opacity. Do not shorten/disable blur on individual tabs. **Neither fade geometry nor alpha/stops should change to solve content spacing.**
- The top gap to the profile/menu is solely the scroll body's leading spacer in `LifeOsSettingsTabsPage`; reduce this spacer for a compact first-screen layout without moving the pinned title, editing its glass component, or changing scroll overlap. Protect this separation with regression checks.
- The dock remains one shared `ShellCompactBottomNav` inside `AppFrostedNavigationPanel` with the same styling across tabs.

## P0 mobile shell navigation — one owner and no overlap (2026-11-16)

- `ShellCompactBottomNav` in `lib/app/shell/phone/shell_bottom_navigation.dart` is the **only** mobile primary navigation component on every tab, including Settings. A new menu widget, tab-specific imitation, duplicated frosted background, or parallel navigation implementation is prohibited.
- `AppGlassEdgeFade` in `lib/core/widgets/app_glass_edge_fade.dart` owns both header and bottom blur/feather behavior; screens may choose top/bottom orientation, not copy its shaders. The glass is noninteractive.
- Shell chrome uses `extendBody: true` for one floating capsule above continuously scrollable content. **The shell must not paint a second bottom fade**; only `ShellCompactBottomNav` composes the canonical `AppGlassEdgeFade(bottom)` behind its clipped capsule, with `IgnorePointer` and no full-width solid plate. `PhoneShellBottomNavigation` is a delegate only. Feature screens must not render independent root navigation or full-width navigation backplates; list end clearance keeps the last item reachable.
- Code changes may not waive these invariants through ad-hoc UI choices. Both Architecture Guard and Android release invoke `scripts/audit/canonical_navigation_law.py`, and widget geometry tests verify action separation.

## Canonical screen-level actions (2026-11-17)

- Phone and desktop screens compose `AppButton` and `AppIconButton` from `lib/core/widgets/`; they must not recreate equivalent feature-local Material/InkWell button shells.
- `AppIconButtonShape.circular` is the canonical circular icon-action variant. Standard rounded controls remain the default; size `s/m/l`, `variant`, `selected`, and `loading` are parameters of the same component.
- Calendar floating Today/Add actions, Lists view/checkbox/settings icons, mobile Notes library folder/new/view controls, and Planning bulk-edit controls use those canonical buttons. No parallel `_CalendarFloatingTextButton`, `_CalendarFloatingAddButton`, `_HeaderSegBtn`, or `_MobileRoundAction` may be reintroduced.
- App-owned action controls occupy the layout space above the canonical `ShellCompactBottomNav` hit region. The noninteractive `AppGlassEdgeFade` may extend visually into the scroll area but cannot intercept taps or substitute for reserved navigation space.
- `test/shell_form_factor_test.dart` is a release gate for these canonical-action contracts. Runtime screenshots on real Android and iOS remain necessary to validate blur appearance, typography and GPU performance.

## Text optical centering in canonical input (2026-11-09)

- A geometrically centered 21 px editor is insufficient on Web: rendered typed Onest glyph ink was approximately four physical pixels low at browser DPR 1.5 in the production Timeline screenshot. `AppControlTokens.singleLineOpticalOffsetY` moves only the editable text and caret on Flutter Web; the separately rendered hint is already centered and stays put, as does native text.
- Keep the external capsule and focus hitbox stationary. Chrome widget tests use a fallback font because loading Onest there can hang; their raster tolerance is 1.5 logical px. Native Onest tests retain a 3 px tolerance. Live-browser Onest screenshot acceptance is a separate requirement (target <=1.5 logical px), not something the fallback-font test can prove.

## Canonical quick-entry text/input contract (2026-11-09)

- AppControlTokens.height is 44 logical px for standard single-line AppTextField, medium AppButton, medium AppIconButton, and AppQuickEntryRow. Radius is half the height (22 px), keeping full capsule ends and the shared 8 px input/action gap.
- The compact one-line editor retains its proven 21 px centered line box for both typed text and the visible hint; expanding the surrounding capsule must not shift either baseline. Painted controls are still equal in height, tested at device pixel ratios 1/1.5/2.
- AppQuickEntryRow must focus from its whole painted input surface, including top/bottom padding. In Timeline, the shared FocusNode belongs only to the visible active day, never hidden/offscreen fields.

## Settings visual contract (refined 2026-11-06)

- **Keep bundled Onest.** Settings titles use 16 px / medium 500 with crisp neutral `#282828` ink; captions remain regular 400 / `#707070`. Do not substitute another font.
- All light-theme pages, including Settings, Timeline and Plans, use `AppColors.appBackground` `#F7F7F7`. Cards stay white and **borderless**; desktop sidebar remains separate `#F4F4F4`. Settings must inherit the global semantic palette, never define a second one.
- Each menu row uses the shared `AppNeutralTones.gray200` `#E5E5E5` hover fill. Hover covers exactly one full-width row with **no animation**: nested animations previously caused flicker/sparkling on pointer movement.
- Grouped navigation rows have a minimum 74 px height with a 42 px leading icon. The first and last row keep an 8 px edge inset *inside* the full-width hover, resulting in 24 px icon-to-card spacing at top, bottom and left. Adjacent icon tiles have at least 30 px vertical separation. Group-to-group gaps are reduced instead of compressing row content.
- Dividers are **always visible**, 1 px, inset to the text column, and use `AppColors.settingsDivider` (`#E5E5E5`, light) or `AppColors.darkSettingsDivider` (`#404040`, dark). Hover never erases them. Navigation chevrons are intentionally subdued (`AppColors.settingsChevron` = `#A3A3A3` on light surfaces, `darkSettingsChevron` in dark mode), not full-strength body-text ink. These are shared semantic tokens, never screen-local colors.
- Header stays white; LIFE OS appears once at the top. No changes to navigation routes, settings persistence or app data.

## Canonical Settings composition (2026-11-06)

- `ShellSideNavigation` is the sole desktop primary navigation; `LifeOsMenuPage` supplies a **single content column** and settings category index, not its own sidebar.
- `AppSettingsPageBody` owns a **full-page-width scroll viewport**, keeping the scrollbar at the far right; its inner content remains centered with `settingsContentMaxWidth` (960 px wide desktop) and 24 px horizontal insets. **Only Timeline and Plans** adopt this content width on desktop through `ShellTabHost`; other destinations do not.
- `AppSettingsNavigationGroup`, `AppSettingsNavigationRow`, `AppSettingsMenuIcon`, and `AppSettingsSectionCard` are the shared settings building blocks. Category navigation consistently opens a category detail; leaf controls keep their existing persistence owner.
- Profile content reuses those same components; do not add a second desktop preferences tab hub or duplicate shell headings/branding. Different settings destinations must not share a misleading generic route.

# Design System

The Life OS design system makes Figma the visual source of truth and Flutter canonical components the executable source of truth. Feature screens must compose shared components, not recreate local copies.

## Goal

- One visual decision changes everywhere.
- Figma components map to named Flutter components.
- Canonical Flutter components live in `lib/core/widgets/` unless they are intentionally feature-shared in `lib/features/shared/`.
- Variations are parameters, not copied widgets.
- Component Lab shows the current executable component state for admin review.

## Semantic palette contract (categories, tags, UI chrome)

- **UI color ownership across all features:** Chromatic UI accents must come from eleven canonical category/tag families in `lib/core/life_color_compat.dart` or explicit status roles in `lib/core/app_colors.dart`, not local literals or Flutter chromatic swatches. Monochrome surfaces use a full white-gray-black scale in `AppNeutralTones` / `ColorScheme`. The strict audit `scripts/audit/semantic_color_tokens.py` enforces this for all `lib/` Dart sources. Illustration material colors are centralized separately; user-saved custom colors remain allowed.
- **One palette owner:** `lib/core/life_color_compat.dart` defines nine semantic hues plus neutral gray and optional black (lists/rest/system); `lib/core/category_color_palette.dart` exposes their ordering and hierarchy. Category creation, the appearance editor and the tag color chooser use these same families. `lib/core/app_colors.dart` owns the shared achromatic white/gray/black surface scales for light and dark themes and action/status roles used across the app.
- **Global neutral canvas:** `AppColors.appBackground` uses pure neutral #F7F7F7, cards are pure white #FFFFFF, and all default surface/border/muted colors are true grayscale tokens. Do not reintroduce bluish gray (`R != G != B`) in interface chrome; category-tinted surfaces are derived from canonical accents with transparency.
- **Hierarchy:** new root category = shade 600, child = 500, grandchild and deeper = 400, without sibling-order variation. Children inherit their parent's color **family**, not a separate random hue; cap at 400 to avoid invisible pale colors. The chooser offers only 400/500/600 instead of ten near-white/near-black choices.
- **Backwards compatibility:** do not batch-update PocketBase `categories.color_value` or `tags.color`. Existing saved colors and manually customized category colors remain stored intact. The exact historical **official palette shades** render through the corresponding new family colors (without a database write); other custom values are not remapped. New choices use canonical colors, and the tag picker retains custom HEX values.
- **Tags:** stored tag colors determine their semantic family across Timeline, Plans, Lists and tag manager. Previous official shade values are resolved to the current canonical family for display, while unrelated custom HEX colors stay exact. Apply the user-approved yellow **#FFD000**, 16% translucent fill, **#B18900** text, and 74% border alpha in `tag_contrast.dart`. Its bright yellow text is a deliberate exception to the small-text contrast target.
- **Semantic roles are distinct:** primary actions remain dark/neutral; success, danger, disabled, active and selection states preserve their meaning. Do not repurpose the green success color or red error color as a generic surface fill. Dark mode uses the same hue identities with contrast-appropriate surfaces, not the literal light-mode background.

## Canonical semantic palette, tuned November 2026

| Family | Shade 500 | Role |
| :--- | :--- | :--- |
| Work / Blue | #286BE3 | Blue |
| Errands / Orange | #FF7900 | Vivid orange; opaque orange text #D95400, not brown |
| Food / Yellow | #FFD000 | Sunny yellow |
| Movement / Green | #48A130 | Green |
| Health / Teal | #008F87 | Turquoise |
| Transport / Sky | #47BCE9 | Sky blue |
| Study / Purple | #725EB5 | Violet, restored instead of navy |
| Entertainment / Red | #EF3B3B | Clean bright red; avoids burgundy |
| People / Pink | #FF79AA | Warm classic pink without lilac undertone |
| Special / Black | #000000 | Real solid black chip with white text, especially urgent |
| Neutral / Gray | #9A9A9A | Light neutral gray |

- Eleven families are sourced from the canonical material color tokens, with 50–900 shade ramps. Both the category appearance picker and tag color picker use precisely the same shade-500 palette and **rainbow-order swatches**: red → orange → yellow → green → teal → sky blue → blue → violet → pink → gray → black. Pink is placed after violet because it is non-spectral; gray and black are separate neutral choices. **Changing picker order never changes the existing nine-family automatic root-category allocation**, stored colors, or category hierarchy. Black and gray are never automatically assigned to new root categories.
- Category nesting remains shade 600 / 500 / 400 (root / child / descendants); category stripe and tag icon contrast adapt in dark mode without rewriting saved colors.
- **Approved yellow settings:** base #FFD000, background plate 16% alpha over the actual app surface, text and foreground #B18900, and yellow border 74% alpha over surface. All yellow tag modes use these same approved choices; neither brown text nor a solid yellow chip is permitted. This user-approved gold foreground improves contrast on white versus the prior #E1B400 text; its small-text contrast is still below 4.5:1 and is an explicit user-approved visual tradeoff.
- **Approved pink settings:** base #FF79AA, translucent fill 16% over the real surface, opaque pink text #D25888, and translucent border 60%. These exact settings also apply to the tag-manager avatar and compact empty-chip presentation. Pink is a consciously chosen 3:1+ contrast treatment on light and dark tinted plates, not an automatic dark/light tone substitution.
- **Vivid orange:** base #FF7900, 22% translucent fill, #D95400 opaque foreground on light surfaces, shade 400 on dark, and 78% orange border. No brown foreground or washed-out peach border.
- **Pure-black tags:** #000000 text chips are solid black with white text; black icon backgrounds likewise display white icons. Old neutral-gray values for the user-defined tag named `urgent` render as black, while custom non-neutral `urgent` colors remain untouched; data is not migrated.
- Other chromatic families (except yellow/pink/orange) keep 26% translucent fill and 55% border alpha. The hue identity must match the palette swatch across Timeline, Plans, Lists, tag manager and category screens.
- Pink and red differ in both hue and lightness. Warm pink #FF79AA uses the approved 16% tint and #D25888 text, while vivid red #EF3B3B retains 26% tint and family-tone text (red 600 on light, 400 on dark). Neither may be shifted to lilac/burgundy by generic contrast adjustment. The explicitly approved pink text target is ≥3:1 on light and dark plates; red continues to target ≥3:1 on light and ≥4.5:1 on dark.
- Preserve exact historical official swatches by mapping to the new canonical family *at display time*; never migrate stored PocketBase category/tag colors. Other custom colors remain unchanged, including user-defined pure black.
- Current shade tokens must not be altered by backward-compatibility maps; regression tests cover idempotence, historical mapping, black tags, approved yellow attributes, and pink-versus-red label hue separation.

## Palette clarity and offline category color edits

- Category hue families form **one horizontal row**, never multiple wrapped rows. The three selectable intensities (400/500/600) must be visible beneath a fine divider, with subtle separators between tones.
- **Mandatory icon style consistency:** Mixing visibly different icon styles in LIFE OS is prohibited. Fluent is the reference artwork for ordinary and category icons. At the same rendered size, (1) line thickness must be identical to the Fluent reference, (2) icon artwork must occupy the same standard optical art box/viewport (not just the same widget dimensions), and (3) the number of painted pixels (alpha-weighted coverage) must be comparable to Fluent subjects of similar complexity, without requiring mathematically equal areas for different silhouettes. Measure with the same foreground color, background and rendered size; compare outline with outline and filled with filled separately. Match rounded ends/corners, visual center and density. Compare actual rasterized masks at 20, 24 and 32dp, not SVG metadata or nominal stroke values alone. An external licensed source may supply a missing subject only after its artwork is optically harmonized with Fluent; never ship its discordant original style merely to increase catalog coverage. Outline/filled variants must represent the same subject and use genuine separate artwork (no fake layers/strokes). Preserve stable icon keys, tint and existing user selections; keep source and license notices. Every changed icon family must pass visual review in a comparative row against existing Fluent icons, in outline and fill where supported, in light/dark at the actual 20–32dp category sizes. Compare old/new renderings and require owner approval for any visible changes; automated checks of keys, source, parsing and variants do not replace this visual QC. Legacy icon roles already approved for specialized surfaces remain unchanged until their own reviewed migration; they are not precedent for mixing mismatched artwork in a new surface. The approved Material Rounded variant 2 consists only of faucet, vacuum, mop, iron, kettle, blender, skillet and coffee maker: use the pinned variable font extraction, target optical stroke 1.2dp at 24dp and 20.4dp art box, with genuine FILL=0/1 pairs. The remaining ten separately approved adaptations use a single normalized source vector (six Phosphor Light and three Health Icons outlined/filled pairs, one outline-only Hugeicons sink) with the same optical artwork box and target outline thickness. The checked-in reviewed geometry, original source hashes, flattened Flutter runtime hashes and exact regeneration are in `scripts/manual/category_icon_remaining_optics.json` and `scripts/manual/category_icon_optical_geometry.py`. Exact reviewed output hashes are regression-tested; the four Fluent SVG supplements and all other original font glyphs remain unchanged.
- **Approved category icon v7:** Keep the saved shade-600 / 500 / 400 accents unchanged. Small category icon plates use actual alpha over their surrounding surface: yellow 21% / 17% / 13% (root / child / nested), other official colors 18% / 15% / 12%. Do not preblend beige or convert transparent tiles to solid yellow. Use bright optical yellow icon ink from `kCategoryYellowGlyphTones`; category outline and filled icons use exactly one original Fluent glyph or one pinned licensed SVG in `CategorySvgIcon`, without a synthetic stroke or duplicate layer, irrespective of hue and screen. Old glyphs remain unchanged. The editor selector shows the same actual selection and tint as its header; no name-driven automatic replacement. Only genuine filled variants can be switched on. Both icon galleries share global bilingual search. The category picker opens on All (everyday subjects first), with Favorites and a star; the separate collection editor retains its existing modes. Filled icon styles remain unmodified; selected rows remain neutral.
- The neutral grey family is **achromatic** at every tone: red, green and blue channel values must match.
- Color, icon and name changes are immediate Brain-owned optimistic edits; the UI never waits for PocketBase. The same owner-scoped category edit journal survives offline/restart and is drained by the existing SyncManager on reconnect.
- Routine remote failures do not roll back a local color or produce an interruptive error. Failure to save on the *device itself* is different: retain recovery and warn clearly. Never allow an old server response to overwrite a newer locally chosen color.
- Legacy automatic category recoloring is disabled. Existing custom category/tag colors are never silently migrated.

## Naming Contract

Figma component names should stay clean and designer-facing. Flutter component names should stay app-namespaced and code-owned.

| Figma name | Flutter name |
| :--- | :--- |
| `Button` | `AppButton` |
| `Icon Button` | `AppIconButton` |
| `Text Field` | `AppTextField` |
| `Completion Checkbox` | `PlanCardCheckbox` |
| `Card` | `AppTaskCard` or `AppCard` |
| `Chip` | `AppTagChip` / `AppCategoryChip` |
| `Tabs` | `AppSegmentedTabs` |
| `Sheet / Edit` | `showAppEditSheet` + `AppEditSheetSurface` |
| `Header` | `AppShellHeader` |
| `Reorder` | `AppReorderableList` + `AppReorderHandle` / `AppHoldToReorderListener` |

For buttons specifically:

| Figma component | Flutter component |
| :--- | :--- |
| `Button / Primary / M` | `AppButton.primary(size: AppButtonSize.m)` |
| `Button / Secondary / M` | `AppButton.secondary(size: AppButtonSize.m)` |
| `Button / Danger / M` | `AppButton.danger(size: AppButtonSize.m)` |
| `Button / Ghost / S` | `AppButton.ghost(size: AppButtonSize.s)` |
| `Button / Outlined / M` | `AppButton.outlined(size: AppButtonSize.m)` |

Do not rename the Flutter class to `Button`; keep `AppButton` as the executable source of truth.

For icon buttons specifically:

| Figma component | Flutter component |
| :--- | :--- |
| `Icon Button / Standard / M` | `AppIconButton(variant: AppIconButtonVariant.standard, size: AppIconButtonSize.m)` |
| `Icon Button / Danger / M` | `AppIconButton(variant: AppIconButtonVariant.danger, size: AppIconButtonSize.m)` |
| `Icon Button / Selected / M` | `AppIconButton(selected: true, size: AppIconButtonSize.m)` |

For cards specifically:

| Figma component | Flutter component |
| :--- | :--- |
| `Card / Task / Default` | `AppTaskCard(type: AppTaskCardType.task, state: LifeCardState.normal)` |
| `Card / Task / Done` | `AppTaskCard(type: AppTaskCardType.task, state: LifeCardState.completed)` |
| `Card / Task / Selected` | `AppTaskCard(type: AppTaskCardType.task, state: LifeCardState.selected)` |
| `Card / List / Backlog` | `AppTaskCard(type: AppTaskCardType.backlog, density: LifeCardDensity.compact)` |
| `Card / Timeline / Running` | `AppTaskCard(type: AppTaskCardType.timeline, state: LifeCardState.active)` |
| `Card / Task / Metadata` | `AppTaskCard(tags: ..., checklistCount: ..., notes: ..., repeats: true)` |

## Figma → Flutter Mapping Format

Use this mapping for every canonical component:

| Figma component | Flutter component | File | Variants / parameters | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `Component / Variant` | `AppComponentName` | `lib/core/widgets/...` | `variant`, `size`, `state`, `icon`, etc. | Behavior and migration notes |

Each mapping must answer:

- What is the Figma source component?
- What Flutter widget is the single executable source?
- Which variants are parameters?
- Where is it allowed to be used?
- Which legacy local copies should migrate to it?

## Token Categories

### Colors

- Semantic colors: primary, secondary, surface, error, outline, success/warning when introduced.
- Component colors must use theme/color tokens, not hardcoded feature-local palettes, except for data-driven colors such as category/tag colors.

### Typography

- Use theme text styles first.
- Component-specific typography should be centralized in the canonical component.
- Avoid feature-local font-size overrides unless the canonical component exposes a parameter.

### Spacing

- Standard spacing scale should be represented as reusable constants before broad migration.
- Feature screens may compose layout spacing, but component inner padding belongs to the component.

### Radius

- Radius tokens should distinguish pills, cards, sheets, inputs, and icon containers.
- Do not hardcode new local radii for duplicate component types.

### Elevation / Shadow

- Elevation should communicate interactivity and layering.
- Card/sheet shadows belong to canonical card/sheet components.

### Motion

- Motion should be short, predictable, and tied to state changes.
- Drag/reorder and sheet animations must not block input.
- Reorder updates local order before persistence; network or PocketBase revision writes never own drag motion.

## Canonical Component Categories

### Action Buttons

- Current canonical: `AppButton` in `lib/core/widgets/app_button.dart`.
- Figma `Button` maps to Flutter `AppButton`.
- Current variants: primary, secondary, danger/destructive, ghost, outlined.
- Current sizes: `AppButtonSize.s`, `AppButtonSize.m`, `AppButtonSize.l`.
- Width behavior: content-width by default, full-width with `fullWidth: true`.
- Raw `FilledButton`, `OutlinedButton`, `ElevatedButton`, and `TextButton` are forbidden in feature screens for app actions unless listed as temporary legacy in `docs/reports/DESIGN_SYSTEM_INVENTORY.md`.

### Icon Buttons / Icon Actions

- Current canonical: `AppIconButton` in `lib/core/widgets/app_icon_button.dart`.
- Figma `Icon Button` maps to Flutter `AppIconButton`.
- Current variants: standard, subtle, filled, danger.
- Current sizes: `AppIconButtonSize.s`, `AppIconButtonSize.m`, `AppIconButtonSize.l`.
- App icon-only actions should use `AppIconButton` once migration begins.
- Raw `IconButton` remains legacy allowed temporarily until migrated.
- New feature-screen icon actions should not introduce fresh raw `IconButton` unless documented as temporary legacy.
- Icon-only actions require a tooltip or semantic label where practical.

### Text Fields / Search / Quick Entry

- All form geometry is owned by `lib/core/app_control_tokens.dart` (`40px` compact standard height, `20px` full-pill radius, `16px` text, `8px` adjacent-control gap); `AppTextField`, `AppButton` and `AppIconButton` consume these values. Standard inputs/searches and their neighboring actions must align at the same 40px painted height on web, Android and desktop. Only specialized controls (multi-line editors, date/time inputs) may have an explicitly different height.
- **No independent color owners in feature code.** All interface chromatic and achromatic values must come from `lib/core/app_colors.dart` / `lib/core/life_color_compat.dart` via `Theme.of(context).colorScheme`, named app tokens or saved user data. Settings, Timeline, Planning, Categories and Notes do not own alternate palettes. `scripts/audit/semantic_color_tokens.py --strict-new` blocks newly introduced hardcoded color values (including grayscale) outside the canonical owners.

- Canonical standard one-line input: `AppTextField` in `lib/core/widgets/app_text_field.dart`.
- The approved geometry is the Notes library input: **40px painted height, 20px half-height pill radius, shared fill/border/focus treatment, 16px text**.
- Search is a parameter of the same component (`showSearchIcon: true`), not a separate visual component.
- Timeline/Planning quick entry composes `AppTextField` + `AppButton` at the exact same 40px painted height.
- Raw feature-local `TextField` / `TextFormField` styling for standard one-line app inputs is forbidden. Feature screens must not define their own height, radius, fill, border, padding, hint typography, hover, or focus styling.
- Exceptions are semantic editors/controls that are not standard one-line fields: Notes rich-text blocks, multiline editors, native/specialized picker internals, and other explicitly documented component internals.
- Any future visual input change is made once in `AppTextField` and therefore changes Notes, Timeline, Planning, search, and other migrated one-line fields together.

### Completion Checkbox

- Current canonical: `PlanCardCheckbox` in `lib/core/widgets/plan_time_task_card/plan_card_controls.dart`.
- Figma `Completion Checkbox` maps to this same executable widget on Plan cards and Path action rows.
- Path stages themselves do **not** have a completion checkbox. Their completed state is derived from their child actions; when all actions are done, the stage becomes completed, and reopening any action makes the stage pending again.
- Default control size is **32px** through `PlanCardGeom.controlSize`; completion surfaces must not shrink it to a feature-local compact checkbox.
- Hover, checked-state animation, border/radius, shadow, semantics, and hit target belong to `PlanCardCheckbox`; feature screens must not recreate them with raw Flutter `Checkbox`.
- Row/layout owners align the checkbox with the first line of primary text. Secondary text below the title must not vertically re-center the checkbox.
- Selection-mode behavior and completion-mode behavior are parameters of the same component. Any future size/state variants must be added to the canonical component rather than copied locally.

### Drag / Reorder

- Current canonical: `AppReorderableList`, `AppReorderHandle`, and `AppHoldToReorderListener` in `lib/core/widgets/mouse_drag_scroll_behavior.dart`.
- Figma `Reorder` maps to this shared Flutter mechanism; feature screens own their item/card surface but must not recreate reorder gesture plumbing.
- Use `AppReorderHandle` when an explicit discoverable drag handle is required. Use `AppHoldToReorderListener` when the product interaction is hold-the-surface-to-move, as in Plan cards, Notes blocks, and Paths.
- Canonical surface hold delay is about 300 ms. Normal tap/click behavior remains available until the hold arms movement.
- Reorderable items use stable domain keys; visual position is updated locally as soon as Flutter emits `onReorder`.
- Persistence is asynchronous and must not block drag motion. Failed persistence restores/reconciles the last confirmed order without duplicating items.
- Use `buildDefaultDragHandles: false`; the app-owned explicit handle or delayed surface listener owns drag start so desktop/web/mobile behavior is consistent.
- Nested ordered groups use the same `AppReorderableList`, not feature-local drag code. Set `shrinkWrap: true`, `primary: false`, and non-scrolling physics when the nested list lives inside another scroll/reorder surface; keep stable domain keys at both levels.
- For nested hold-to-reorder surfaces, do not wrap a parent listener around the child reorder region. Scope the parent hold listener to its own header/surface so parent and child delayed recognizers cannot compete for the same hold.

### Timezone Icons

- Current canonical: `AppTimezoneIcon` in `lib/core/widgets/app_timezone_icon.dart`.
- Figma `Icon / Timezone / UTC|London|Moscow|Dubai|New York` maps to `AppTimezoneIcon(timezoneKey: AppTimezoneIconKey...)`.
- The approved style is solid / filled monochrome silhouettes with no circular container, gradients, shadows, mixed line/filled treatment, raster assets, SVG assets, downloaded icon packs, or generated-preview production files.
- Timezone option UI must consume `AppTimezoneIcon`; feature screens must not draw timezone landmarks or access painter internals directly.
- Component Lab must show each timezone icon at 24px, 32px, and 40px for visual review.

### Cards

- Current canonical foundation: `LifeCard` and `AppTaskCard` in `lib/core/widgets/life_card.dart`.
- Figma `Card` maps to the `LifeCard` surface and task/list/timeline rows map to `AppTaskCard`.
- Current states: `LifeCardState.normal`, `selected`, `completed`, `disabled`, `active`.
- Current densities: `LifeCardDensity.regular`, `compact`.
- Current task types: `AppTaskCardType.task`, `backlog`, `timeline`.
- Metadata is parameterized: `tags`, `checklistCount`, `notes`, `repeats`, `timeLabel`, and `activeLabel`.
- V7H is a foundation pass only: `_PlanningTaskCard`, `_BacklogPlanCard`, and `_TimelineRecordCard` remain legacy production cards until scoped migration passes.

### PlanTimeTaskCard (Time mode scheduled plans)

Canonical widget: `PlanTimeTaskCard` in `lib/core/widgets/plan_time_task_card.dart` (`PlanCard` is the production wrapper).

| Rule | Detail |
| :--- | :--- |
| **Duration-responsive layout** | Time View cards change composition by **rendered height**. Equal-duration cards must always resolve to the same rendered height and visual tier, independent of adjacency. |
| **10–15 min / very small** | 32px completion checkbox, title, tags, planned time, trailing Play and Options. No footer/progress is forced into the minimum-height card. |
| **30 min / first footer tier** | Title/tags use a tighter top inset so the card can keep more air between tags and the 2px progress bar while retaining a visible footer and bottom breathing room. |
| **45 min+** | Breadcrumb footer remains pinned to the bottom; the progress separator stays close to the footer instead of floating high above it. 60min+ keeps the live actual-time slot above the progress bar. |
| **Checkbox/content spacing** | Checkbox stays 32×32 with 12px card-edge inset. Time View checkbox → text gap is **12px**. |
| **Vertical rhythm** | Title → tags = **6px** normally. 30min uses 5px; tags → progress is at least 6px and 8px at the 30min anchor. |
| **Progress** | Progress bar is **2px high** and is the only separator between content and footer. No duplicate divider line. Progress → breadcrumbs = **5px** normally and **4px** at the 30min anchor. |
| **Footer** | Category breadcrumbs left, planned time right. Breadcrumbs → bottom edge = **10px** normally and **5px** at the 30min anchor. |
| **Category background icon** | **Every Time View Plan card** shows the category icon as the existing low-opacity, category-colored watermark behind card content. |
| **Play** | Default background is transparent. Triangle is 24×26px, optically shifted 2px right, with **8px rounded corners**. Hover remains explicit. |
| **Hover** | Completion checkbox, Play and Options each keep their own hover feedback and hit target; card hover remains independent. |
| **Completed state** | Existing completion behavior is preserved: checked checkbox, title strikethrough and completed-card opacity/state treatment remain canonical. |
| **Resize affordance** | Existing Time View drag/resize hit zones and scheduling geometry are unchanged by card styling. |

The executable spacing and control tokens live in
`lib/core/widgets/plan_time_task_card/plan_card_geometry.dart`; feature screens must
not recreate local duration-specific copies.

### Chips / Tags

- Current shared chip implementation: `CategoryChip`, `TagChip`, `TagQuickPickStrip`, and `CategoryBreadcrumb` in `lib/core/widgets/chip_component.dart`.
- Future canonical split: `AppTagChip`, `AppCategoryChip`, `AppBreadcrumbChip`.
- Tag/category visual variations should be parameters.
- **Tag pill variants (enforced):**
  - `CategoryChipVariant.compactCard` — task/list card tags; ~22px stadium pills.
  - `CategoryChipVariant.largePicker` — edit sheets, menus, pickers; ~31px base stadium pills for grip; selected total visible height is ~39px because the selected ring is outside the base pill.
  - `TagQuickPickStrip` — horizontal `ListView` (no shrinkWrap); mouse drag + wheel scroll on web.
  - Parent row owns spacing (`ListView.separated` / `SizedBox`); individual pills must not add invisible outer margin/padding.
  - Pills use full stadium radius (`BorderRadius.circular(100)`).
  - Interactive selected tag pills keep the normal chip fill, normal chip text, and normal chip border; selected adds a visible 2px transparent gap plus a 2px brand border outside the normal chip.
  - Selected and unselected interactive tags must not shift inner text/content alignment; no invisible outer margin/padding outside the visible pill or selected ring.
  - Selected ring must shrink-wrap the visible pill only; it must not expand to parent row/card width.
  - Tag pill label text must be optically centered vertically and horizontally inside the base pill using normalized text metrics (`height: 1.0`, strut/leading control); selected state must not change inner text position.

### Tabs / Segmented Controls

- Current shared component: `CompactSegmentedControl` / compact nav controls.
- Planning and Timeline use the same `AppTextModeTab` from `compact_nav_controls.dart`: plain text, 2 px active underline, muted inactive text, no capsule or icons. The former Smart Plan toolbar action is retired; Viktor remains the assistant.
- Future canonical: `AppSegmentedTabs`.
- Raw tab/segment copies in feature screens need migration.

### Headers

- Current canonical: `GlobalAppHeader` for main shell date/time header.
- Future canonical: `AppShellHeader` with explicit variants for shell, secondary route, and compact surfaces.

### Sheets

- Current canonical primary edit-sheet host: `showAppEditSheet` in `lib/features/shared/activity_detail_sheet.dart`.
- Current canonical primary edit-sheet surface/tokens: `AppEditSheetSurface` and `AppEditSheetTokens` in the same file.
- The host owns modal transparency, keyboard inset, `DraggableScrollableSheet`, and the standard 0.88 / 0.42 / 0.95 height behavior. Feature code must not copy those values.
- `ActivityDetailSheet` remains the single domain router: record content → `TimelineRecordSheetContent`; plan/list content → `PlanningTaskEditSheet`.
- Record and plan/list editors are legitimate domain variants, not separate sheet systems. Their save/autosave/recurrence/record-specific content stays separate while shared sheet chrome belongs in `AppEditSheet` components.
- New primary record/plan/list edit entry points must call `showAppEditSheet`; do not add another local `showModalBottomSheet + DraggableScrollableSheet` copy.
- Generic non-edit sheets may still use their own Material surface until a broader canonical `AppSheet` is introduced.

### Inputs

- Future canonical input components should cover text fields, search fields, time/date entry, pickers, and inline editors.
- Date+time selection must follow the Omni-Picker law: one adaptive bottom sheet or full-screen selection, with manual date/time fields synchronized to touch controls. Explicit date-only/time-only sheets show only their relevant controls.
- Timeline record category rows use the saved category glyph and color beside the breadcrumb text, without a separate pill/background/border; the generic chip component remains available to other surfaces.

### Loading / Empty / Error States

- Current canonical: `AppLoading`, `AppEmptyState`, `AppErrorState`.
- Feature-local loading/empty/error placeholders should migrate to these.

## Forbidden Local UI Rule

Feature screens must not directly create raw duplicates of buttons, cards, chips, tabs, headers, completion checkboxes, loading states, empty states, error states, or the primary edit-sheet host when a canonical component exists.

Allowed exceptions:

- Tiny one-off layout glue around a canonical component.
- Material primitives inside the canonical component implementation itself.
- Legacy local UI marked for migration in `docs/reports/DESIGN_SYSTEM_INVENTORY.md`.
- Domain-specific feature content that has no canonical component yet.

## Component Lab

- Location: `lib/features/dev/component_lab_view.dart`.
- Access: admin-only via `profiles.is_admin`.
- Data: sample/mock visual data only.
- Safety: no database writes, no destructive actions, no production user data.
- Every Component Lab example must be labeled with Figma name, Flutter mapping, variant, size, and state where applicable.
- Labels belong to the lab/demo wrapper, not to production components.
- Lab label/spec text is selectable/copyable for design review; this is lab-only and must not make production UI text selectable by default.

### Paths: Options + hold-to-move

For ordered Path stages/items, show `more_horiz` as the visible Options affordance. Tap/click opens Edit; Options does **not** start movement. Hold the stage header to move the stage, and hold the action row to move the action, using `AppHoldToReorderListener`. Do not show a second drag glyph beside Options. Path item detail editing uses a sheet with formulation, final result, optional description/context, optional mini-checklist, and time estimate.


## Desktop shell chrome

On wide desktop layouts, the shell owns the global LIFE OS header and the side-navigation boundary, but it must not inject a duplicate section title above a feature that already owns its heading. `AppHeader.section` is the canonical one-line desktop section row: Timeline pairs its title with List / Stats, Planning pairs its title with its sort selector, Calendar pairs its title with period navigation and Month / Week / Day, Paths pairs its title with Path actions, and Categories pairs its title with category actions. Lists / Notes keep their existing internal title and receive no extra shell title. Profile may retain a shell-owned section heading until its own feature chrome is migrated. Planning and Timeline use the same `AppQuickEntryRow` for their desktop entry line. Its field is the canonical Notes library input promoted to core (`AppLibraryInput`), and the Add/Start primary action is locked to the same 48px height and 14px corner radius. Planning places that entry line directly below the title/mode row and its tags below the entry line. This contract changes desktop chrome only; feature cards, rows, editors, phone chrome, and tablet chrome are not redesigned by it. The obsolete Categories edit-mode toggle and its edit-mode-only drag/reparent chrome are removed rather than preserved as a second UI state.


### Desktop primary-section gutters

- Primary desktop sections use one outer horizontal gutter: `kShellDesktopContentHorizontalPadding = 24px` from the side-navigation divider and from the right window edge.
- The first desktop section row starts at `kShellDesktopContentTopPadding = 6px`. Do not add feature-local top padding above it.
- Section headers, quick-entry rows, calendar surfaces, Timeline/Stats, list/card bodies, Paths folders/detail, Categories bands, Notes/Lists library and Profile settings must align to this same outer gutter. Desktop library/settings shells must not add a narrower centered max-width on top of that gutter.
- Phone/tablet spacing is form-factor-owned and is not changed by this desktop contract.


## Grouped Settings Surfaces (2026-11-06)

LIFE OS settings must use a neutral grouped-navigation layout inspired by the
reference Android screenshots without copying device branding or colors.
Each mobile top-level group is a rounded surface with clear hierarchy,
semantically labelled icon-leading rows, quiet dividers, and chevrons.
Each destination opens or reveals functional controls; do not present
decorative or fictitious connection toggles. Desktop uses the same canonical
row and surface tokens, adapted to available width.

- Canonical components: `AppSettingsNavigationRow`,
  `AppSettingsSectionCard`, `AppMenuActionTile`,
  and `AppSettingsPageBody` in `lib/core/widgets/app_settings_layout.dart`.
- Appearance uses the existing saved system/light/dark theme mode.
- Language, time zone, notification permission, morning prompts and account
  actions must retain existing save/permission/error semantics.
- Calendar integration controls must reflect server-provided status; only
  supported providers with working server OAuth and synchronization may show
  a Connect action.
- Shared sheets and menus must respect device insets, allow scrolling on
  small screens, avoid internal debug flags, and preserve touch hit targets.
- Black/neutral accents only; no copied TECNO orange, beige, or purple.
- Do not claim a new app release until web, Android and desktop CI succeed.

## Settings icons and approved grouped UI (2026-11-06)

- The approved LIFE OS Settings screen uses the existing **Flutter Material Symbols** already shipped with the app, via `AppMenuIcons.icon(AppMenuIconRole)` in `lib/core/widgets/app_menu_icons.dart`. This is an icon-role adapter, not a new or finalized icon library. Keep all icon choices in that one mapping until the separately selected collection is approved.
- Light-mode Settings canvas is `#F7F7F7`; grouped cards are `#FFFFFF`, with subtle `#F4F4F4` icon containers and no card border. Dark mode uses equivalent neutral surfaces, not hard-coded light fills.
- The page, desktop sidebar and mobile destination are named **Settings / Настройки**, never Menu / Меню; the destination uses the shared settings-gear icon role. Search uses the canonical `AppTextField` at 40 logical px high, the same as other search/input controls. All Settings destinations must open working settings or working feature screens, never a visual-only switch or a fake integration status.
- Domain settings have one persistence implementation; feature-local quick menus remain accessible but link to the same canonical settings screens.

## Canonical input contract (2026-11-06)

- **One canonical Flutter input**: `AppTextField` in `lib/core/widgets/app_text_field.dart`. Text, search, email, numeric, password, multiline and validation are variants/parameters of this widget, not separate feature-local control implementations.
- `AppControlTokens` owns standard single-line field and adjacent `AppButton.m` geometry: **40 logical px painted height**, **20 px pill radius (half height)**, **16 px text**, **8 px gap**. Search prefix icons and show/hide suffix icons do not change the painted outer bounds.
- Field labels, when requested, sit above the 40 px input; multiline content can grow. Shared field visuals derive from the active light/dark theme. Screens must not override border, fill, radius, height, padding, or focus style.
- `AppQuickEntryRow` owns the Timeline/Planning adjacent field/action layout; the painted `InputDecorator` and `FilledButton` must have matching top and bottom bounds and the same radius. Widget tests must measure the inner controls, not just their wrappers.
- Rich-text editing surfaces (e.g. document block editors) may retain specialized editors for editing behavior, but simple text/search/forms must migrate to `AppTextField` instead of creating new `TextField` styling.

### Exact painted input geometry (2026-11-06)

- The standard single-line `AppTextField` owns its border and fill in one `DecoratedBox` with exact `AppControlTokens.height` = 40 logical px and `AppControlTokens.radius` = 20 px. The inner text editor is borderless/collapsed and vertically centered. Do not make `InputDecorator` responsible for the visible rectangle of standard text or search controls.
- `AppQuickEntryRow` is one tight 40 px line that stretches and clips both the input surface and neighboring `AppButton.m`. Both painted surfaces must share top/bottom positions, height and corner radius at any pixel ratio.
- For visual QA, compare actual raster pixels at field/button centers at DPR 1, 1.5 and 2, not just their widget layout rectangles. A mismatch blocks deployment.

### Compact capsule appearance — visual correction (2026-11-06)

- Screenshots of the Timeline showed the original input at approximately 46 image pixels tall while the Start action was approximately 72. The intended correction is a **smaller adjacent button**, not a larger input. The canonical default is now a **40 logical px visual capsule**, with **20 px radius**, vertically centered 16 px text, 8 px gap and white/neutral input fill.
- The same `AppTextField` is used for typing and search; the optional 18 px leading search icon is centered vertically and does not change the outer height. Keep text left-aligned inside the input while centering it vertically.
- `AppButton.m` shares the capsule height and exact radius; its medium horizontal padding is 14 px. Keep these measurements in `AppControlTokens`, never locally in Timeline or Planning.
- Regression tests must verify **both visual symmetry and the aesthetic invariant** `radius == height/2` (a capsule rather than weakly rounded rectangle); a geometrically aligned but oversized/square-ish pair is a failure.

- The one-line visual hint is drawn by the canonical input line box itself, not by Flutter's default `InputDecorator` hint baseline. Native editor hint semantics are retained; visual hint visibility is driven by the shared controller. Timeline text entry and Settings search render the same vertically centered 40 px capsule, including inside Settings' neutral `Theme` wrapper.

### Enforced input ownership (2026-11-06)

- `AppTextField` is the **sole owner** of ordinary text and search rendering. Existing callers must select its `variant` or `showSearchIcon` without copying decoration logic. `AppQuickEntryRow` only arranges a field beside an `AppButton`; it is not a separate painter.
- The architecture guard enumerates older raw `TextField` and `TextFormField` usage for migration, rejects new raw instances in feature/app/shared code, and strictly bans raw fields in canonicalized Auth, Profile, Settings search, category creation, and Timeline. Rich-text/block editors remain specialized, not alternate ordinary fields.
- Web deployment is blocked unless the shared input geometry, painted pill corners, centered hint raster, and Settings vs Timeline cross-screen tests pass.

- Optional leading icons, suffix icons, suffix text, and `enableSuggestions` are properties of the **same `AppTextField`**. Feature screens must pass these variants instead of creating a new decorated `TextField`; search uses `variant: AppTextFieldVariant.search`. No local fill/radius/height overrides.

### Complete ordinary field migration and specialized exceptions (2026-11-06)

- Every ordinary search, category/name/text/credential/record, date text entry and message/dialog form must render through `AppTextField` variants. Their background, border, 40 px height, 20 px pill radius, optional leading search icon, hint position and theme treatment are owned solely by that component and `AppControlTokens`.
- Raw `TextField` / `TextFormField` is prohibited outside `lib/core/widgets/app_text_field.dart` except a tightly capped list of specialized internal editors checked by the strict architecture guard: Notes block/caption/table editing, Planning title editor, Viktor chat composer and Omni-Picker HH:MM digit fields. Those are not competing standard form or search components.
- Adding even one ordinary raw input or increasing the number of approved specialist fields fails architecture CI. The web deploy additionally runs pixel tests against both the Timeline and Settings composition.

### Mandatory zero-shift scrollbar law (all surfaces)

- A scrollbar appearing, disappearing, fading, or changing between scrollable and non-scrollable content **must cause exactly 0 logical px of horizontal layout shift or width change** at a fixed viewport, scale and device orientation. This applies to the app shell, root document, every destination and mode, nested lists, side panels, dialogs, bottom sheets and any independently scrolling content. Headers, cards, readable columns, navigation and aligned controls must not jump or re-center when the scrollbar state changes.
- Reserve a stable gutter on the actual scroll owner before overflow occurs (for example, CSS `scrollbar-gutter: stable` on Web, or the equivalent reserved layout space in the canonical Flutter scroll surface). Reserve the same space with and without a classic scrollbar; overlay-scrollbar platforms must not acquire an unnecessary artificial gutter. Preserve existing readable-column widths and alignment tokens, make the scrollbar visible and usable when content overflows, and preserve keyboard, wheel, touch and drag scrolling. Do not mask the problem by hiding scrollbars, forcing overlay behavior on classic-scrollbar platforms, clipping content, compensating with changing padding, or placing scrollbars inside a readable column instead of their actual scroll viewport.
- **Regression acceptance:** exercise overflow appearing and disappearing in the same viewport and surface, including Windows/classic scrollbars and overlay-scrollbar platforms, short and tall viewports, root mode transitions, and nested scroll owners such as dialogs/panels. Measure the x-position and width of the same layout boxes before and after each transition; the delta must be **0 px**, and content must remain reachable with no horizontal overflow/clipping. Measure rendered geometry rather than relying solely on document `clientWidth`, which can describe actual scrollbar occupancy differently from the reserved layout gutter. Intrinsic changes caused by different text or a deliberate content change are not a scrollbar shift; isolate the overflow variable and test both states. Changes to a scroll owner or responsive layout require an explicit regression check before acceptance.

### Timeline full viewport scroll and aligned content (2026-11-06)

- The Timeline scroll viewport occupies the entire available desktop work area; its scrollbar must stay on the **far-right edge**, never at the readable column's edge. The Timeline shell tab must not be wrapped in `_readableWorkPage`.
- Timeline section title, quick-entry, separator and record cards use the same centered width from `shellReadableContentMaxWidth(viewportWidth)`. The horizontal content gutter is `kShellDesktopContentHorizontalPadding` (24 logical pixels), including both edges of the divider.
- The canonical standard input and adjacent medium action are now **40 logical pixels high** with **20 px half-height rounding**. This change applies globally through `AppControlTokens`, not through Timeline-only styles.
