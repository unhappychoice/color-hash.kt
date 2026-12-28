# API reference

Import `com.github.unhappychoice.colorhash.ColorHash` to derive a color from a string. With the same input and options, a given library version produces the same color.

Examples target version `0.2.0`, as installed in the [Getting started guide](getting-started.md), unless they specify a newer source revision.

<!-- checked-example: hex-color -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash

val color = ColorHash("hex color")
val hex = color.toHexString() // #c5b587
```

## Constructor options

| Parameter | Type | Default | Purpose |
| --- | --- | --- | --- |
| `string` | `String` | Required | Input to hash. |
| `lightness` | `List<Double>` | `listOf(0.35, 0.5, 0.65)` | Lightness values the hash can select from. |
| `saturation` | `List<Double>` | `listOf(0.35, 0.5, 0.65)` | Saturation values the hash can select from. |
| `minHue` | `Int` | `0` | Start of hue interpolation in degrees. |
| `maxHue` | `Int` | `360` | End of hue interpolation in degrees. |

Use non-empty lightness and saturation lists with values between `0.0` and `1.0`. Use a single value to fix either component. Set both hue endpoints to the same value to fix the hue.

### Hue ranges that cross zero

For typical hue ranges, the hash selects a point by linear interpolation from `minHue` toward `maxHue`. In `0.2.0`, the hue bucket ranges from 0 to 358 and is divided by 1000, so the hue moves at most 35.8% of the distance toward `maxHue`. With `minHue = 300, maxHue = 420`, that limits the hue to about 343°.

In [source revision `a199800`][newer-source], the divisor is 359. Use `minHue = 300, maxHue = 60` to follow the decreasing arc through 180°, or `minHue = 300, maxHue = 420` (60° + 360°) to follow the increasing arc through 0°. `toHSL()` returns the interpolated hue as-is. RGB conversion wraps it modulo 360°.

<!-- checked-example: wrapped-hue -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash

val hsl = ColorHash("(", minHue = 300, maxHue = 420).toHSL() // about 411.64° in a199800
```

In `0.2.0`, `HSL.toRGB()` adjusts each channel's hue by at most one turn. For example, `HSL(720.0, 1.0, 0.5).toRGB().toHex()` returns black (`#000000`). To get red (`#ff0000`), normalize the hue before conversion with `hsl.copy(hue = hsl.hue.mod(360.0)).toRGB()`. The current source wraps the hue automatically.

### Large hue endpoints

In `0.2.0`, `maxHue - minHue` is calculated as an `Int`. If the difference falls outside the `Int` range, it overflows. Interpolation then uses `Float`, so even equal endpoints can round to a different value before `toHSL()` converts the hue to `Double`.

<!-- checked-example: large-hue-endpoints -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash

val extremeHue = ColorHash("", minHue = Int.MIN_VALUE, maxHue = Int.MAX_VALUE).toHSL().hue
val fixedHue = ColorHash("", minHue = 16777217, maxHue = 16777217).toHSL().hue
```

The empty string selects bucket 120. In `0.2.0`, the difference overflows to `-1`, so adding `-0.12` to the lower endpoint rounds back to `-2147483648.0`. The fixed hue rounds to `16777216.0` because `Float` cannot represent `16777217` exactly.

[Source revision `a199800`][newer-source] and the current implementation convert `maxHue` to `Double` before subtraction and interpolate in `Double`. The extreme hue is 120/359 of the way across the range (about `-711839983.93`), and the fixed hue is exactly `16777217.0`.

### Select from multiple hue ranges

Follow the [source installation instructions](https://github.com/unhappychoice/color-hash.kt/blob/master/README.md#build-from-source) to use `ColorHash.withHueRanges` with an ordered, nonempty list of `HueRange` values.

<!-- checked-example: multiple-hue-ranges -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.HueRange

val color = ColorHash.withHueRanges(
    "account-42",
    listOf(HueRange(20, 45), HueRange(195, 250))
).toHexString()
```

Each list entry has equal weight regardless of its width. The string hash selects the entry and the position within it. The factory copies the ordered list at creation, and reordering the entries before creation can change the chosen color. An empty list throws `IllegalArgumentException`.

