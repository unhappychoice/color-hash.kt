#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. ./tests/extract-source-revision.sh

test_dir=$(mktemp -d "$PWD/.example-extraction-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
. ./tests/extract-example.sh

extract() {
    cat > "$test_dir/fixture.md"
    extract_example initials-avatar "$test_dir/fixture.md"
}

to_crlf() {
    awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }'
}

fixture() {
    printf '# %s\n\n%s\n\n' "$1" "$2"
    cat <<'MARKDOWN'
<!-- checked-example: initials-avatar -->

```kotlin
val initials = "AL"
```

<!-- checked-example: other -->

```kotlin
val initials = "JS"
```
MARKDOWN
}

expect_failure() {
    if diagnostic=$(extract 2>&1); then
        printf 'Expected initials-avatar extraction to fail with %s\n' "$1" >&2
        return 1
    fi
    printf '%s\n' "$diagnostic" | grep -F "fixture.md: checked example 'initials-avatar': $1" > /dev/null
}

original=$(fixture 'Usage' 'For an initials avatar,' | extract)
edited=$(fixture 'Examples' 'For initials avatars,' | extract)
crlf=$(fixture 'Usage' 'For an initials avatar,' | to_crlf | extract)
test "$original" = 'val initials = "AL"'
test "$edited" = "$original"
test "$crlf" = "$original"

for opening in '````markdown' '   ~~~~ markdown'; do
    case "$opening" in
        *'~'*) closing='  ~~~~~' ;;
        *) closing='`````' ;;
    esac
    decoy=$(printf '%s\n~~~\n```\n<!-- checked-example: initials-avatar -->\n```kotlin\nval initials = "decoy"\n```\n%s\n' "$opening" "$closing")
    for convert in cat to_crlf; do
        printf '%s\n' "$decoy" | "$convert" | expect_failure 'missing marker'
        extracted=$({
            printf '%s\n\n' "$decoy"
            fixture 'Usage' 'For an initials avatar,'
        } | "$convert" | extract)
        test "$extracted" = "$original"
    done
done

for suffix in ' ' "$(printf '\t')"; do
    for fence in '```kotlin' '```'; do
        extracted=$(fixture 'Usage' 'For an initials avatar,' |
            awk -v fence="$fence" -v suffix="$suffix" '
                !changed && $0 == fence {
                    $0 = $0 suffix
                    changed = 1
                }
                { print }
            ' |
            extract)
        test "$extracted" = "$original"
    done
done

preserved=$(printf '<!-- checked-example: initials-avatar -->\n```kotlin \t\n\tval initials = "AL" \t\n```\t \n' | extract)
test "$preserved" = "$(printf '\tval initials = "AL" \t')"

version=$(extract_release_version < docs/getting-started.md)
crlf_version=$(to_crlf < docs/getting-started.md | extract_release_version)
test -n "$version"
test "$crlf_version" = "$version"

checkout=$(extract_source_checkout < README.md)
crlf_checkout=$(to_crlf < README.md | extract_source_checkout)
test "${#checkout}" -eq 40
test "$crlf_checkout" = "$checkout"

for entry in 'newer-source docs/api-reference.md' 'fixed-rgb-source docs/api-reference.md' 'avatar-source README.md'; do
    label=${entry%% *}
    markdown=${entry#* }
    revision=$(extract_source_revision "$label" < "$markdown")
    crlf_revision=$(to_crlf < "$markdown" | extract_source_revision "$label")
    test -n "$revision"
    test "$crlf_revision" = "$revision"
done

fixture 'Usage' 'For an initials avatar,' |
    sed '/^<!-- checked-example: initials-avatar -->$/d' | expect_failure 'missing marker'
for convert in cat to_crlf; do
    {
        fixture 'Usage' 'For an initials avatar,'
        printf '\n<!-- checked-example: initials-avatar -->\n'
    } | "$convert" | expect_failure 'duplicate marker'

    for body in '' '```java\nval other = 1\n```' '```kotlin\n \t\n```'; do
        printf '<!-- checked-example: initials-avatar -->\n%b\n' "$body" |
            "$convert" | expect_failure 'missing, empty, or unclosed Kotlin fence'
    done
    printf '<!-- checked-example: initials-avatar -->\n<!-- checked-example: other -->\n```kotlin\nval other = 1\n```\n' |
        "$convert" | expect_failure 'missing, empty, or unclosed Kotlin fence'
    printf '<!-- checked-example: initials-avatar -->\n```kotlin \t\nval initials = "AL"\n' |
        "$convert" | expect_failure 'missing, empty, or unclosed Kotlin fence'
done

. ./tests/check-fixed-rgb.sh

check_palette_fixture() {
    printf 'val hex = swatch.toHex() // %s\n' "$1" > "$test_dir/palette.kt"
    printf 'The current source uses a different hash, so the same ASCII ID and ordered palette select `%s`.\r\n' \
        "$2" > "$test_dir/palette.md"
    check_fixed_rgb_outputs "$test_dir/palette.kt" "$test_dir/palette.md" '#123abc' '#456def'
}

check_palette_fixture '#123abc' '#456def'
for invalid in '#000000' '' '#123abc0' '#zzzzzz' '123abc'; do
    if check_palette_fixture "$invalid" '#456def' 2>/dev/null; then
        printf 'Accepted invalid pinned fixed RGB value: %s\n' "$invalid" >&2
        exit 1
    fi
    if check_palette_fixture '#123abc' "$invalid" 2>/dev/null; then
        printf 'Accepted invalid current fixed RGB value: %s\n' "$invalid" >&2
        exit 1
    fi
done
