# Architecture

`color-hash.kt` is an Android library with a single Gradle module, [`lib`](../lib/build.gradle). Start with `ColorHash.kt` and follow the conversions through `HSL.kt` and `RGB.kt`.

1. [`ColorHash.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/ColorHash.kt) hashes a string and maps the hash to a hue and entries in the saturation and lightness palettes. A `ColorHash` instance computes the raw hash on its first conversion and reuses it. The `String.toColor()` extension uses the same hashing and mapping functions with the default options.
2. [`HSL.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/HSL.kt) wraps the hue and converts HSL values into integer red, green, and blue channels. The same channel calculation serves `toRGB()` and the direct packing path used by `ColorHash.toColor()` and `String.toColor()`.
3. [`RGB.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/RGB.kt) formats the channels as a lowercase hex string or packs them into an opaque Android color using `android.graphics.Color.rgb`. It also compares black and white text against the background's relative luminance and returns the higher-contrast choice in a [`ColorPair`](../lib/src/main/java/com/github/unhappychoice/colorhash/ColorPair.kt).

For HSL-based conversions, [`PaletteValidation.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/PaletteValidation.kt) checks saturation and lightness entries lazily. [`PreparedPalette.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/PreparedPalette.kt) lets multiple hashes share an immutable palette snapshot and its validation results.

`ColorHash.toRGB(palette)` takes a separate path from the cached raw hash to an index in an ordered RGB palette. [`PreparedRGBPalette.kt`](../lib/src/main/java/com/github/unhappychoice/colorhash/PreparedRGBPalette.kt) snapshots those swatches for reuse. To trace this path, start with [`FixedPaletteTest.kt`](../lib/src/test/java/com/github/unhappychoice/colorhash/FixedPaletteTest.kt).

Start with [`ColorHashTest.kt`](../lib/src/test/java/com/github/unhappychoice/colorhash/ColorHashTest.kt) for hash and palette behavior. The [other unit tests](../lib/src/test/java/com/github/unhappychoice/colorhash) cover HSL conversion, hex formatting, and packed Android colors. See [Contributing](../CONTRIBUTING.md) for the development setup and check commands.
