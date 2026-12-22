#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.color-swatch-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
swatch=docs/color-swatch.svg
expected_hex='#c5b587'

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
expect_invalid wrong-fill 's/fill="#c5b587"/fill="#ff0000"/; s/fill="#ffffff"/fill="#c5b587"/' 'expected sample fill'
expect_invalid missing-id 's/ id="sample"//' 'expected exactly one element'
expect_invalid duplicate-id '/id="sample"/p' 'expected exactly one element'
expect_invalid wrong-title '/<title/s/#c5b587/#ff0000/' 'expected a title'
expect_invalid wrong-label '/<text/s/#c5b587/#ff0000/' 'expected a text label'
