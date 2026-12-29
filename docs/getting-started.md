# Getting started

Use `color-hash.kt` to derive a background color from a stable string, such as a user ID, in an existing Kotlin Android app.

## Install from JitPack

Add JitPack to the repositories used to resolve dependencies in your project's `settings.gradle`. Keep the repositories your project already uses. Gradle resolves `com.github.unhappychoice:color-hash.kt` exclusively from JitPack.

<!-- checked-example: getting-started-jitpack -->

```groovy
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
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

Add the library to your app module's `build.gradle` and sync the project with Gradle.

<!-- checked-example: getting-started-dependency -->

```groovy
dependencies {
    implementation 'com.github.unhappychoice:color-hash.kt:0.2.0'
}
```

## Color an Android view

Add this function to a Kotlin file in your app, then call it with a view from your layout and a stable ID, such as `"user-42"`.

<!-- checked-example: android-view -->

```kotlin
import android.view.View
import com.github.unhappychoice.colorhash.toColor

fun applyUserColor(view: View, userId: String) {
    view.setBackgroundColor(userId.toColor())
}
```

The extension returns an opaque Android color integer. Within the same library version, passing the same ID with the default options gives the same color each time.

See the [API reference](api-reference.md) for `0.2.0` constructor options and output formats, including a hex color example. The reference also marks examples that require a newer source revision.
