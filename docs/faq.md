# FAQ and troubleshooting

## Gradle could not find `color-hash.kt`. What should I check?

Check that your project's `settings.gradle` uses the JitPack `exclusiveContent` filter for `com.github.unhappychoice:color-hash.kt` in `dependencyResolutionManagement.repositories`. Gradle searches JitPack alone for the requested version. Check that your app module uses a published tag as the dependency version, then sync Gradle again. See [Getting started](getting-started.md) for the repository and dependency declarations.

## Why do two users have the same color?

Different inputs can map to the same color. A stable ID gives the same result with the same options and library version. Use the ID itself wherever you need to distinguish users.

## Why does a custom lightness or saturation palette throw `IllegalArgumentException`?

In the current source, HSL-based conversions validate every entry in both lists. Supply at least one value per list and keep every value finite and within `0.0` to `1.0`, inclusive. Omit either list to use its defaults. See the [constructor options](api-reference.md#constructor-options) for the defaults.

## Which output should I use for an Android view or for CSS?

Use `toColor()` with Android APIs such as `View.setBackgroundColor()`. Use `toHexString()` on a `ColorHash` instance to get a CSS hex color in `#rrggbb` format.
