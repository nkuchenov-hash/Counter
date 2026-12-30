# AppHeader semantic consolidation candidate

Baseline 1ca001b7f1d83ef087ae707b36ba4a3e61e35fef. Review-only: no production changes, no release, no visual redesign. Scope = currently equivalent header widgets and both category sheet titles.

| Role variant | Baseline implementation | Actual migrated consumers | Retained geometry / behavior |
|---|---|---|---|
| page | AppSettingsBackHeader | breadcrumb/appbar adapter, Paths, menu, Settings tabs (2), Categories | 48 dp frosted back, 12 dp gap, titleLarge/w700/ellipsis, actions gap4; exact callbacks, parent label remains tooltip |
| section | AppDesktopSectionControlRow | Paths, TimelineHeaderControls, Categories | same shell content padding, height44 (AppControlTokens.height=44), headlineSmall/w800/height1, gap20, controls |
| sheet | repeated local static Text + Padding | both single and multi-category tree sheets | same 16/4/16/4 padding, same titleLarge/w700 source; no new close/back, no added text |
| editor | EditorV45Title | actual PlanningTaskEditSheet and TimelineRecordSheetContent | exact existing state machine, focus, editable/creating/writing, input onChanged/onSubmitted, close/done, context; 28/22, w700, h1.22, tracking -.65 preserved |

Public API: AppHeader.page/section/sheet/editor. Implementations privately own independent behavior by context (concrete types remain public solely for compatibility aliases/test introspection). Historical Dart names are typedefs, not extra widgets. One shared titleLarge helper is used by page + sheet. Do not construct aliases/direct implementation variants in production; canonical_navigation_law guard enforces actual migration and rejects legacy/direct constructors. Existing AppSettingsBreadcrumbBar still owns AppBar glass and alignment; no glass/spacer changes. No auth, sync, data, notes body or category logic changes.

Direct named constructors outside owner: 6 page calls (including 1 appbar adapter), 3 section, 2 sheet, 2 editor; appbar adapter is imported/used across 13 Dart files including own declaration. Source comparisons preserve all action/data callbacks.

Remaining distinct contexts are **not claimed migrated**: GlobalAppHeader (global shell/composite date+timezone controls), CalendarChromeHeader, Notes editor navigation/title, Plans group/selection header, timeline pinned day headers, Notes library header, task/path card headers, timezone quick picker title (titleMedium at its own spacing), and status/modal/title variants. Each needs actual semantic and visual review; don't collapse unrelated composites into an overloaded header API. Future equivalent uses of ordinary category sheets now share AppHeader.sheet. A broad typography/spacing update is not part of this candidate.

Static checks: canonical_navigation_law PASS; documentation_parity PASS; repository_hygiene PASS; generated structure manifest 1107 tracked unique, quality OK; git diff --check PASS. Baseline 12 PNG captured at 390 / 1440 × light/dark × actual Categories, category picker and Record editor. First baseline test had audio transport MissingPluginException; screenshot harness adjusted with same test audio mocks already used in repository, rerun needed. Candidate compile/runtime verification pending until parent releases shared Flutter memory.

Source move verification: normalized Dart tokens of page, section and editor class bodies are identical to baseline after only known type-name rewrites, shared titleLarge helper substitution, equivalent 44dp token substitution, comments/format and trailing-comma normalization. No lifecycle/callback/layout changes detected by that comparison. Runtime screenshots are still required.

## Verified runtime result

- Baseline native Flutter fixture 4/4 PASS; candidate fixture 4/4 PASS. Four screen contexts on 390 and 1440 logical px in both light and dark themes. Four actual contexts = Categories page/desktop section, single picker, multi picker, record editor. Same synthetic data and fixture source SHA256 0025159a1f8b3fc2fec5ead393533c8e21e1e2315b91ad596acd503070849ca9; actual production theme/Onest/Fluent/MaterialIcons assets, no network/persistence. Native audio transport mocked in both fixtures, as existing upstream test does.
- Portable candidate contract 3/3 PASS: historical aliases are identical variant classes; 390/1440 verify page back and action, desktop section action, ordinary sheet heading, editor text edit, submitted value, Close, writing context and Done without invoking Close. Combined candidate 7/7 PASS.
- All **16 full frame pairs** 390×844 or 1440×844 compared in RGBA, channel by channel, with **0 different pixels, 0 maximum channel difference**. Total 12,356,160 pixels (4 contexts × 2 themes × (390+1440) × 844). Compare script and structured JSON retained. Cropped montages are exact real render regions, no artificial drawing/resize of the UI.
- Existing app header visual flaws (if any) remain intentionally unchanged in this structural candidate, not marked fixed. Follow-up visual changes require independent scenario approval. Physical-device/Chrome runtime, full test suite and analyzer remain separate; no shipping.

Local review-only commit: 3a98386cec5911fe8a389336acd80a56b5c9e6cd on review/header-canonical-2026-12-30. Not pushed or merged. No production release.
