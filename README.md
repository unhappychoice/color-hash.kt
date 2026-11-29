# color-hash.kt
[![CircleCI](https://circleci.com/gh/unhappychoice/color-hash.kt.svg?style=shield)](https://circleci.com/gh/unhappychoice/color-hash.kt)
[![](https://jitpack.io/v/unhappychoice/color-hash.kt.svg)](https://jitpack.io/#unhappychoice/color-hash.kt)
[![codecov](https://codecov.io/gh/unhappychoice/color-hash.kt/branch/master/graph/badge.svg)](https://codecov.io/gh/unhappychoice/color-hash.kt)
[![Libraries.io dependency status for GitHub repo](https://img.shields.io/librariesio/github/unhappychoice/color-hash.kt.svg)](https://libraries.io/github/unhappychoice/color-hash.kt)
![GitHub](https://img.shields.io/github/license/unhappychoice/color-hash.kt.svg)

https://github.com/zenozeng/color-hash implementation by Kotlin/Android

## Usage

```kotlin
val color = ColorHash(
    "some string", // string which you want to use as hash
    listOf(0.35, 0.5, 0.65), // lightness list
    listOf(0.35, 0.5, 0.65), // saturation list
    minHue: Int = 0,
    maxHue: Int = 360
).toColor() // returns Android Color class

// or just use
val color2 = "some hash string".toColor()
```

## Installation

Add JitPack to the `dependencyResolutionManagement.repositories` block in your project's `settings.gradle`:

```groovy
dependencyResolutionManagement {
    repositories {
        maven { url "https://jitpack.io" }
    }
}
```

Add the dependency to your Android app module's `build.gradle` (for example, `app/build.gradle`). Replace `<version>` with a published release version.

```groovy
dependencies {
    implementation 'com.github.unhappychoice:color-hash.kt:<version>'
}
```

## LISENCE
see [LISENCE](./LISENCE)

## Author

[@unhappychoice](https://unhappychoice.com)
