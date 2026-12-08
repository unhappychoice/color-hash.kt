#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.api-examples-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
android_jar="${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK directory}/platforms/android-35/android.jar"
api_reference=docs/api-reference.md
getting_started=docs/getting-started.md
source_dir=lib/src/main/java/com/github/unhappychoice/colorhash

extract_example() {
    awk -v start="$1" '
        index($0, start) == 1 { found = 1; next }
        found && !code && /^#+ / { exit }
        found && /^```kotlin$/ { code = 1; next }
        code && /^```$/ { exit }
        code { print }
    ' "$2"
}

extract_sources() {
    mkdir "$test_dir/$2"
    git archive "$1" "$source_dir" | tar -x -C "$test_dir/$2"
}

version=$(sed -n "s|.*implementation 'com.github.unhappychoice:color-hash.kt:\([^']*\)'|\1|p" "$getting_started")
extract_sources "$version" release
extract_example '# API reference' "$api_reference" > "$test_dir/HexExample.kt"
extract_example '## Color an Android view' "$getting_started" > "$test_dir/ViewExample.kt"
extract_example '### Hue ranges that cross zero' "$api_reference" > "$test_dir/HueExample.kt"
test -s "$test_dir/ViewExample.kt"
expected_hex=$(sed -n 's|^val hex = color.toHexString() // \(#[0-9a-f]\{6\}\)$|\1|p' "$test_dir/HexExample.kt")
test -n "$expected_hex"
cat >> "$test_dir/HexExample.kt" <<KOTLIN

fun main() {
    check(hex == "$expected_hex") { "Expected $expected_hex, got \$hex" }
    check(kotlin.math.abs(hsl.hue - 340.08) < 0.01) { "Expected about 340.08°, got \${hsl.hue}" }
}
KOTLIN
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/release.jar" \
    "$test_dir/release/$source_dir/"*.kt "$test_dir/HexExample.kt" "$test_dir/ViewExample.kt" "$test_dir/HueExample.kt"
java -jar "$test_dir/release.jar"

revision=$(sed -n 's|^\[newer-source\]: https://github.com/unhappychoice/color-hash.kt/tree/||p' "$api_reference")
avatar_revision=$(sed -n 's|^\[avatar-source\]: https://github.com/unhappychoice/color-hash.kt/tree/||p' README.md)
test "$avatar_revision" = "$revision"
extract_sources "$revision" newer
extract_example 'For an initials avatar,' README.md > "$test_dir/AvatarExample.kt"
extract_example '### Reuse custom palettes' "$api_reference" > "$test_dir/PreparedPaletteExample.kt"
test -s "$test_dir/AvatarExample.kt"
test -s "$test_dir/PreparedPaletteExample.kt"
cat >> "$test_dir/HueExample.kt" <<'KOTLIN'

fun main() {
    check(kotlin.math.abs(hsl.hue - 411.64) < 0.01) { "Expected about 411.64°, got ${hsl.hue}" }
    check(hsl.toRGB() == hsl.copy(hue = hsl.hue - 360).toRGB())
}
KOTLIN
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/newer.jar" \
    "$test_dir/newer/$source_dir/"*.kt "$test_dir/PreparedPaletteExample.kt" \
    "$test_dir/AvatarExample.kt" "$test_dir/HueExample.kt"
java -jar "$test_dir/newer.jar"

fixed_rgb_revision=$(sed -n 's|^\[fixed-rgb-source\]: https://github.com/unhappychoice/color-hash.kt/tree/||p' "$api_reference")
extract_sources "$fixed_rgb_revision" fixed-rgb
extract_example '## Fixed RGB palettes' "$api_reference" > "$test_dir/FixedPaletteExample.kt"
extract_example '### Reuse fixed RGB palettes' "$api_reference" > "$test_dir/PreparedRGBPaletteExample.kt"
test -s "$test_dir/FixedPaletteExample.kt"
test -s "$test_dir/PreparedRGBPaletteExample.kt"
cat >> "$test_dir/FixedPaletteExample.kt" <<'KOTLIN'

fun main() {
    check(hex == "#ea4335") { "Expected #ea4335, got $hex" }
}
KOTLIN
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/fixed-rgb.jar" \
    "$test_dir/fixed-rgb/$source_dir/"*.kt "$test_dir/FixedPaletteExample.kt" "$test_dir/PreparedRGBPaletteExample.kt"
java -jar "$test_dir/fixed-rgb.jar"
