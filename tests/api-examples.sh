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
. ./tests/check-quick-start.sh

write_example() {
    package_name=$(printf '%s' "$1" | tr '-' '_')
    printf 'package examples.%s\n\n' "$package_name"
    extract_example "$1" "$2"
}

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
    "${KOTLINC:-kotlinc}" -Werror -classpath "$test_dir/$name-library.jar:$android_jar" \
        -d "$test_dir/$name.jar" "$@"
)

run_examples() {
    classpath="$test_dir/$1.jar:$test_dir/$1-library.jar"
    shift
    java -cp "$classpath" "$@"
}

version=$(documented_release_version "$getting_started" README.md)

fixture="$test_dir/fixture"
mkdir -p "$fixture/$main_dir/java/example/nested" "$fixture/$main_dir/kotlin/example/nested" \
    "$fixture/lib/src/test/kotlin"
echo 'package example.nested; const val first = 1' > "$fixture/$main_dir/java/example/nested/First.kt"
echo 'package example.nested; const val second = 2' > "$fixture/$main_dir/kotlin/example/nested/Second.kt"
echo 'package example.nested; internal fun hidden() = 3' > "$fixture/$main_dir/kotlin/example/nested/Hidden.kt"
echo 'error("Test sources must be excluded")' > "$fixture/lib/src/test/kotlin/Excluded.kt"
cat > "$fixture/examples.md" <<'MARKDOWN'
<!-- checked-example: first -->
```kotlin
val sum = example.nested.first + example.nested.second
val color = "blue"
```
<!-- checked-example: second -->
```kotlin
val sum = 3
```
MARKDOWN
write_example first "$fixture/examples.md" > "$fixture/First.kt"
write_example second "$fixture/examples.md" > "$fixture/Second.kt"
compile_library fixture "$fixture"
compile_examples fixture "$fixture/First.kt" "$fixture/Second.kt"
cat > "$fixture/Warning.kt" <<'KOTLIN'
@Deprecated("Use first instead")
fun legacyValue() = 1
val value = legacyValue()
KOTLIN
if compile_examples fixture "$fixture/Warning.kt" 2> "$fixture/errors"; then
    echo "Expected Kotlin warnings to fail example compilation" >&2
    exit 1
fi
grep -i 'legacyValue.*deprecated' "$fixture/errors" > /dev/null || {
    cat "$fixture/errors" >&2
    exit 1
}

echo 'val selectedColor = color' >> "$fixture/Second.kt"
if compile_examples fixture "$fixture/First.kt" "$fixture/Second.kt" 2> "$fixture/errors"; then
    echo "Examples must not implicitly access declarations in other snippets" >&2
    exit 1
fi
grep -Ei 'unresolved reference.*color' "$fixture/errors" > /dev/null || {
    cat "$fixture/errors" >&2
    exit 1
}

echo 'val value = example.nested.hidden()' > "$fixture/InternalExample.kt"
if compile_examples fixture "$fixture/InternalExample.kt" 2> "$fixture/errors"; then
    echo "Examples must not access internal library declarations" >&2
    exit 1
fi
grep -Ei 'cannot access.*hidden.*internal' "$fixture/errors" > /dev/null || {
    cat "$fixture/errors" >&2
    exit 1
}

build_revision "$version" release
write_example readme-usage README.md > "$test_dir/ReadmeExample.kt"
write_example readme-quick-start README.md > "$test_dir/QuickStart.kt"
write_example hex-color "$api_reference" > "$test_dir/HexExample.kt"
write_example rgb-reference "$api_reference" > "$test_dir/RgbReference.kt"
cat >> "$test_dir/RgbReference.kt" <<'KOTLIN'

fun main() {
    check(color == ColorHash("user-42").toRGB())
}
KOTLIN
write_example android-view "$getting_started" > "$test_dir/ViewExample.kt"
write_example wrapped-hue "$api_reference" > "$test_dir/HueExample.kt"
write_example large-hue-endpoints "$api_reference" > "$test_dir/Endpoints.kt"
expected_hex=$(sed -n 's|^val hex = color.toHexString() // \(#[0-9a-f]\{6\}\)$|\1|p' "$test_dir/HexExample.kt")
test -n "$expected_hex"
swatch_label='Color swatch for the string “hex color” with default options'
grep -Fq "![$swatch_label ($expected_hex)](docs/color-swatch.svg)" README.md
check_quick_start_annotation "$test_dir/QuickStart.kt" "$expected_hex" "$version"
python3 tests/check-color-swatch.py docs/color-swatch.svg "$expected_hex"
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
cat > "$test_dir/FixedHslChecks.kt" <<'KOTLIN'
import com.github.unhappychoice.colorhash.ColorHash
import com.github.unhappychoice.colorhash.HSL

