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
    awk -v heading="$1" '
        $0 == heading { found = 1; next }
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
test -s "$test_dir/ViewExample.kt"
expected_hex=$(sed -n 's|^val hex = color.toHexString() // \(#[0-9a-f]\{6\}\)$|\1|p' "$test_dir/HexExample.kt")
test -n "$expected_hex"
cat >> "$test_dir/HexExample.kt" <<KOTLIN

fun main() {
    check(hex == "$expected_hex") { "Expected $expected_hex, got \$hex" }
}
KOTLIN
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/release.jar" \
    "$test_dir/release/$source_dir/"*.kt "$test_dir/HexExample.kt" "$test_dir/ViewExample.kt"
java -jar "$test_dir/release.jar"

revision=$(sed -n 's|^\[newer-source\]: https://github.com/unhappychoice/color-hash.kt/tree/||p' "$api_reference")
extract_sources "$revision" newer
extract_example '### Reuse custom palettes' "$api_reference" > "$test_dir/PreparedPaletteExample.kt"
extract_example '## Fixed RGB palettes' "$api_reference" > "$test_dir/FixedPaletteExample.kt"
test -s "$test_dir/PreparedPaletteExample.kt"
test -s "$test_dir/FixedPaletteExample.kt"
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -d "$test_dir/newer.jar" \
    "$test_dir/newer/$source_dir/"*.kt "$test_dir/PreparedPaletteExample.kt" "$test_dir/FixedPaletteExample.kt"

prepared_rgb_revision=$(sed -n 's|^\[prepared-rgb-source\]: https://github.com/unhappychoice/color-hash.kt/tree/||p' "$api_reference")
extract_sources "$prepared_rgb_revision" prepared-rgb
extract_example '### Reuse fixed RGB palettes' "$api_reference" > "$test_dir/PreparedRGBPaletteExample.kt"
test -s "$test_dir/PreparedRGBPaletteExample.kt"
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -d "$test_dir/prepared-rgb.jar" \
    "$test_dir/prepared-rgb/$source_dir/"*.kt "$test_dir/PreparedRGBPaletteExample.kt"
