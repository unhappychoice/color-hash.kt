# color-hash.kt
[![CI](https://github.com/unhappychoice/color-hash.kt/actions/workflows/ci.yml/badge.svg)](https://github.com/unhappychoice/color-hash.kt/actions/workflows/ci.yml)
[![](https://jitpack.io/v/unhappychoice/color-hash.kt.svg)](https://jitpack.io/#unhappychoice/color-hash.kt)
[![codecov](https://codecov.io/gh/unhappychoice/color-hash.kt/branch/master/graph/badge.svg)](https://codecov.io/gh/unhappychoice/color-hash.kt)
[![Libraries.io dependency status for GitHub repo](https://img.shields.io/librariesio/github/unhappychoice/color-hash.kt.svg)](https://libraries.io/github/unhappychoice/color-hash.kt)
![GitHub](https://img.shields.io/github/license/unhappychoice/color-hash.kt.svg)

A Kotlin port of [color-hash](https://github.com/zenozeng/color-hash) for Android developers who need repeatable colors for strings such as user IDs.

## Features

- Derive a repeatable color from a string, such as a user ID.
- Customize the hue range and the available saturation and lightness values.
- Get the result as HSL, RGB, a hex string, or a packed Android color integer.

## Usage

![Color swatch for the string “hex color” with default options (#c5b587)](docs/color-swatch.svg)

The swatch shows `ColorHash("hex color").toHexString()` in version `0.2.0` (`#c5b587`). With the same default options, the current source returns `#78623a`.

<!-- checked-example: readme-usage -->

```kotlin
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.toColor

val color = ColorHash(
    "some string", // string which you want to use as hash
    listOf(0.35, 0.5, 0.65), // lightness list
    listOf(0.35, 0.5, 0.65), // saturation list
    minHue = 0,
    maxHue = 360
).toColor() // returns a packed Android color Int

// or just use
val color2 = "some hash string".toColor()
```

For an initials avatar, call `toColorPair()` to get the background and the text color as opaque Android color ints. It picks the higher-contrast color from black and white, choosing black on ties.

Version `0.2.0` lacks `toColorPair()`. To run this example, [build from source](#build-from-source) at the revision shown below (`f323b2a`). CI also checks the example against [source revision `a199800`][avatar-source].

<!-- checked-example: initials-avatar -->

```kotlin
import android.widget.TextView
import com.github.unhappychoice.colorhash.ColorHash

fun applyAvatarColors(avatar: TextView) {
    val colors = ColorHash("ada@example.com").toColorPair()
    avatar.text = "AL"
    avatar.setBackgroundColor(colors.background)
    avatar.setTextColor(colors.foreground)
}
```

## Installation

Add JitPack to the `dependencyResolutionManagement.repositories` block in your project's `settings.gradle`. Keep your existing repositories. Gradle resolves `com.github.unhappychoice:color-hash.kt` exclusively from JitPack.

<!-- checked-example: readme-jitpack -->

```groovy
dependencyResolutionManagement {
    repositories {
        exclusiveContent {
            forRepository {
                maven {
                    url = uri("https://jitpack.io")
                }
            }
            filter {
                includeModule("com.github.unhappychoice", "color-hash.kt")
            }
        }
    }
}
```

Add the dependency to your Android app module's `build.gradle` (for example, `app/build.gradle`) and sync Gradle.

<!-- checked-example: readme-dependency -->

```groovy
dependencies {
    implementation 'com.github.unhappychoice:color-hash.kt:0.2.0'
}
```

### Build from source

Use JDK 21 and install Android SDK Platform 35 and Build-Tools 36.0.0. Set `ANDROID_HOME` to your Android SDK directory. Clone this repository, then run the following from the repository root to publish the AAR from the verified source revision to Maven Local.

<!-- checked-example: readme-source-build -->

```sh
git checkout --detach f323b2a45bdcc270621368cb876aa973fd7fe00d
./gradlew :lib:publishToMavenLocal
```

In your app project's `settings.gradle`, add the following Maven Local entry to `dependencyResolutionManagement.repositories`. Keep your existing repositories. Gradle resolves `com.github.unhappychoice:color-hash` exclusively from Maven Local.

<!-- checked-example: readme-maven-local -->

```groovy
dependencyResolutionManagement {
    repositories {
        exclusiveContent {
            forRepository {
                mavenLocal()
            }
            filter {
                includeModule("com.github.unhappychoice", "color-hash")
            }
        }
    }
}
```

Replace the JitPack dependency in your app module's `build.gradle` with the following. Substitute the version from `lib/build/publications/release/pom-default.xml` for `<version>`, then sync Gradle.

```groovy
dependencies {
    implementation 'com.github.unhappychoice:color-hash:<version>'
}
```

For another tag or commit, check that revision's Gradle wrapper, compatible JDK version, Android SDK requirements, and publication configuration. The publish task and Maven coordinates can differ.

## Quick start

Add this code to a Kotlin file in your app to turn a string into a hex color with the default options.

```kotlin
import com.github.unhappychoice.colorhash.ColorHash

val hex = ColorHash("hex color").toHexString() // #c5b587 in 0.2.0
```

See [Getting started](docs/getting-started.md) for a complete Android view example or the [API reference](docs/api-reference.md) for constructor options and output formats.

See [FAQ and troubleshooting](docs/faq.md) for Gradle resolution and color behavior.

## License
See [LICENSE](./LICENSE).

## Author

[@unhappychoice](https://unhappychoice.com)

[avatar-source]: https://github.com/unhappychoice/color-hash.kt/tree/a1998007b54857c888c655992ecd8b1ef19b6a2b
