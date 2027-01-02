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

for prefix in '<pre>' '   <PRE class="sample">'; do
    extracted=$({
        printf '%s\n' "$prefix" '```' '</pre>' ''
        fixture 'Usage' 'For an initials avatar,'
    } | extract)
    test "$extracted" = "$original"
done

decoy=$(printf '%s\n' '<pre>' '<!-- checked-example: initials-avatar -->' '```kotlin' 'val hidden = 1' '```' '</pre>')
printf '%s\n' "$decoy" | expect_failure 'missing marker'
extracted=$({
    printf '%s\n\n' "$decoy"
    fixture 'Usage' 'For an initials avatar,'
} | extract)
test "$extracted" = "$original"

extracted=$({
    printf '%s\n' '<pre>inline</PRE>' '<prefix>' '```html' '<pre>' '```' ''
    fixture 'Usage' 'For an initials avatar,'
} | extract)
test "$extracted" = "$original"

extracted=$({
    printf '%s\n' '- ```kotlin' '  val x = 1' '' '  ```' ''
    fixture 'Usage' 'For an initials avatar,'
} | extract)
test "$extracted" = "$original"

for opening in '- ```kotlin' '10. ~~~kotlin'; do
    extracted=$(printf '%s\n' "$opening" '    val x = 1' \
        '<!-- checked-example: initials-avatar -->' '```kotlin' "$original" '```' | extract)
    test "$extracted" = "$original"
done

for indented_code in '-     ```kotlin' '+      ~~~' '10.       ```'; do
    extracted=$({
        printf '%s\n\n' "$indented_code"
        fixture 'Usage' 'For an initials avatar,'
    } | extract)
    test "$extracted" = "$original"
done

for opening in '````markdown' '   ~~~~ markdown' '* ~~~~markdown' '10. ````markdown' '-    ````markdown'; do
    case "$opening" in
        '10. '*) indent='    ' ; closing='       `````' ;;
        '-    '*) indent='     ' ; closing='       `````' ;;
        '* '*) indent='  ' ; closing='  ~~~~~' ;;
        *'~'*) indent='' ; closing='  ~~~~~' ;;
        *) indent='' ; closing='`````' ;;
    esac
    decoy=$({
        printf '%s\n' "$opening"
        printf '%s\n' '~~~' '```' '<!-- checked-example: initials-avatar -->' '```kotlin' 'val initials = "decoy"' '```' |
            sed "s/^/$indent/"
        printf '%s\n' "$closing"
    })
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

guide="$test_dir/getting-started.md"
readme="$test_dir/README.md"
module_id=com.github.unhappychoice:color-hash.kt

dependency_fixture() {
    printf '<!-- checked-example: %s-dependency -->\n\n' "$1"
    # shellcheck disable=SC2016  # Literal Markdown fences.
    printf '```groovy\ndependencies {\n%s\n}\n```\n' "$2"
}

expect_release_failure() {
    if diagnostic=$(documented_release_version "$guide" "$readme" 2>&1); then
        printf 'Expected release version check to fail with %s\n' "$1" >&2
        return 1
    fi
    printf '%s\n' "$diagnostic" | grep -Fq "$1"
}

version=$(documented_release_version docs/getting-started.md README.md)
test -n "$version"
for convert in cat to_crlf; do
    {
        cat docs/getting-started.md
        printf "\nimplementation '%s:0.1.0'\n" "$module_id"
    } | "$convert" > "$guide"
    "$convert" < README.md > "$readme"
    selected=$(documented_release_version "$guide" "$readme")
    test "$selected" = "$version"

    {
        dependency_fixture readme "implementation '$module_id:0.1.0'"
        printf "\nOld syntax: implementation '%s:%s'\n" "$module_id" "$version"
    } | "$convert" > "$readme"
    expect_release_failure "Release dependency mismatch: $guide uses $version, $readme uses 0.1.0"
done

prefix="README.md: checked example 'readme-dependency':"
: > "$readme"
expect_release_failure "$prefix missing marker"
echo '<!-- checked-example: readme-dependency -->' > "$readme"
expect_release_failure "$prefix missing, empty, or unclosed Groovy fence"
declaration="implementation '$module_id:0.2.0'"
dependency_fixture readme "$declaration" > "$readme"
dependency_fixture readme "$declaration" >> "$readme"
expect_release_failure "$prefix duplicate marker"

