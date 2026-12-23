#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.color-swatch-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
swatch="$test_dir/swatch.svg"
expected_hex='#123456'

cat > "$swatch" <<SVG
<svg xmlns="http://www.w3.org/2000/svg">
  <title id="title">ColorHash output for “hex color”: $expected_hex</title>
  <rect fill="#ffffff"/>
  <rect id="sample" fill="$expected_hex"/>
  <text>$expected_hex</text>
</svg>
SVG

expect_invalid() {
    fixture="$test_dir/$1.svg"
    sed "$2" "$swatch" > "$fixture"
    if python3 tests/check-color-swatch.py "$fixture" "$expected_hex" 2> "$test_dir/error"; then
        echo "Unexpectedly accepted $1" >&2
        exit 1
    fi
    grep -Fq "$3" "$test_dir/error" || { cat "$test_dir/error" >&2; exit 1; }
}

python3 tests/check-color-swatch.py "$swatch" "$expected_hex"
expect_invalid wrong-fill "/id=\"sample\"/s/$expected_hex/#ff0000/; s/#ffffff/$expected_hex/" 'expected sample fill'
expect_invalid missing-id 's/ id="sample"//' 'expected exactly one element'
expect_invalid duplicate-id '/id="sample"/p' 'expected exactly one element'
expect_invalid wrong-title "/<title/s/$expected_hex/#ff0000/" 'expected a title'
expect_invalid wrong-label "/<text/s/$expected_hex/#ff0000/" 'expected a text label'
