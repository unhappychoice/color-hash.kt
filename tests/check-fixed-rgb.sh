check_fixed_rgb_outputs() {
    pinned_hex=$(sed -n 's|^val hex = swatch\.toHex() // \(#[0-9a-f]\{6\}\)$|\1|p' "$1") || return 1
    current_hex=$(sed -n -e "s/$(printf '\r')\$//" \
        -e 's|^.*The current source .*ordered palette select `\(#[0-9a-f]\{6\}\)`\.$|\1|p' "$2") || return 1

    check_fixed_rgb_hex pinned "$pinned_hex" "$3" &&
        check_fixed_rgb_hex current "$current_hex" "$4"
}

check_fixed_rgb_hex() {
    if [ -z "$2" ]; then
        printf 'Missing or malformed %s fixed RGB hex value\n' "$1" >&2
        return 1
    fi
    if [ "$2" != "$3" ]; then
        printf 'Expected %s fixed RGB hex %s, got %s\n' "$1" "$2" "$3" >&2
        return 1
    fi
}
