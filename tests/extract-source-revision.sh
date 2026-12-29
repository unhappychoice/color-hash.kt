documented_release_version() {
    getting_started_version=$(extract_release_version getting-started-dependency "$1") || return 1
    readme_version=$(extract_release_version readme-dependency "$2") || return 1
    if [ "$getting_started_version" != "$readme_version" ]; then
        printf 'Release dependency mismatch: %s uses %s, %s uses %s\n' \
            "$1" "$getting_started_version" "$2" "$readme_version" >&2
        return 1
    fi
    printf '%s\n' "$getting_started_version"
}

extract_release_version() {
    snippet=$(extract_example "$1" "$2" groovy) || return 1
    printf '%s\n' "$snippet" | awk -F "'" '
        /^[[:space:]]*$/ { next }
        { line++ }
        line == 1 && /^[[:blank:]]*dependencies[[:blank:]]*[{][[:blank:]]*$/ { next }
        line == 2 && NF == 3 && $1 ~ /^[[:blank:]]*implementation[[:blank:]]+$/ && $3 ~ /^[[:blank:]]*$/ {
            if (sub(/^com[.]github[.]unhappychoice:color-hash[.]kt:/, "", $2)) version = $2
            next
        }
        line == 3 && /^[[:blank:]]*[}][[:blank:]]*$/ { next }
        { invalid = 1 }
        END {
            number = "(0|[1-9][0-9]*)"
            release = "^" number "[.]" number "[.]" number "$"
            if (invalid || line != 3 || version !~ release) exit 1
            print version
        }
    ' || {
        printf "%s: checked example '%s': expected a dependencies block with exactly one implementation 'com.github.unhappychoice:color-hash.kt:MAJOR.MINOR.PATCH'\n" "$2" "$1" >&2
        return 1
    }
}

extract_source_revision() {
    extract_revision "s|^\[$1\]: https://github[.]com/unhappychoice/color-hash[.]kt/tree/||p"
}

extract_source_checkout() {
    extract_revision 's|^git checkout --detach \([0-9a-f]\{40\}\)$|\1|p'
}

extract_revision() {
    sed -n -e "s/$(printf '\r')\$//" -e "$1"
}
