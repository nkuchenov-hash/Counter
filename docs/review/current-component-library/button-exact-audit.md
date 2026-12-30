# AppButton optical candidate 2 (isolated; no production release)
 
The supplied Android JPEG (922 x 2048) shows the earlier fixed-2dp candidate rather than the compact r3: gallery cards still include variant counts. In particular the 44dp buttons paint ~99 physical pixels high (DPR factor ~2.25). Centerline pill boundaries and high-luminance glyph pixels measured:
 
| Button | Pill x | Ink x | left/right physical px | left/right logical dp |
|---|---|---|---|---|
| Фильтры | 36–319 | 68–281 | 32/38 | 14.2/16.9 |
| + Пример | 213–476 | 248–438 | 35/38 | 15.6/16.9 |
| Пример | 504–708 | 539–675 | 35/33 | 15.6/14.7 |
| Пример + | 329–592 | 368–556 | 39/36 | 17.3/16.0 |
 
JPEG anti-alias and exact threshold carry ~1 physical pixel uncertainty. Every specimen can improve; the tune icon had excessive fixed compensation while some narrower glyphs remain undercompensated.

The actual bundled Material font has tune outline bearings 0.125em; add 0.20898em; chevron_right left 0.35742em right 0.33398em. Onest bold has left-bearing «П» 0.08em; right-bearing «р» 0.03em; «ы» ~0.06em. Hence fixed icon compensation cannot equate visual outer margins across names and glyphs.

The proposed shared layout rule computes optical offset (physical logical start-bearing – end-bearing) / 2, using deterministic offline outline metrics for actual shipped font files. Total padding is invariant; RTL is mirrored; no-icon labels get the same treatment; loading remains centered. Both direct standard icon slots use actual glyph code, family, package, and size (including forthcoming min20 change). Arbitrary widgets/SVG/fallback glyphs cannot expose ink bounds reliably in Flutter; a caller may specify measured left/right insets of the actual slot via optional `leadingInkInsets` and `trailingInkInsets`, otherwise estimates retain a generic policy and no exact guarantee is made. Unrecognized or complex text shaping similarly falls back. No raster-reading or asynchronous work occurs in production.

Packed generated records are reproducible by the script from three exact app icon fonts and Onest (wght700). Their SHA256 values are in the generated file. Only bearings, codepoints and normalization constants are stored; neither font artwork nor font files are copied. Source font licences remain those already present on bundled fonts. Test fixture imports the original r1 as comparison only; never ship that file or fixture as a second component.

Work is pending native actual pixel and focus/touch tests. No production modification, merge, or release.

Source-only expected M-size compensation (no claim yet of actual raster result; typography tracking half-spacing included): tune «Фильтры» +0.66dp at18 / +0.78 at20; add «Пример» +1.61 / +1.82; label only «Пример» +0.35; trailing add «Пример» −1.26 / −1.46. Width preserved at a fixed icon size.

## Native raster validation

At original r1 sizes 16/18/20 solely to isolate optical correction (not intended release), 161 configurations × DPR 1/2.25/3, 966 png, 483 before/after pairs. All 483 residual ≤1 logical dp; every size unchanged. DPR1 mean 1.770→0.255, max1. DPR2.25 mean1.803→0.119, max0.444. DPR3 mean1.838→0.099, max0.333.

Final integrated candidate uses the actual min20 token for S/M/L; same equal-sized reference with fixed2 vs exact at **20dp both sides**. 161 configurations × three DPR, 966 png, 483 before/after pairs. All 483 residual ≤1 logical dp; every outer Size identical between same-icon-size references, i.e. optical correction adds no width. DPR1 mean1.683→0.267, max1. DPR2.25 mean1.667→0.108, max0.444. DPR3 mean1.700→0.091, max0.333. The explicit minimum nominal glyph box naturally enlarges the formerly 16/18dp slots; not claimed as invariant relative to older smaller-icon baseline. This is separate approved direction and min-size screen audit.

Portable touch/keyboard/geometry/font-bearing test 4/4 PASS; two raster and custom-inset tests 2/2 PASS; exact integrated fixture 6/6 PASS. JPEG is real user device; candidate renders are native Flutter test renderer screenshots (not physical Android or browser; live browser integration by parent required). Test source/evidence and fixed r1 reference are review-only. No release.

Actual real consumer fixture from unchanged AppQuickEntryRow (Записи), CalendarSelectedDayTaskPanel, NotesRecorderControls rerun at 390 and 1440 widths with final shared AppButton and 20dp icon token: PASS. Actual screenshot fixture dimensions identical to r1 (390×600 and 720×600); no feature consumer edits. Before/after frame comparison is review evidence, not proof of every callsite/physical device.
