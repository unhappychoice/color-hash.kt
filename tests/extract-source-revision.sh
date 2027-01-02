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
    # shellcheck disable=SC2016  # Literal Markdown fences.
    awk -v label="$1" '
        BEGIN { prefix = "[" label "]: https://github.com/unhappychoice/color-hash.kt/tree/" }
        {
            sub(/\r$/, "")
            line = $0
            sub(/^ ? ? ?/, "", line)
        }
        fence != "" {
            if (index(line, fence) == 1 && line ~ /^(`+|~+)[[:blank:]]*$/) fence = ""
            next
        }
        match(line, /^(```+|~~~+)/) {
            if (line ~ /^~/ || index(substr(line, RLENGTH + 1), "`") == 0) {
                fence = substr(line, 1, RLENGTH)
            }
            next
        }
        index($0, prefix) == 1 { print substr($0, length(prefix) + 1) }
    '
}

extract_source_checkout() {
    snippet=$(extract_example readme-source-build "$1" sh) || return 1
    printf '%s\n' "$snippet" | awk '
        $1 == "git" && $2 == "checkout" {
            count++
            if (NF == 4 && $3 == "--detach" && length($4) == 40 && $4 ~ /^[0-9a-f]+$/) revision = $4
        }
        END {
            if (count != 1 || revision == "") exit 1
            print revision
        }
    ' || {
        printf "%s: checked example 'readme-source-build': expected exactly one git checkout --detach with a full commit SHA\n" "$1" >&2
        return 1
    }
}
