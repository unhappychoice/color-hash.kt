#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

extract() {
    awk -v id=initials-avatar -f tests/extract-api-example.awk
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
    printf '%s\n' "$diagnostic" | grep -F "checked example 'initials-avatar': $1" > /dev/null
}

original=$(fixture 'Usage' 'For an initials avatar,' | extract)
edited=$(fixture 'Examples' 'For initials avatars,' | extract)
test "$original" = 'val initials = "AL"'
test "$edited" = "$original"

fixture 'Usage' 'For an initials avatar,' |
    sed '/^<!-- checked-example: initials-avatar -->$/d' | expect_failure 'missing marker'
{
    fixture 'Usage' 'For an initials avatar,'
    printf '\n<!-- checked-example: initials-avatar -->\n'
} | expect_failure 'duplicate marker'

printf '<!-- checked-example: initials-avatar -->\n<!-- checked-example: other -->\n```kotlin\nval other = 1\n```\n' |
    expect_failure 'missing, empty, or unclosed Kotlin fence'
