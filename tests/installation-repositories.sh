#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.installation-repositories-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
. ./tests/extract-example.sh

publish_fixture() {
    repository=$1 fixture_group=$2 artifact=$3 version=$4
    group_path=$(printf '%s' "$fixture_group" | tr . /)
    module_dir="$test_dir/$repository/$group_path/$artifact/$version"
    mkdir -p "$module_dir"
    cat > "$module_dir/$artifact-$version.pom" <<POM
<project>
    <modelVersion>4.0.0</modelVersion>
    <groupId>$fixture_group</groupId>
    <artifactId>$artifact</artifactId>
    <version>$version</version>
    <packaging>aar</packaging>
</project>
POM
    printf '%s\n' "$repository" > "$module_dir/$artifact-$version.aar"
}

repository_settings() {
    extract_example "$1" "$2" groovy > "$test_dir/example.gradle" || return 1
    # Model the app's existing repositories with files so resolution stays offline.
    awk -v existing="maven { url = uri('../existing') }" '
        /^[[:blank:]]*repositories[[:blank:]]*[{][[:blank:]]*$/ {
            print
            indent = substr($0, 1, index($0, "repositories") - 1)
            print indent indent existing
            injected++
            next
        }
        /^[[:blank:]]*(google|mavenCentral)[(][)][[:blank:]]*$/ { next }
        { sub(/https:\/\/jitpack[.]io/, "../designated"); print }
        END { exit injected != 1 }
    ' "$test_dir/example.gradle" || {
        printf "%s: checked example '%s': expected to inject ../existing into exactly one repositories block\n" "$2" "$1" >&2
        return 1
    }
}

verify_installation() {
    project=$1 document=$2 module=$3
    mkdir -p "$test_dir/$project"
    cp "$test_dir/build.gradle" "$test_dir/$project/build.gradle"

    settings="$test_dir/$project/settings.gradle"
    awk '{ sub(/\r$/, ""); print }' "$document" > "$test_dir/lf.md"
    awk '{ printf "%s\r\n", $0 }' "$test_dir/lf.md" > "$test_dir/crlf.md"
    repository_settings "$project" "$test_dir/lf.md" > "$settings"
    repository_settings "$project" "$test_dir/crlf.md" > "$test_dir/crlf.gradle"
    cmp "$settings" "$test_dir/crlf.gradle"
    echo "rootProject.name = '$project'" >> "$settings"

    ./gradlew --offline --no-daemon --warning-mode fail -p "$test_dir/$project" \
        "-Dmaven.repo.local=$test_dir/designated" "-PcolorHashModule=$module" verifyRepository
}

expect_failure() {
    cat > "$test_dir/fixture.md"
    if diagnostic=$(repository_settings sample "$test_dir/fixture.md" 2>&1); then
        printf 'Expected repository settings extraction to fail with %s\n' "$1" >&2
        return 1
    fi
    printf '%s\n' "$diagnostic" | grep -F "fixture.md: checked example 'sample': $1" > /dev/null
}

marker='<!-- checked-example: sample -->'
decoy=$(printf '%s\n' '```groovy' 'dependencies {}' '```')
for indent in '  ' '    ' "$(printf '\t')"; do
    example=$(printf '%s\n' "$marker" '```groovy' 'dependencyResolutionManagement {' \
        "${indent}repositories {" "${indent}${indent}google()" "${indent}${indent}mavenCentral()" \
        "${indent}}" '}' '```')
    printf '%s\n' '## Installation' "$example" "$decoy" > "$test_dir/original.md"
    printf '%s\n' "$decoy" '## Install the library' '### JitPack' "$example" > "$test_dir/edited.md"
    repository_settings sample "$test_dir/original.md" > "$test_dir/original.gradle"
    repository_settings sample "$test_dir/edited.md" > "$test_dir/edited.gradle"
    printf '%s\n' 'dependencyResolutionManagement {' "${indent}repositories {" \
        "${indent}${indent}maven { url = uri('../existing') }" "${indent}}" '}' | cmp - "$test_dir/original.gradle"
    cmp "$test_dir/original.gradle" "$test_dir/edited.gradle"
done

printf '%s\n' "$marker" '```groovy' 'dependencyResolutionManagement {}' '```' |
    expect_failure 'expected to inject ../existing into exactly one repositories block'
printf '%s\n' "$decoy" | expect_failure 'missing marker'
printf '%s\n' "$example" "$example" | expect_failure 'duplicate marker'
# shellcheck disable=SC2016  # Literal Markdown fences.
for body in '' '```kotlin\nrepositories {}\n```' '```groovy\n \t\n```' '```groovy\nrepositories {}'; do
    printf '%s\n%b\n' "$marker" "$body" | expect_failure 'missing, empty, or unclosed Groovy fence'
done

group=com.github.unhappychoice
for module in color-hash.kt color-hash; do
    publish_fixture existing "$group" "$module" 1.0
    publish_fixture designated "$group" "$module" 1.0
    publish_fixture existing "$group" "$module" 2.0
    publish_fixture existing com.example "$module" 1.0
done
publish_fixture existing "$group" unrelated 1.0
publish_fixture designated "$group" designated-only 1.0

cat > "$test_dir/build.gradle" <<'GRADLE'
def module = providers.gradleProperty('colorHashModule').get()

configurations {
    colorHash
    missingVersion
    unrelated
    designatedOnly
}

dependencies {
    colorHash "com.github.unhappychoice:${module}:1.0"
    missingVersion "com.github.unhappychoice:${module}:2.0"
    unrelated 'com.github.unhappychoice:unrelated:1.0'
    unrelated "com.example:${module}:1.0"
    designatedOnly 'com.github.unhappychoice:designated-only:1.0'
}

tasks.register('verifyRepository') {
    doLast {
        assert configurations.colorHash.singleFile.text.trim() == 'designated'
        assert configurations.unrelated.files.size() == 2
        assert configurations.unrelated.files.every { it.text.trim() == 'existing' }

        [configurations.missingVersion, configurations.designatedOnly].each { configuration ->
            def dependency = configuration.incoming.resolutionResult.root.dependencies
            assert dependency.size() == 1
            assert dependency.first() instanceof UnresolvedDependencyResult
        }
    }
}
GRADLE

verify_installation readme-jitpack README.md color-hash.kt
verify_installation getting-started-jitpack docs/getting-started.md color-hash.kt
verify_installation readme-maven-local README.md color-hash
