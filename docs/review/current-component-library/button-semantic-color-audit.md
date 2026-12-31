# AppButton variant semantics — current source and proposed correction
Baseline production 1ca001b7 and current isolated integrated R4 share the same color selection logic. This is source-backed proposal, not a production color change.

## Verified cause of indistinguishable actions
lib/core/theme.dart, FilledButtonThemeData: backgroundColor=scheme.primary and foregroundColor=scheme.onPrimary. lib/core/widgets/app_button.dart: primary uses FilledButton, secondary uses FilledButton.tonal with the same base style (size/padding/text only, no variant color). Flutter FilledButton.tonal defaults to secondaryContainer/onSecondaryContainer but its themeStyleOf() uses the same FilledButtonTheme as FilledButton; the app theme overrides both defaults. Thus **primary and secondary have identical normal background and foreground**, no border distinction. This is a genuine semantic duplicate, not just same foreground on different surfaces.

Flutter SDK filled_button.dart _FilledButtonDefaultsM3 / _FilledTonalButtonDefaultsM3 source establishes states. AppButtonTouchSurface additionally uses shared immediate touch overlay opacity .18 and disables the redundant Material pressed layer only while touch is active. The exact optical padding candidate does not change color.

| Variant | Enabled light fill / text / stroke | Enabled dark fill / text / stroke | Behavior |
|---|---|---|---|
| primary | #111111 / #FFFFFF / none | #F2F2F2 / #171717 / none | main action |
| secondary (current duplicate) | #111111 / #FFFFFF / none | #F2F2F2 / #171717 / none | incorrectly overridden global FilledButton theme |
| outlined | transparent / #111111 / #D4D4D4 | transparent / #F2F2F2 / #5A5A5A | border differentiates |
| ghost | transparent / #111111 / none | transparent / #F2F2F2 / none | low-emphasis no border |
| destructive | #B3261E / #FFFFFF / none | #F2B8B5 / #601410 / none | destructive semantic color |

- Disabled filled/tonal/destructive sharing onSurface@.12/background and onSurface@.38/foreground is legitimate same state, not a duplicate enabled variant; outlined/ghost disabled retain SDK-defined no-fill distinction.
- Mouse/keyboard Material overlays: primary uses onPrimary @.08 hover / .10 focus+press; tonal uses onSecondaryContainer @.08/.10 (mismatch with currently incorrectly black/white fill); outlined/text uses primary @.08/.10. Destructive default FilledButton overlay onPrimary under themed variant (audit runtime); touch immediately applies semantic foreground onPrimary/onError/onSurface @.18 with cancel/up/scroll reset.
- Common AppButton size S/M/L uses one width/height/ink contract. S and L text currently inherit labelMedium/titleSmall (12/14 by M3 default) not approved semantic Body16: separate typography correction needs visual proof and approved roles, do not mix it into this color-only proposal.
- Same foreground alone is not a contradiction: outlined and ghost differ by border, secondary proposed fill differs. Avoid arbitrary color proliferation.

## Proposed exact correction to approve
In the single AppButton secondary branch, retain FilledButton.tonal, same padding/radius/dimensions, disabled/loading behavior and callbacks. Explicitly use scheme.secondaryContainer/onSecondaryContainer:
- Light: #E5E5E5 background, #111111 text/icon.
- Dark: #303030 background, #F2F2F2 text/icon.
- Actual tonal hover/focus/press overlay then matches its semantic foreground; immediate touch overlay continues neutral .18, unchanged timing/reset.
- The other four variants do not change. No global ThemeData modification or per-screen override.

Use actual widget fixture with scoped review-only FilledButtonTheme solely for secondary to demonstrate the before/after (not source implementation or deployment). Verify 5 variants x themes x normal/hover/focus/pressed/disabled/loading, style resolver and screenshots, button bounds remain equal. Ask owner approval of this visible color correction before implementing shared AppButton branch. If owner prefers fewer role variants, treat removal of API/semantic as separate review; don't collapse unrelated actions.
