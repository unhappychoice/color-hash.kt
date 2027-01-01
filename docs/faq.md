# FAQ and troubleshooting

## Gradle could not find `color-hash.kt`. What should I check?

Check that your project's `settings.gradle` uses the JitPack `exclusiveContent` filter for `com.github.unhappychoice:color-hash.kt` in `dependencyResolutionManagement.repositories`. Gradle searches JitPack alone for the requested version. Check that your app module uses a published tag as the dependency version, then sync Gradle again. See [Getting started](getting-started.md) for the repository and dependency declarations.

## Why does Gradle require API 35 when my app supports API 21?

If Gradle's AAR metadata check reports that `color-hash` requires API 35, set `compileSdk` in your app module to 35 or higher and install the matching Android SDK Platform. You can keep `minSdk` at 21.

The [current library build](https://github.com/unhappychoice/color-hash.kt/blob/master/lib/build.gradle) declares `minCompileSdk = 35` for apps using the AAR. To build the library itself from the current source, use the SDK Platform and Build-Tools in [android-sdk.properties](https://github.com/unhappychoice/color-hash.kt/blob/master/gradle/android-sdk.properties).

## Why do two users have the same color?

Different inputs can map to the same color. A stable ID gives the same result with the same options and library version. Use the ID itself wherever you need to distinguish users.

## Why did the same ID change color after upgrading from `0.2.0`?

Compare `ColorHash(id).toHSL()` in both versions using the same options.

- If the HSL values differ, the current source [interpolates hue differently](api-reference.md#hue-ranges-that-cross-zero). Changes to the string hash can also affect hue, saturation, and lightness.
- If the HSL values match, compare `hsl.toRGB().toHex()`. The current source rounds RGB channels more accurately. For example, `HSL(150.0, 1.0, 0.5)` gives `#00ff7f` in `0.2.0` and `#00ff80` in the current source.

If existing IDs must keep their colors, save each ID's `toHexString()` result before upgrading and reuse it for that ID.

## Why does a custom lightness or saturation palette throw `IllegalArgumentException`?

In the current source, HSL-based conversions validate every entry in both lists. Supply at least one value per list and keep every value finite and within `0.0` to `1.0`, inclusive. Omit either list to use its defaults. See the [constructor options](api-reference.md#constructor-options) for the defaults.

## Why do my RGB or HSL values throw `IllegalArgumentException` after upgrading from `0.2.0`?

The current source checks manually supplied colors at different points.

- `RGB(red, green, blue)` and `RGB.copy()` check each channel immediately. Use integers from `0` to `255`, inclusive.
- `HSL(hue, saturation, lightness)` defers validation until you call `toRGB()` or `toColor()`. Use a finite hue in degrees and finite saturation and lightness values from `0.0` to `1.0`, inclusive. For example, pass `HSL(120.0, 1.0, 0.5)` for 120° hue, 100% saturation, and 50% lightness.

## Which output should I use for an Android view or for CSS?

Use `ColorHash(userId).toColor()` with Android APIs such as `View.setBackgroundColor()`. Use `ColorHash(userId).toHexString()` to get a CSS hex color in `#rrggbb` format.

## Why does `HSL.toColor()` give me a different color in `0.2.0`?

In `0.2.0`, `HSL.toColor()` passes lightness to Android's `Color.HSVToColor()` as the HSV value. If you already have an `HSL` instance, use `hsl.toRGB().toColor()` to match the color from `ColorHash.toColor()`. In the current source, `HSL.toColor()` and `HSL.toRGB()` use the same HSL conversion.
