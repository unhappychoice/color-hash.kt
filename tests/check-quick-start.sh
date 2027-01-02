check_quick_start_annotation() {
    annotation=$(awk 'sub(/^.*\/\/[[:blank:]]*#/, "#") { $1 = $1; print }' "$1")
    if [ "$annotation" != "$2 in $3" ]; then
        printf 'Expected Quick start annotation "// %s in %s", got "%s"\n' "$2" "$3" "$annotation" >&2
        return 1
    fi
}
