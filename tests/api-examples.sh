#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. ./tests/extract-source-revision.sh
. ./gradle/android-sdk.properties
test_dir=$(mktemp -d "$PWD/.api-examples-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
android_jar="${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK directory}/platforms/android-${android_compile_sdk}/android.jar"
api_reference=docs/api-reference.md
getting_started=docs/getting-started.md
source_dir=lib/src/main/java/com/github/unhappychoice/colorhash

extract_example() {
    awk -v id="$1" -f tests/extract-api-example.awk "$2"
}

extract_sources() {
    mkdir "$test_dir/$2"
    git archive "$1" "$source_dir" | tar -x -C "$test_dir/$2"
}

version=$(extract_release_version < "$getting_started")
grep -Fq "implementation 'com.github.unhappychoice:color-hash.kt:$version'" README.md
extract_sources "$version" release
{
    printf 'package com.github.unhappychoice.example\n\n'
    extract_example readme-usage README.md
} > "$test_dir/ReadmeExample.kt"
extract_example hex-color "$api_reference" > "$test_dir/HexExample.kt"
extract_example android-view "$getting_started" > "$test_dir/ViewExample.kt"
extract_example wrapped-hue "$api_reference" > "$test_dir/HueExample.kt"
expected_hex=$(sed -n 's|^val hex = color.toHexString() // \(#[0-9a-f]\{6\}\)$|\1|p' "$test_dir/HexExample.kt")
test -n "$expected_hex"
grep -Fq "![Color swatch for the string “hex color” with default options ($expected_hex)](docs/color-swatch.svg)" README.md
grep -Fq "val hex = ColorHash(\"hex color\").toHexString() // $expected_hex in $version" README.md
grep -Fq "<title id=\"title\">ColorHash output for “hex color”: $expected_hex</title>" docs/color-swatch.svg
grep -Eq "<rect [^>]*fill=\"$expected_hex\"" docs/color-swatch.svg
grep -Eq "<text [^>]*>$expected_hex</text>" docs/color-swatch.svg
cat > "$test_dir/PaletteMutation.kt" <<'KOTLIN'
import com.github.unhappychoice.colorhash.ColorHash

fun checkPaletteMutation(expectedLightness: Double, expectedSaturation: Double) {
    val lightness = mutableListOf(0.5)
    val saturation = mutableListOf(0.35)
    val hash = ColorHash("", lightness = lightness, saturation = saturation)
    val copied = ColorHash("", lightness = lightness.toList(), saturation = saturation.toList())
    val original = hash.toHSL()
    check(original.lightness == 0.5 && original.saturation == 0.35)

    lightness[0] = 0.2
    saturation[0] = 0.9
    val updated = hash.toHSL()
    check(updated.lightness == expectedLightness) { "Unexpected lightness: ${updated.lightness}" }
    check(updated.saturation == expectedSaturation) { "Unexpected saturation: ${updated.saturation}" }
    check(copied.toHSL() == original)
}
KOTLIN
cat >> "$test_dir/HexExample.kt" <<KOTLIN

fun main() {
    check(hex == "$expected_hex") { "Expected $expected_hex, got \$hex" }
    checkPaletteMutation(expectedLightness = 0.2, expectedSaturation = 0.9)
    check(kotlin.math.abs(hsl.hue - 340.08) < 0.01) { "Expected about 340.08°, got \${hsl.hue}" }
}
KOTLIN
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/release.jar" \
    "$test_dir/release/$source_dir/"*.kt "$test_dir/HexExample.kt" "$test_dir/ViewExample.kt" \
    "$test_dir/HueExample.kt" "$test_dir/PaletteMutation.kt" "$test_dir/ReadmeExample.kt"
java -jar "$test_dir/release.jar"

revision=$(extract_source_revision newer-source < "$api_reference")
extract_sources "$revision" newer
extract_example prepared-palette "$api_reference" > "$test_dir/PreparedPaletteExample.kt"
cat >> "$test_dir/HueExample.kt" <<'KOTLIN'

fun main() {
    check(kotlin.math.abs(hsl.hue - 411.64) < 0.01) { "Expected about 411.64°, got ${hsl.hue}" }
    check(hsl.toRGB() == hsl.copy(hue = hsl.hue - 360).toRGB())
    checkPaletteMutation(expectedLightness = 0.5, expectedSaturation = 0.35)
}
KOTLIN
avatar_revision=$(extract_source_revision avatar-source < README.md)
extract_example initials-avatar README.md > "$test_dir/AvatarExample.kt"
set --
if [ "$avatar_revision" = "$revision" ]; then
    set -- "$test_dir/AvatarExample.kt"
fi
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/newer.jar" \
    "$test_dir/newer/$source_dir/"*.kt "$test_dir/PreparedPaletteExample.kt" \
    "$test_dir/HueExample.kt" "$test_dir/PaletteMutation.kt" "$@"
java -jar "$test_dir/newer.jar"

if [ "$avatar_revision" != "$revision" ]; then
    extract_sources "$avatar_revision" avatar
    "${KOTLINC:-kotlinc}" -classpath "$android_jar" -d "$test_dir/avatar.jar" \
        "$test_dir/avatar/$source_dir/"*.kt "$test_dir/AvatarExample.kt"
fi

fixed_revision=$(extract_source_revision fixed-rgb-source < "$api_reference")
extract_sources "$fixed_revision" fixed
extract_example fixed-rgb-palette "$api_reference" > "$test_dir/FixedPaletteExample.kt"
cat >> "$test_dir/FixedPaletteExample.kt" <<'KOTLIN'

fun main(args: Array<String>) {
    val expected = args.single()
    check(hex == expected) { "Expected $expected, got $hex" }
}
KOTLIN
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/fixed.jar" \
    "$test_dir/fixed/$source_dir/"*.kt "$test_dir/FixedPaletteExample.kt"
java -jar "$test_dir/fixed.jar" "#ea4335"
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -include-runtime -d "$test_dir/current-fixed.jar" \
    "$source_dir/"*.kt "$test_dir/FixedPaletteExample.kt"
java -jar "$test_dir/current-fixed.jar" "#1a73e8"

prepared_revision=$(extract_source_revision prepared-rgb-source < "$api_reference")
extract_sources "$prepared_revision" prepared-rgb
extract_example prepared-rgb-palette "$api_reference" > "$test_dir/PreparedRGBPaletteExample.kt"
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -d "$test_dir/prepared-rgb.jar" \
    "$test_dir/prepared-rgb/$source_dir/"*.kt "$test_dir/PreparedRGBPaletteExample.kt"

source_revision=$(extract_source_checkout < README.md)
test "${#source_revision}" -eq 40
extract_sources "$source_revision" source
extract_example multiple-hue-ranges "$api_reference" > "$test_dir/MultipleHueRangesExample.kt"
extract_example distinct-swatches "$api_reference" > "$test_dir/DistinctSwatchesExample.kt"
"${KOTLINC:-kotlinc}" -classpath "$android_jar" -d "$test_dir/source.jar" \
    "$test_dir/source/$source_dir/"*.kt "$test_dir/MultipleHueRangesExample.kt" \
    "$test_dir/DistinctSwatchesExample.kt"
