# PlanCard legacy compact action parity — isolated evidence only

User rejected visible larger 44dp PlanCard controls and increased card height (`Sentinel_1513b84597e0819194b7861400740e98`). Preserve actual normal and timed card appearance, existing height, spacing, controls and interaction. This investigation **does not modify R11, production or release**.

Current `AppButton.iconOnly` directly substituted cannot preserve the Play triangle painter and optical offset, transparent idle and legacy hover fill, menu appearance, gesture semantics or focus behavior. A closed typed shared Button compact card-action variant can instead retain the exact renderer/gesture contract, delegated from normal-list `PlanTimeTaskCard` only. Test-only scope `PlanCardListHierarchyScope` surface=list, no timelineFillHeight, medium/large density. Timed/week/month paths are untouched. No arbitrary style callback or per-screen override. The A/B toggle and old duplicate test renderer are fixture machinery, not a shipping API.

## Actual independent evidence

- Six guarded Chromium cases (320/390/1440, light/dark) PASS, 68 captured actual card raster pairs, **0 changed pixels** in every pair.
- Actual card 288×175 / 358×151 / 688×151 at these widths; both controls exactly32×32. Idle, mouse hover/down/cancel, radial open and real Edit callback, touch down/cancel, disabled/absent Play, unchanged timed card. Callback counts and radial anchor identical.
- 18 actual Tab transitions at 1440 identical; legacy buttons remain tabbable=-1. This preserves current keyboard/press limitations, not an accessibility fix.
- Static49 specific+6 generic sentinels zero; runtime no backend, off-prefix, storage, console or page errors. Native/physical Android not verified.
- User-viewable actual 390 both themes before→after `libfile_bdeb77f46e548191a14e206cab16e192` (0 changed pixels); single light pair `libfile_39e1a6e995888191b6507a4f9e67da17`.
- Complete immutable test-only archive `libfile_af0674c94e0481918d7272c23fd89811`, 155 files/1,895,739 bytes SHA256 `e166136bd85cf7dead51c11cf83d34907360f7c68633e44d4d481888f5c25689`. Includes exact source patch, A/B fixture, full test receipts and manifest.

Do not apply the rejected 44dp/height migration or treat this isolated exact-parity trial as already integrated. A later source-only compatible migration must remove duplicate test renderer and A/B toggle without introducing any difference, preserve timed consumers, and verify all relevant native and actual Web paths before production approval. Any intentional keyboard/accessibility/pressed visual change is independent visible/behavior scope and requires new specific assent.