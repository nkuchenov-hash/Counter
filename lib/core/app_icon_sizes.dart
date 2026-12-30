/// Visible app glyph boxes, independent of a control's hit area or text size.
///
/// Fluent optical comparison uses the 20/24/32 dp reference boxes. Preserve
/// larger existing specialized artwork; never shrink a visible UI glyph below
/// [minimum] to fit a control. Adapt the containing layout instead.
abstract final class AppIconSizes {
  static const double minimum = 20;
  static const double standard = 24;
  static const double large = 32;

  /// Enforce the minimum independently of caller-provided adaptive sizes.
  static double atLeastMinimum(double requested) =>
      requested < minimum ? minimum : requested;
}