Endpoints follow the same interpolation rules as `minHue` and `maxHue`. Use `HueRange(300, 420)` for an increasing arc through zero or equal endpoints for a fixed hue. A one-entry list gives the same result as passing those endpoints to the constructor. The factory accepts the same `lightness` and `saturation` options, and the resulting `ColorHash` supports all output formats.

For a single range, `minHue` and `maxHue` report its endpoints. With multiple ranges, they report their defaults (0 and 360). Use `toHSL().hue` to read the generated hue.

### Read the configured hue ranges

The README's source revision `f323b2a` supports `withHueRanges()` but keeps `hueRanges` private. To read `ColorHash.hueRanges`, check out [source revision `3a9e219`][hue-ranges-source] in place of `f323b2a` before running `./gradlew :lib:publishToMavenLocal`.

The property returns an immutable, ordered list of `HueRange` values. The constructor exposes one range from `minHue` to `maxHue`. The factory preserves the order of its input, and later changes to that input leave both the exposed ranges and generated colors unchanged.

### Reuse custom palettes

In `0.2.0`, `ColorHash` keeps the supplied `lightness` and `saturation` lists and reads them on each conversion. Editing either list can change the colors returned by an existing `ColorHash`. If you plan to edit a list later, pass a copy to the constructor (for example, `saturation = palette.toList()`).

In [source revision `a199800`][newer-source], the constructor takes snapshots of ordinary custom lists. Later edits to those lists leave the colors returned by an existing `ColorHash` unchanged. In the same revision, use `PreparedPalette` to copy a custom list once and share its immutable snapshot across hashes.

<!-- checked-example: prepared-palette -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.PreparedPalette

val lightness = PreparedPalette(listOf(0.2, 0.4, 0.6))
val saturation = PreparedPalette(listOf(0.3, 0.7))
val colors = listOf("id-1", "id-2").map { id ->
    ColorHash(id, lightness, saturation).toColor()
}
```

## Output formats

| Method | Return type | Result |
| --- | --- | --- |
| `toHSL()` | `HSL` | Unwrapped hue in degrees, saturation, and lightness. |
| `toRGB()` | `RGB` | Red, green, and blue as integer channels. |
| `toHexString()` | `String` | Lowercase `#rrggbb` string. |
| `toColor()` | `Int` | Opaque Android color packed as an integer. |
| `toColorPair()` | `ColorPair` | Packed background and higher-contrast black or white text, with black on ties. Requires [source revision `a199800`][newer-source]. |

Import `com.github.unhappychoice.colorhash.toColor` to use `"hex color".toColor()`, which applies the default constructor options.

### Callable references to `toRGB`

In `0.2.0`, Kotlin can infer the type of `val convert = ColorHash::toRGB` because only `toRGB()` exists. With the `toRGB(palette)` overload, the reference is ambiguous without an expected type. On both versions, use a function type that takes only the `ColorHash` receiver to select `toRGB()`.

<!-- checked-example: rgb-reference -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.RGB

val convert: (ColorHash) -> RGB = ColorHash::toRGB
val color = convert(ColorHash("user-42"))
```

## Fixed RGB palettes

The list example requires `toRGB(palette)`, available in [source revision `5a794b2`][fixed-rgb-source]. Version `0.2.0` provides the zero-argument `toRGB()` method for converting the generated HSL color to RGB.

Pass an ordered, nonempty `List<RGB>` to `toRGB(palette)` to select an exact swatch. The method XORs the string hash with itself shifted right by seven bits (zero-filled), then takes the result modulo the palette size. Selection is independent of the hue, saturation, and lightness options. An empty palette throws `IllegalArgumentException`.

<!-- checked-example: fixed-rgb-palette -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.RGB

val palette = listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53))
val swatch = ColorHash("account-42").toRGB(palette)
val hex = swatch.toHex() // #ea4335
// Current source: #1a73e8
```

