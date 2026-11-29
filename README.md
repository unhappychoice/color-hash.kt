# color-hash.kt
[![CI](https://github.com/unhappychoice/color-hash.kt/actions/workflows/ci.yml/badge.svg)](https://github.com/unhappychoice/color-hash.kt/actions/workflows/ci.yml)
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

```groovy
allprojects {
    repositories {
        maven { url "https://jitpack.io" }
    }
}

dependencies {
    compile 'com.github.unhappychoice:color-hash.kt:$version'
}
```

## LISENCE
see [LISENCE](./LISENCE)

## Author

[@unhappychoice](https://unhappychoice.com)
