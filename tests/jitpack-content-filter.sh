#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.jitpack-filter-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT

# Exercise the README snippet with an empty first repository and a local JitPack stand-in.
# Preserve both the backslash and newline required by sed's portable append syntax.
sed -n '/^dependencyResolutionManagement {/,/^}/p' README.md |
    sed -e "/^    repositories {/a\\
        maven { url = uri('empty') }" \
        -e 's|https://jitpack.io|jitpack|' > "$test_dir/settings.gradle"
echo "rootProject.name = 'jitpack-filter-test'" >> "$test_dir/settings.gradle"

mkdir -p "$test_dir/empty"
for module in color-hash.kt color-hashXkt unrelated; do
    module_dir="$test_dir/jitpack/com/github/unhappychoice/$module/0.2.0"
    mkdir -p "$module_dir"
    cat > "$module_dir/$module-0.2.0.pom" <<POM
<project>
    <modelVersion>4.0.0</modelVersion>
    <groupId>com.github.unhappychoice</groupId>
    <artifactId>$module</artifactId>
    <version>0.2.0</version>
    <packaging>aar</packaging>
</project>
POM
    touch "$module_dir/$module-0.2.0.aar"
done

cat > "$test_dir/build.gradle" <<'GRADLE'
configurations {
    colorHash
    similarName
    unrelated
}

dependencies {
    colorHash 'com.github.unhappychoice:color-hash.kt:0.2.0'
    similarName 'com.github.unhappychoice:color-hashXkt:0.2.0'
    unrelated 'com.github.unhappychoice:unrelated:0.2.0'
}

tasks.register('verifyJitPackFilter') {
    doLast {
        assert configurations.colorHash.singleFile.name == 'color-hash.kt-0.2.0.aar'
        [configurations.similarName, configurations.unrelated].each { configuration ->
            def excluded = configuration.incoming.resolutionResult.root.dependencies
            assert excluded.size() == 1
            assert excluded.first() instanceof UnresolvedDependencyResult
        }
    }
}
GRADLE

./gradlew --no-daemon --warning-mode fail -p "$test_dir" verifyJitPackFilter