At [source revision `5a794b2`][fixed-rgb-source], the hash update divides the accumulator by 137 using integer division when it exceeds `MAX_SAFE_LONG`. The current source takes the remainder modulo `MAX_SAFE_LONG` at that step, so the same ASCII ID and ordered palette select a different swatch.

On Android, call `swatch.toColor()` to get the opaque packed color integer.

In the current source, call `swatch.toColorPair()` to keep the exact swatch as the background and apply the same text contrast rule as `ColorHash.toColorPair()`.

Within the same library version or source revision, the same ID and ordered palette select the same swatch regardless of the order in which IDs are encountered. Different IDs can share a swatch. Adding, removing, replacing, or reordering swatches can change assignments. Upgrading to a version or revision with a different hash implementation can also change assignments, even when the ID and palette stay the same.

### Reuse fixed RGB palettes

This example requires `PreparedRGBPalette`, available in [source revision `73b439f`][prepared-rgb-source].

Use `PreparedRGBPalette` to copy the swatches once and reuse the immutable snapshot across IDs. Preparation takes O(n) time and space. Selecting a swatch takes O(1) once the string hash is available, even when the source is a linked list. Subsequent edits to the source have no effect on the snapshot. Passing an ordinary list directly to `toRGB(palette)` uses its current contents on every call.

<!-- checked-example: prepared-rgb-palette -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.PreparedRGBPalette
import com.github.unhappychoice.colorhash.RGB

val palette = PreparedRGBPalette(listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53)))
val swatches = listOf("account-42", "account-43").map { id ->
    ColorHash(id).toRGB(palette)
}
```

### Assign distinct swatches to a set of IDs

Follow the [source installation instructions](https://github.com/unhappychoice/color-hash.kt/blob/master/README.md#build-from-source) to use `ColorHash.assignRGB(ids, palette)` and get a `Map<String, RGB>` shared by a chart and its legend.

<!-- checked-example: distinct-swatches -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.RGB

val palette = listOf(RGB(26, 115, 232), RGB(52, 168, 83), RGB(234, 67, 53))
val swatchesById = ColorHash.assignRGB(listOf("books", "music", "games"), palette)
val gamesSwatch = swatchesById.getValue("games")
```

The method visits distinct IDs in Kotlin's natural string order and keeps the first occurrence of each equal RGB swatch. The README's pinned revision `f323b2a` hashes every distinct ID to choose a starting index in the deduplicated palette, then scans forward for an unused swatch, wrapping at the end.

The current source skips hashing only when one distinct swatch remains unused. Every starting index leads to that swatch, so skipping this hash cannot change which swatch the ID receives. Assignments can still differ from `f323b2a` because the current source uses a different initial hash value for IDs that start with NUL (`\u0000`).

In the example above, the current source hashes `books` and `games` and assigns the last swatch to `music` without hashing it. With just one distinct ID and one distinct swatch, it computes no hashes. With fewer distinct IDs than distinct swatches, it hashes every distinct ID, including the last.

Reordering the IDs produces the same assignments. Changing the set of IDs or the order of the distinct swatches can change assignments.

If there are fewer distinct swatches than distinct IDs, `assignRGB()` throws `IllegalArgumentException`. For example, two copies of the same RGB value can cover only one distinct ID.

In the current source, `assignRGB()` stops reading `ids` at the first distinct ID that exceeds the palette capacity. If `ids` is empty, it returns an empty map without reading the palette. The README's source revision `f323b2a` reads all IDs and then deduplicates the palette before checking capacity.

See [Architecture](architecture.md) for the implementation and where to start contributing.

[newer-source]: https://github.com/unhappychoice/color-hash.kt/tree/a1998007b54857c888c655992ecd8b1ef19b6a2b
[hue-ranges-source]: https://github.com/unhappychoice/color-hash.kt/tree/3a9e2190ce185625429731d74f14adb15f7a6209
[fixed-rgb-source]: https://github.com/unhappychoice/color-hash.kt/tree/5a794b24cb0119595bce01f2d2625c97172bc0af
[prepared-rgb-source]: https://github.com/unhappychoice/color-hash.kt/tree/73b439f9babe43bab154f6b79ac848ce2cf8584c
