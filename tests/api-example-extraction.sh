#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. ./tests/extract-source-revision.sh

test_dir=$(mktemp -d "$PWD/.example-extraction-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
. ./tests/extract-example.sh

mkdir -p "$test_dir/scripts"
echo 'class CheckedExample { java.util.List items; }' > "$test_dir/scripts/CheckedExample.java"
compiler="$PWD/tests/extract-example.sh"
if (cd "$test_dir" && test_dir=. sh -e "$compiler") 2> "$test_dir/javac.log"; then
    echo 'Expected Java lint warnings to fail example extraction' >&2
    exit 1
fi
grep -Fq '[rawtypes]' "$test_dir/javac.log"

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
    # shellcheck disable=SC2016  # Literal Markdown fences.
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

# shellcheck disable=SC2016  # Literal Markdown fences.
preserved=$(printf '<!-- checked-example: initials-avatar -->\n```kotlin \t\n\tval initials = "AL" \t\n```\t \n' | extract)
test "$preserved" = "$(printf '\tval initials = "AL" \t')"

version=$(extract_release_version < docs/getting-started.md)
crlf_version=$(to_crlf < docs/getting-started.md | extract_release_version)
test -n "$version"
test "$crlf_version" = "$version"

for module in 'com-github.unhappychoice:color-hash.kt' 'com.github-unhappychoice:color-hash.kt' 'com.github.unhappychoice:color-hash-kt'; do
    extracted=$(printf "    implementation '%s:0.2.0'\n" "$module" | extract_release_version)
    test -z "$extracted"
done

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

for repository in 'github-com/unhappychoice/color-hash.kt' 'github.com/unhappychoice/color-hash-kt'; do
    extracted=$(printf '[avatar-source]: https://%s/tree/%s\n' "$repository" "$revision" | extract_source_revision avatar-source)
    test -z "$extracted"
done

fixture 'Usage' 'For an initials avatar,' |
    sed '/^<!-- checked-example: initials-avatar -->$/d' | expect_failure 'missing marker'
for convert in cat to_crlf; do
    {
        fixture 'Usage' 'For an initials avatar,'
        printf '\n<!-- checked-example: initials-avatar -->\n'
    } | "$convert" | expect_failure 'duplicate marker'

    # shellcheck disable=SC2016  # Literal Markdown fences.
    for body in '' '```java\nval other = 1\n```' '```kotlin\n \t\n```'; do
        printf '<!-- checked-example: initials-avatar -->\n%b\n' "$body" |
            "$convert" | expect_failure 'missing, empty, or unclosed Kotlin fence'
    done
    # shellcheck disable=SC2016  # Literal Markdown fences.
    printf '<!-- checked-example: initials-avatar -->\n<!-- checked-example: other -->\n```kotlin\nval other = 1\n```\n' |
        "$convert" | expect_failure 'missing, empty, or unclosed Kotlin fence'
    printf '<!-- checked-example: initials-avatar -->\n```kotlin \t\nval initials = "AL"\n' |
        "$convert" | expect_failure 'missing, empty, or unclosed Kotlin fence'
done

. ./tests/check-fixed-rgb.sh

check_palette_fixture() {
    {
        # shellcheck disable=SC2016  # Literal Markdown fences.
        printf '<!-- checked-example: fixed-rgb-palette -->\n```kotlin\n%s\n%s\n```\n' "$1" "$2"
        printf '%s\n' "${3:-The selected swatch depends on the revision.}"
    } | to_crlf > "$test_dir/palette.md"
    extract_example fixed-rgb-palette "$test_dir/palette.md" > "$test_dir/palette.kt" || return 1
    check_fixed_rgb_outputs "$test_dir/palette.kt" '#123abc' '#456def'
}

expect_palette_failure() {
    if check_palette_fixture "$1" "$2" 2>/dev/null; then
        printf 'Accepted invalid fixed RGB expectations: %s and %s\n' "$1" "$2" >&2
        exit 1
    fi
}

pinned='val hex = swatch.toHex() // #123abc'
current='// Current source: #456def'
check_palette_fixture "$pinned" "$current"
check_palette_fixture "$pinned" "$current" 'The hash changed, so
the same input now selects another swatch!'

expect_palette_failure 'val hex = swatch.toHex()' "$current"
expect_palette_failure "$pinned" ''
expect_palette_failure "$pinned
$pinned" "$current"
expect_palette_failure "$pinned" "$current
$current"
for invalid in '#000000' '' '#123abc0' '#zzzzzz' '123abc'; do
    expect_palette_failure "val hex = swatch.toHex() // $invalid" "$current"
    expect_palette_failure "$pinned" "// Current source: $invalid"
done
