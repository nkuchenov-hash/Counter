# Minimum icon-size source guard

The app-owned visible glyph floor is 20 logical dp. The analyzer AST check
evaluates literals, referenced constants/getters, conditional/switch bounds,
clamped adaptive expressions, and the pinned Quill toolbar's actual size
product. It rejects new unresolved occurrences rather than guessing their size.
It also rejects raw InputChip/FilterChip delete-icon defaults (Material 3
hard-codes 18dp); use the removable chip variant.

Run from this directory:

```sh
dart pub get --enforce-lockfile
dart run bin/check.dart ../../..
```

This does not prove physical raster bounds in arbitrary constraining ancestors
or third-party/private painter internals. The native regression checks the
actual render bounds of shared controls, category Fluent/SVG glyphs, and
inherited Material hosts. The three explicitly reviewed unresolved AST
references are clamped category layout fields and oversized decorative
watermark geometry; the source guard still checks their size owner expressions.
