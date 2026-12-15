#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
export README_EXAMPLE_TEST_DIR
README_EXAMPLE_TEST_DIR=$(mktemp -d "$PWD/.readme-example-test.XXXXXX")
trap 'rm -rf "$README_EXAMPLE_TEST_DIR"' EXIT

fixture="$README_EXAMPLE_TEST_DIR/README.md"
source="$README_EXAMPLE_TEST_DIR/generated/ReadmeExample.kt"
marker='<!-- checked-example: readme-usage -->'

cat > "$README_EXAMPLE_TEST_DIR/fixture.gradle" <<'GRADLE'
gradle.projectsEvaluated {
    gradle.rootProject.project(':lib').tasks.named('generateReadmeExample') {
        def fixtureDir = new File(System.getenv('README_EXAMPLE_TEST_DIR'))
        readme.set(new File(fixtureDir, 'README.md'))
        outputDirectory.set(new File(fixtureDir, 'generated'))
    }
}
GRADLE

generate() {
    ./gradlew -I "$README_EXAMPLE_TEST_DIR/fixture.gradle" :lib:generateReadmeExample
}

expect_failure() {
    if generate > "$README_EXAMPLE_TEST_DIR/error.log" 2>&1; then
        printf 'Expected generation to fail with %s\n' "$1" >&2
        return 1
    fi
    if ! grep -F "checked example 'readme-usage': $1" "$README_EXAMPLE_TEST_DIR/error.log"; then
        cat "$README_EXAMPLE_TEST_DIR/error.log" >&2
        return 1
    fi
}

cat > "$fixture" <<'MARKDOWN'
<!-- checked-example: other -->
```kotlin
val preview = 1
```

<!-- checked-example: readme-usage -->
```kotlin
val usage = 2
```
MARKDOWN
generate
printf 'package com.github.unhappychoice.example\n\nval usage = 2\n' |
    cmp - "$source"

printf '\n%s\n' "$marker" >> "$fixture"
expect_failure 'duplicate marker'
