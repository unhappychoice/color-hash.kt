# Architecture

`color-hash.kt` is an Android library with a single Gradle module, [`lib`](../lib/build.gradle). Start with `ColorHash.kt` and follow the conversions through `HSL.kt` and `RGB.kt`.

1. [`ColorHash.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/ColorHash.kt) maps the raw string hash to a hue and entries in the saturation and lightness palettes. A `ColorHash` instance computes the raw hash when a conversion first needs it and reuses it. The `String.toColor()` extension uses the same hashing and mapping functions with the default options.
2. [`HSL.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/HSL.kt) wraps the hue and converts HSL values into integer red, green, and blue channels. `ColorHash` passes those channels directly to the requested output conversion. For `toRGB()`, `toHexString()`, `toColor()`, and `toColorPair()`, a single lightness entry of `0.0` or `1.0` yields black or white channels directly after palette validation, without computing the hash.
3. [`RGB.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/RGB.kt) contains the channel helpers for lowercase hex strings and text contrast. Packed color outputs use `android.graphics.Color.rgb`. The contrast helper compares black and white text against the background's relative luminance and returns the higher-contrast choice in a [`ColorPair`](../lib/src/main/java/com/github/unhappychoice/colorhash/ColorPair.kt).

For HSL-based conversions, [`PaletteValidation.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/PaletteValidation.kt) checks saturation and lightness entries lazily. [`PreparedPalette.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/PreparedPalette.kt) lets multiple hashes share an immutable palette snapshot and its validation results.

After palette validation, `toHSL()` skips the hash lookup only when `minHue` equals `maxHue` and the saturation and lightness palettes each contain exactly one entry. The RGB channel conversions also skip the hash lookup under these conditions.

`ColorHash.toRGB(palette)` uses the cached raw hash to select an index in an ordered RGB palette. A single-swatch palette returns its only swatch without computing the hash. [`PreparedRGBPalette.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/PreparedRGBPalette.kt) snapshots those swatches for reuse. To trace this path, start with [`FixedPaletteTest.kt`](../lib/src/test/java/com/github/unhappychoice/colorhash/FixedPaletteTest.kt).

`ColorHash.assignRGB(ids, palette)` assigns distinct swatches in natural string order. After deduplicating the IDs and swatches, it uses each ID's hash to choose a starting index. The private `AvailableSwatches` class finds the next free index, wrapping to the start if needed. Taking a swatch links its index to the next free index, and later lookups shorten those links to skip occupied runs while preserving palette order. The collision and wraparound cases in `FixedPaletteTest.kt` cover this path.

Start with [`ColorHashTest.kt`](../lib/src/test/java/com/github/unhappychoice/colorhash/ColorHashTest.kt) for hash and palette behavior. The [other unit tests](../lib/src/test/java/com/github/unhappychoice/colorhash) cover HSL conversion, hex formatting, and packed Android colors. See [Contributing](../CONTRIBUTING.md) for the development setup and check commands.
