# Architecture

`color-hash.kt` is an Android library with a single Gradle module, [`lib`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/build.gradle). Start with `ColorHash.kt` and follow the conversions through `HSL.kt` and `RGB.kt`.

1. [`ColorHash.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/ColorHash.kt) maps the raw string hash to a hue and entries in the saturation and lightness palettes. A `ColorHash` instance computes the raw hash when a conversion first needs it and reuses it. The `String.toColor()` extension uses the same hashing and mapping functions with the default options.
2. [`HSL.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/HSL.kt) wraps the hue and converts HSL values into integer red, green, and blue channels.
3. [`PackedColor.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/PackedColor.kt) provides `packColor()` for all opaque ARGB conversions. `String.toColor()`, `HSL.toColor()`, and the general `ColorHash` rendering path call it through `packHSL()`. The black, white, and grayscale shortcuts and `RGB.toColor()` call it directly. Packing and extracting channels require no Android framework calls.
4. [`RGB.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/RGB.kt) formats lowercase hex strings and selects black or white text from the background's relative luminance. Both `toColorPair()` methods use `foregroundFromChannels()` and prefer black on ties. `RGB.toColorPair()` gets its background from `RGB.toColor()`.

The first successful call to `ColorHash.toColor()`, `toRGB()`, `toHexString()`, or `toColorPair()` initializes the lazy `renderedColor` property for that instance. `toColor()` returns the cached integer directly. `toRGB()` and `toHexString()` extract its channels with `withChannels()`. `toColorPair()` uses the cached integer as the [`ColorPair`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/ColorPair.kt) background and extracts channels only to select the foreground. `toHSL()` and `toRGB(palette)` bypass this cache. See [`ColorTest.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/test/java/com/github/unhappychoice/colorhash/ColorTest.kt) for the test that checks reuse across formats.

For HSL-based conversions, [`PaletteValidation.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/PaletteValidation.kt) checks saturation and lightness entries lazily. [`PreparedPalette.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/PreparedPalette.kt) lets multiple hashes share an immutable palette snapshot and its validation results.

After palette validation, `toRGB()`, `toHexString()`, `toColor()`, and `toColorPair()` skip hashing when a single lightness entry of `0.0` or `1.0` yields black or white. They also skip hashing when saturation has a single entry of `0.0` and lightness has a single entry between `0.0` and `1.0`. In that case, each channel is the lightness multiplied by 255 and rounded to the nearest integer.

After validation, `toHSL()` and the general RGB rendering path both call `withHSL()`. It skips hashing when `hueRanges` contains exactly one range with equal endpoints and the saturation and lightness palettes each contain one entry.

With multiple ranges, `withHSL()` uses `hashIndex()` to select a range, then passes the same raw hash and the selected endpoints to `interpolateHue()`. Even if each range has equal endpoints, the hash still selects which fixed hue to use. See [`HueRangeTest.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/test/java/com/github/unhappychoice/colorhash/HueRangeTest.kt) for both cases.

`ColorHash.toRGB(palette)` uses the cached raw hash to select an index in an ordered RGB palette. A single-swatch palette returns its only swatch without computing the hash. [`PreparedRGBPalette.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/main/java/com/github/unhappychoice/colorhash/PreparedRGBPalette.kt) snapshots those swatches for reuse. To trace this path, start with [`FixedPaletteTest.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/test/java/com/github/unhappychoice/colorhash/FixedPaletteTest.kt).

## Assigning distinct swatches

`ColorHash.assignRGB(ids, palette)` returns an empty map without reading the palette if there are no IDs. Otherwise, `distinctSwatches()` in `PreparedRGBPalette.kt` keeps the first occurrence of each swatch in palette order. It reads ordinary lists anew for each batch. A `PreparedRGBPalette` caches the result on first use and reuses its original snapshot if all swatches are distinct.

As it reads IDs, `assignRGB()` adds them to a `HashSet` and throws `IllegalArgumentException` as soon as the set grows larger than the distinct swatch count. If the batch fits, it sorts only the distinct IDs in natural string order before assigning colors.

While at least two swatches remain unused, each ID's hash selects a starting index in the full deduplicated palette. The internal `AvailableSwatches` class in `ColorHash.kt` finds the next free index at or after that position, wrapping to the start if needed. Taking a swatch links its index to the next free index, and later lookups shorten those links to skip occupied runs while preserving palette order. The collision and wraparound cases in `FixedPaletteTest.kt` cover this path.

When the number of distinct IDs is at most one sixteenth of the distinct swatch count, `AvailableSwatches` stores links in a `HashMap` so a small batch can avoid allocating an array for the entire palette. Larger batches use an `IntArray` with one extra entry to mark the end of the palette.

When only one distinct swatch remains unused, `assignRGB` skips hashing and starts at index zero. Every starting index leads to the same swatch. A full batch of three distinct IDs and three distinct swatches therefore needs two hashes, and one ID with one swatch needs none. A partial batch leaves swatches unused, so even the last ID needs a hash. See [`AvailableSwatchesTest.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/test/java/com/github/unhappychoice/colorhash/AvailableSwatchesTest.kt) for when `takeFrom()` evaluates the starting index.

## Further reading

Start with [`ColorHashTest.kt`](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/src/test/java/com/github/unhappychoice/colorhash/ColorHashTest.kt) for hash and palette behavior. The [other unit tests](https://github.com/unhappychoice/color-hash.kt/tree/master/lib/src/test/java/com/github/unhappychoice/colorhash) cover HSL conversion, hex formatting, and packed Android colors. See [Contributing](https://github.com/unhappychoice/color-hash.kt/blob/master/CONTRIBUTING.md) for the development setup and check commands.