fun main(args: Array<String>) {
    val (expectedHex, saturation, lightness) = args
    val color = ColorHash("id", listOf(0.5), listOf(1.0), 150, 150)
    val hsl = color.toHSL()
    check(hsl == HSL(150.0, 1.0, 0.5)) { "Unexpected HSL: $hsl" }
    val hex = color.toHexString()
    check(hex == expectedHex) { "Expected $expectedHex, got $hex" }

    val fixedHue = ColorHash("user-42", minHue = 120, maxHue = 120).toHSL()
    val expected = HSL(120.0, saturation.toDouble(), lightness.toDouble())
    check(fixedHue == expected) { "Expected $expected, got $fixedHue" }
}
KOTLIN
cat > "$test_dir/ReleaseChecks.kt" <<KOTLIN
import examples.hex_color.hex
import examples.large_hue_endpoints.extremeHue
import examples.large_hue_endpoints.fixedHue
import examples.readme_quick_start.hex as quickStartHex
import examples.wrapped_hue.hsl

fun main() {
    check(hex == "$expected_hex") { "Expected $expected_hex, got \$hex" }
    check(quickStartHex == "$expected_hex") { "Quick start expected $expected_hex, got \$quickStartHex" }
    check(extremeHue == -2147483648.0) { "Unexpected extreme hue: \$extremeHue" }
    check(fixedHue == 16777216.0) { "Unexpected fixed hue: \$fixedHue" }
    checkPaletteMutation(expectedLightness = 0.2, expectedSaturation = 0.9)
    check(kotlin.math.abs(hsl.hue - 340.08) < 0.01) { "Expected about 340.08°, got \${hsl.hue}" }
}
KOTLIN
compile_examples release -include-runtime \
    "$test_dir/QuickStart.kt" "$test_dir/RgbReference.kt" \
    "$test_dir/FixedHslChecks.kt" "$test_dir/ReleaseChecks.kt" "$test_dir/HexExample.kt" "$test_dir/ViewExample.kt" \
    "$test_dir/Endpoints.kt" "$test_dir/HueExample.kt" "$test_dir/PaletteMutation.kt" "$test_dir/ReadmeExample.kt"
run_examples release ReleaseChecksKt
run_examples release examples.rgb_reference.RgbReferenceKt
run_examples release FixedHslChecksKt '#00ff7f' 0.35 0.35

revision=$(extract_source_revision newer-source < "$api_reference")
build_revision "$revision" newer
write_example prepared-palette "$api_reference" > "$test_dir/PreparedPaletteExample.kt"
cat > "$test_dir/EndpointChecks.kt" <<'KOTLIN'
import examples.large_hue_endpoints.extremeHue
import examples.large_hue_endpoints.fixedHue

fun main() {
    check(kotlin.math.abs(extremeHue + 711839983.93) < 0.01) { "Unexpected extreme hue: $extremeHue" }
    check(fixedHue == 16777217.0) { "Unexpected fixed hue: $fixedHue" }
}
KOTLIN
cat > "$test_dir/NewerChecks.kt" <<'KOTLIN'
import examples.wrapped_hue.hsl

fun main() {
    check(kotlin.math.abs(hsl.hue - 411.64) < 0.01) { "Expected about 411.64°, got ${hsl.hue}" }
    check(hsl.toRGB() == hsl.copy(hue = hsl.hue - 360).toRGB())
    checkPaletteMutation(expectedLightness = 0.5, expectedSaturation = 0.35)
}
KOTLIN
avatar_revision=$(extract_source_revision avatar-source < README.md)
write_example initials-avatar README.md > "$test_dir/AvatarExample.kt"
set --
if [ "$avatar_revision" = "$revision" ]; then
    set -- "$test_dir/AvatarExample.kt"
