# Changelog

## Unreleased

- Encode non-ASCII UTF-16 code units before hashing to prevent adjacent values from cancelling. ASCII-only strings keep their existing color assignments. Strings containing non-ASCII characters may map to different HSL colors and fixed RGB swatches.

## [0.2.0](https://github.com/unhappychoice/color-hash.kt/compare/0.1.1...0.2.0) (2026-02-04)

- Configured Maven publishing for the Android library on JitPack.
- Updated the build to Gradle 9.3.1 and Android Gradle Plugin 8.9.0. The library targets JVM 17 and requires Android API 21 or later.
- Migrated CI from CircleCI to GitHub Actions.

## [0.1.1](https://github.com/unhappychoice/color-hash.kt/compare/0.1.0...0.1.1) (2016-06-07)

- Replaced the `Triple`-based `HSL` and `RGB` constructors and `value` properties with named components on data classes.
- Fixed hue wrapping during HSL-to-RGB conversion and preserved the low digit when formatting RGB channels below 16 as hex.

## [0.1.0](https://github.com/unhappychoice/color-hash.kt/tree/0.1.0) (2016-05-28)

- Initial Kotlin/Android release with string hashing and HSL, RGB, hex, and packed Android color outputs.
