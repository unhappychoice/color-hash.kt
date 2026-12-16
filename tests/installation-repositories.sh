#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.installation-repositories-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT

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
    # Model the app's existing repositories with files so resolution stays offline.
    sed -n -e "s/$(printf '\r')\$//" -e "/^$1$/,/^##/p" |
        sed -n '/^dependencyResolutionManagement {/,/^}/p' |
        sed -e "/^    repositories {/a\\
        maven { url = uri('../existing') }" \
            -e '/^        google()$/d' \
            -e '/^        mavenCentral()$/d' \
            -e 's|https://jitpack.io|../designated|'
}

verify_installation() {
    project=$1 document=$2 section=$3 module=$4
    mkdir -p "$test_dir/$project"
    cp "$test_dir/build.gradle" "$test_dir/$project/build.gradle"

    settings="$test_dir/$project/settings.gradle"
    awk '{ sub(/\r$/, ""); print }' "$document" > "$test_dir/lf.md"
    awk '{ printf "%s\r\n", $0 }' "$test_dir/lf.md" > "$test_dir/crlf.md"
    repository_settings "$section" < "$test_dir/lf.md" > "$settings"
    repository_settings "$section" < "$test_dir/crlf.md" > "$test_dir/crlf.gradle"
    cmp "$settings" "$test_dir/crlf.gradle"
    echo "rootProject.name = '$project'" >> "$settings"

    ./gradlew --offline --no-daemon --warning-mode fail -p "$test_dir/$project" \
        "-Dmaven.repo.local=$test_dir/designated" "-PcolorHashModule=$module" verifyRepository
}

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

verify_installation readme-jitpack README.md '## Installation' color-hash.kt
verify_installation getting-started-jitpack docs/getting-started.md '## Install from JitPack' color-hash.kt
verify_installation readme-maven-local README.md '### Build from source' color-hash
