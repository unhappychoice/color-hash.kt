check_fixed_rgb_outputs() {
    check_fixed_rgb_hex pinned "$1" 'val hex = swatch.toHex() //' "$2" &&
        check_fixed_rgb_hex current "$1" '// Current source:' "$3"
}

check_fixed_rgb_hex() {
    expected=$(awk -v marker="$3" '
        index($0, marker) == 1 {
            count++
            value = substr($0, length(marker) + 1)
        }
        END {
            if (count == 1 && length(value) == 8 && value ~ /^ #[0-9a-f]+$/)
                print substr(value, 2)
        }
    ' "$2") || return 1
    if [ -z "$expected" ]; then
        printf 'Missing, malformed, or ambiguous %s fixed RGB hex value\n' "$1" >&2
        return 1
    fi
    if [ "$expected" != "$4" ]; then
        printf 'Expected %s fixed RGB hex %s, got %s\n' "$1" "$expected" "$4" >&2
        return 1
    fi
}