fi
compile_examples newer -include-runtime \
    "$test_dir/EndpointChecks.kt" "$test_dir/Endpoints.kt" \
    "$test_dir/NewerChecks.kt" "$test_dir/PreparedPaletteExample.kt" \
    "$test_dir/HueExample.kt" "$test_dir/PaletteMutation.kt" "$@"
run_examples newer EndpointChecksKt
run_examples newer NewerChecksKt

if [ "$avatar_revision" != "$revision" ]; then
    build_revision "$avatar_revision" avatar
    compile_examples avatar \
        "$test_dir/AvatarExample.kt"
fi

fixed_revision=$(extract_source_revision fixed-rgb-source < "$api_reference")
build_revision "$fixed_revision" fixed
write_example fixed-rgb-palette "$api_reference" > "$test_dir/FixedPaletteExample.kt"
cat > "$test_dir/FixedPaletteChecks.kt" <<'KOTLIN'
fun main() = println(examples.fixed_rgb_palette.hex)
KOTLIN
compile_examples fixed -include-runtime \
    "$test_dir/FixedPaletteChecks.kt" "$test_dir/FixedPaletteExample.kt"
pinned_output=$(run_examples fixed FixedPaletteChecksKt)
compile_library current-fixed .
compile_examples current-fixed -include-runtime \
    "$test_dir/RgbReference.kt" \
    "$test_dir/EndpointChecks.kt" "$test_dir/Endpoints.kt" \
    "$test_dir/FixedPaletteChecks.kt" "$test_dir/FixedPaletteExample.kt" "$test_dir/FixedHslChecks.kt"
run_examples current-fixed EndpointChecksKt
run_examples current-fixed examples.rgb_reference.RgbReferenceKt
run_examples current-fixed FixedHslChecksKt '#00ff80' 0.5 0.65
current_output=$(run_examples current-fixed FixedPaletteChecksKt)
check_fixed_rgb_outputs "$test_dir/FixedPaletteExample.kt" "$pinned_output" "$current_output"

prepared_revision=$(extract_source_revision prepared-rgb-source < "$api_reference")
build_revision "$prepared_revision" prepared-rgb
write_example prepared-rgb-palette "$api_reference" > "$test_dir/PreparedRGBPaletteExample.kt"
compile_examples prepared-rgb \
    "$test_dir/PreparedRGBPaletteExample.kt"

source_revision=$(extract_source_checkout README.md)
build_revision "$source_revision" source
write_example multiple-hue-ranges "$api_reference" > "$test_dir/MultipleHueRangesExample.kt"
write_example distinct-swatches "$api_reference" > "$test_dir/DistinctSwatchesExample.kt"
cat >> "$test_dir/DistinctSwatchesExample.kt" <<'KOTLIN'

fun main() {
    val sample = mapOf("a" to RGB(1, 2, 3), "c" to RGB(4, 5, 6))
    check(serializeAssignments(sample, listOf("a", "c")) == "a=1,2,3;c=4,5,6")

    println(serializeAssignments(swatchesById, listOf("books", "games", "music")))
    println(serializeAssignments(ColorHash.assignRGB(listOf("books"), palette.take(1)), listOf("books")))
    println(serializeAssignments(ColorHash.assignRGB(listOf("a", "c"), palette), listOf("a", "c")))
}

private fun serializeAssignments(assignments: Map<String, RGB>, expectedIds: List<String>): String {
    check(assignments.keys.toList() == expectedIds) { "Unexpected ID order: ${assignments.keys}" }
    return assignments.entries.joinToString(";") { (id, rgb) ->
        "$id=${rgb.red},${rgb.green},${rgb.blue}"
    }
}
KOTLIN
compile_examples source -include-runtime \
    "$test_dir/MultipleHueRangesExample.kt" \
    "$test_dir/DistinctSwatchesExample.kt"
compile_examples current-fixed -include-runtime "$test_dir/DistinctSwatchesExample.kt"
run_examples source examples.distinct_swatches.DistinctSwatchesExampleKt > "$test_dir/pinned.txt"
run_examples current-fixed examples.distinct_swatches.DistinctSwatchesExampleKt > "$test_dir/current.txt"
diff -u "$test_dir/pinned.txt" "$test_dir/current.txt"