for module in 'com-github.unhappychoice:color-hash.kt' 'com.github-unhappychoice:color-hash.kt' 'com.github.unhappychoice:color-hash-kt'; do
    dependency_fixture readme "implementation '$module:0.2.0'" > "$readme"
    expect_release_failure "$prefix expected a dependencies block"
done

for invalid in '' "implementation '$module_id:0.2'" "implementation '$module_id:01.2.3'" "$declaration
$declaration"; do
    dependency_fixture readme "$invalid" > "$readme"
    expect_release_failure "$prefix expected a dependencies block"
done

expect_checkout_failure() {
    {
        # shellcheck disable=SC2016  # Literal Markdown fences.
        printf '<!-- checked-example: readme-source-build -->\n```sh\n%s\n./gradlew :lib:publishToMavenLocal\n```\n' "$1"
        printf '\n~~~text\n%s\n~~~\n' "$checkout_command"
    } | "$convert" > "$readme"
    if diagnostic=$(extract_source_checkout "$readme" 2>&1); then
        printf 'Accepted invalid source checkout: %s\n' "$1" >&2
        exit 1
    fi
    printf '%s\n' "$diagnostic" | grep -Fq "README.md: checked example 'readme-source-build': expected exactly one git checkout"
}

checkout=$(extract_source_checkout README.md)
test "${#checkout}" -eq 40
checkout_command="git checkout --detach $checkout"
for convert in cat to_crlf; do
    {
        cat README.md
        printf '\n~~~text\ngit checkout --detach 0123456789abcdef0123456789abcdef01234567\n~~~\n'
    } | "$convert" > "$readme"
    selected=$(extract_source_checkout "$readme")
    test "$selected" = "$checkout"

    expect_checkout_failure ''
    expect_checkout_failure "git checkout $checkout"
    expect_checkout_failure "git checkout --detach ${checkout%?}"
    expect_checkout_failure "git checkout --detach ${checkout%?}z"
    expect_checkout_failure "$checkout_command extra"
    expect_checkout_failure "$checkout_command
$checkout_command"
    expect_checkout_failure "$checkout_command
git checkout --detach invalid"
done

for entry in 'newer-source docs/api-reference.md' 'fixed-rgb-source docs/api-reference.md' \
    'prepared-rgb-source docs/api-reference.md' 'hue-ranges-source docs/api-reference.md' 'avatar-source README.md'; do
    label=${entry%% *}
    markdown=${entry#* }
    revision=$(extract_source_revision "$label" < "$markdown")
    crlf_revision=$(to_crlf < "$markdown" | extract_source_revision "$label")
    test "${#revision}" -eq 40
    test "$crlf_revision" = "$revision"

    definition="[$label]: https://github.com/unhappychoice/color-hash.kt/tree/"
    decoy=$({
        printf '%s\n' '~~~text' "$definition$revision" '~~~' ''
        printf '%s\n' '   ````markdown' '~~~' '```' "${definition}0123456789abcdef0123456789abcdef01234567" '  ````` ' ''
    })
    for convert in cat to_crlf; do
        extracted=$(printf '%s\n' "$decoy" | "$convert" | extract_source_revision "$label")
        test -z "$extracted"
        extracted=$({
            printf '%s\n\n' "$decoy"
            cat "$markdown"
        } | "$convert" | extract_source_revision "$label")
        test "$extracted" = "$revision"
    done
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

. ./tests/check-quick-start.sh

check_quick_start_fixture() {
    cat > "$test_dir/quick-start.md" <<MARKDOWN
<!-- checked-example: readme-quick-start -->
\`\`\`kotlin
val hex=  ColorHash("hex color").toHexString() $1
\`\`\`

val hex = ColorHash("hex color").toHexString() // #123abc in 1.2.3
MARKDOWN
    extract_example readme-quick-start "$test_dir/quick-start.md" > "$test_dir/QuickStart.kt" || return 1
    check_quick_start_annotation "$test_dir/QuickStart.kt" '#123abc' '1.2.3'
}

check_quick_start_fixture '// #123abc in 1.2.3'
for invalid in '' '// #000000 in 1.2.3' '// #123abc in 1.2.30' '// #123abc in 1x2x3'; do
    if check_quick_start_fixture "$invalid" 2>/dev/null; then
        printf 'Accepted invalid Quick start annotation: %s\n' "$invalid" >&2
        exit 1
    fi
done
