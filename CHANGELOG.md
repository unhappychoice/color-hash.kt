# Changelog

## Unreleased

- **Breaking change since 0.2.0:** Invalid color inputs now throw `IllegalArgumentException` at the following points.
  - The `RGB` constructor requires each channel to be in `0..255`.
  - `HSL` defers validation until you call `toRGB()` or `toColor()`. Hue must be finite. Saturation and lightness must each be in `0.0..1.0`.
  - When you call `toHSL()`, `toRGB()`, `toHexString()`, `toColor()`, or `toColorPair()` on a `ColorHash`, both saturation and lightness palettes must be nonempty. Every entry must be finite and in `0.0..1.0`, even if the hash selects a different entry.

- **Source compatibility break since 0.2.0:** The new `toRGB(palette)` overload makes `val convert = ColorHash::toRGB` ambiguous. To keep calling `toRGB()`, specify the function type with `val convert: (ColorHash) -> RGB = ColorHash::toRGB`.
- Hue interpolation now divides the hue bucket by 359 instead of 1000. When upgrading from 0.2.0, the same ASCII ID and options can produce a different HSL-derived color. With default options, `ColorHash("(").toHSL().hue` changes from about 120.24° to 334.93°.
- Corrected HSL-to-RGB rounding can change RGB values, hex strings, and packed Android colors independently of hashing and hue interpolation. For example, `ColorHash("id", listOf(0.5), listOf(1.0), 150, 150).toHexString()` returns `#00ff7f` in 0.2.0 and `#00ff80` now. Both versions select HSL `(150.0, 1.0, 0.5)`, but the blue channel now rounds from 127.5 to 128.
- Encode non-ASCII UTF-16 code units before hashing to prevent adjacent values from cancelling. The encoding may change HSL colors and fixed RGB swatches for strings containing non-ASCII characters.
- For IDs starting with NUL (U+0000), the initial hash value is now 129. It was 0 in 0.2.0 and 1 in the README's pinned source revision `f323b2a`. Upgrading from either can change HSL colors. With the three swatches in the [API reference](https://github.com/unhappychoice/color-hash.kt/blob/master/docs/api-reference.md#fixed-rgb-palettes), `ColorHash("\u0000").toRGB(palette)` selected `#1a73e8` at `5a794b2`, `#34a853` at `f323b2a`, and now selects `#ea4335`.
- When the hash accumulator exceeds `MAX_SAFE_LONG`, reduce it modulo `MAX_SAFE_LONG` before processing the next character. Version 0.2.0 divided by 137 and skipped that character. The resulting hash can select different saturation and lightness values for the same ASCII ID even when the hue is fixed. With the default palettes, `ColorHash("user-42", minHue = 120, maxHue = 120).toHSL()` returns `HSL(120.0, 0.35, 0.35)` in 0.2.0 and `HSL(120.0, 0.5, 0.65)` now. If you persist fixed RGB assignments, upgrading from a source revision that used integer division by 137 can select a different swatch for the same ASCII ID and ordered palette.

## [0.2.0](https://github.com/unhappychoice/color-hash.kt/compare/0.1.1...0.2.0) (2026-02-04)

- Configured Maven publishing for the Android library on JitPack.
- Updated the build to Gradle 9.3.1 and Android Gradle Plugin 8.9.0. The library targets JVM 17 and requires Android API 21 or later.
- Migrated CI from CircleCI to GitHub Actions.

## [0.1.1](https://github.com/unhappychoice/color-hash.kt/compare/0.1.0...0.1.1) (2016-06-07)

- Replaced the `Triple`-based `HSL` and `RGB` constructors and `value` properties with named components on data classes.
- Fixed hue wrapping during HSL-to-RGB conversion and preserved the low digit when formatting RGB channels below 16 as hex.

## [0.1.0](https://github.com/unhappychoice/color-hash.kt/tree/0.1.0) (2016-05-28)

- Initial Kotlin/Android release with string hashing and HSL, RGB, hex, and packed Android color outputs.
