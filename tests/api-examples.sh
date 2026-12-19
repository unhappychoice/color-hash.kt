#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. ./tests/extract-source-revision.sh
. ./scripts/android-sdk.sh
test_dir=$(mktemp -d "$PWD/.api-examples-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
api_reference=docs/api-reference.md
getting_started=docs/getting-started.md
main_dir=lib/src/main

. ./tests/extract-example.sh
. ./tests/check-fixed-rgb.sh

build_revision() {
    mkdir "$test_dir/$2"
    git archive "$1" "$main_dir" | tar -x -C "$test_dir/$2"
    compile_library "$2" "$test_dir/$2"
}

compile_library() (
    library="$test_dir/$1-library.jar"
    main="$2/$main_dir"
    shift 2
    # kotlinc recursively compiles source directories. Older revisions only have java.
    for root in "$main/java" "$main/kotlin"; do
        if [ -d "$root" ]; then
            set -- "$@" "$root"
        fi
    done
    "${KOTLINC:-kotlinc}" -classpath "$android_jar" -d "$library" "$@"
)

compile_examples() (
    name=$1
    shift
    "${KOTLINC:-kotlinc}" -classpath "$test_dir/$name-library.jar:$android_jar" \
        -d "$test_dir/$name.jar" "$@"
)

run_examples() {
    java -cp "$test_dir/$1.jar:$test_dir/$1-library.jar" "$2"
}

fixture="$test_dir/fixture"
mkdir -p "$fixture/$main_dir/java/example/nested" "$fixture/$main_dir/kotlin/example/nested" \
    "$fixture/lib/src/test/kotlin"
echo 'package example.nested; const val first = 1' > "$fixture/$main_dir/java/example/nested/First.kt"
echo 'package example.nested; const val second = 2' > "$fixture/$main_dir/kotlin/example/nested/Second.kt"
echo 'package example.nested; internal fun hidden() = 3' > "$fixture/$main_dir/kotlin/example/nested/Hidden.kt"
echo 'error("Test sources must be excluded")' > "$fixture/lib/src/test/kotlin/Excluded.kt"
echo 'val sum = example.nested.first + example.nested.second' > "$fixture/Example.kt"
compile_library fixture "$fixture"
compile_examples fixture "$fixture/Example.kt"
echo 'val value = example.nested.hidden()' > "$fixture/InternalExample.kt"
if compile_examples fixture "$fixture/InternalExample.kt" 2> "$fixture/errors"; then
    echo "Examples must not access internal library declarations" >&2
    exit 1
fi
grep -Ei 'cannot access.*hidden.*internal' "$fixture/errors" > /dev/null || {
    cat "$fixture/errors" >&2
    exit 1
}

version=$(extract_release_version < "$getting_started")
grep -Fq "implementation 'com.github.unhappychoice:color-hash.kt:$version'" README.md
build_revision "$version" release
{
    printf 'package com.github.unhappychoice.example\n\n'
    extract_example readme-usage README.md
} > "$test_dir/ReadmeExample.kt"
extract_example hex-color "$api_reference" > "$test_dir/HexExample.kt"
extract_example android-view "$getting_started" > "$test_dir/ViewExample.kt"
extract_example wrapped-hue "$api_reference" > "$test_dir/HueExample.kt"
extract_example large-hue-endpoints "$api_reference" > "$test_dir/Endpoints.kt"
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
    check(extremeHue == -2147483648.0) { "Unexpected extreme hue: \$extremeHue" }
    check(fixedHue == 16777216.0) { "Unexpected fixed hue: \$fixedHue" }
    checkPaletteMutation(expectedLightness = 0.2, expectedSaturation = 0.9)
    check(kotlin.math.abs(hsl.hue - 340.08) < 0.01) { "Expected about 340.08°, got \${hsl.hue}" }
}
KOTLIN
compile_examples release -include-runtime \
    "$test_dir/Endpoints.kt" "$test_dir/HexExample.kt" "$test_dir/ViewExample.kt" \
    "$test_dir/HueExample.kt" "$test_dir/PaletteMutation.kt" "$test_dir/ReadmeExample.kt"
run_examples release HexExampleKt

cat >> "$test_dir/Endpoints.kt" <<'KOTLIN'

fun main() {
    check(kotlin.math.abs(extremeHue + 711839983.93) < 0.01) { "Unexpected extreme hue: $extremeHue" }
    check(fixedHue == 16777217.0) { "Unexpected fixed hue: $fixedHue" }
}
KOTLIN
revision=$(extract_source_revision newer-source < "$api_reference")
build_revision "$revision" newer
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
compile_examples newer -include-runtime \
    "$test_dir/Endpoints.kt" "$test_dir/PreparedPaletteExample.kt" \
    "$test_dir/HueExample.kt" "$test_dir/PaletteMutation.kt" "$@"
run_examples newer HueExampleKt
run_examples newer EndpointsKt

if [ "$avatar_revision" != "$revision" ]; then
    build_revision "$avatar_revision" avatar
    compile_examples avatar \
        "$test_dir/AvatarExample.kt"
fi

fixed_revision=$(extract_source_revision fixed-rgb-source < "$api_reference")
build_revision "$fixed_revision" fixed
extract_example fixed-rgb-palette "$api_reference" > "$test_dir/FixedPaletteExample.kt"
cat >> "$test_dir/FixedPaletteExample.kt" <<'KOTLIN'

fun main() = println(hex)
KOTLIN
compile_examples fixed -include-runtime \
    "$test_dir/FixedPaletteExample.kt"
pinned_output=$(run_examples fixed FixedPaletteExampleKt)
compile_library current-fixed .
compile_examples current-fixed -include-runtime \
    "$test_dir/Endpoints.kt" "$test_dir/FixedPaletteExample.kt"
run_examples current-fixed EndpointsKt
current_output=$(run_examples current-fixed FixedPaletteExampleKt)
check_fixed_rgb_outputs "$test_dir/FixedPaletteExample.kt" "$api_reference" "$pinned_output" "$current_output"

prepared_revision=$(extract_source_revision prepared-rgb-source < "$api_reference")
build_revision "$prepared_revision" prepared-rgb
extract_example prepared-rgb-palette "$api_reference" > "$test_dir/PreparedRGBPaletteExample.kt"
compile_examples prepared-rgb \
    "$test_dir/PreparedRGBPaletteExample.kt"

source_revision=$(extract_source_checkout < README.md)
test "${#source_revision}" -eq 40
build_revision "$source_revision" source
extract_example multiple-hue-ranges "$api_reference" > "$test_dir/MultipleHueRangesExample.kt"
extract_example distinct-swatches "$api_reference" > "$test_dir/DistinctSwatchesExample.kt"
compile_examples source \
    "$test_dir/MultipleHueRangesExample.kt" \
    "$test_dir/DistinctSwatchesExample.kt"
