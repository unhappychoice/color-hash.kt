#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.maven-local-filter-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT

sed -n '/^### Build from source$/,/^## Quick start$/p' README.md |
    sed -n '/^dependencyResolutionManagement {/,/^}/p' > "$test_dir/settings.gradle"
echo "rootProject.name = 'maven-local-filter-test'" >> "$test_dir/settings.gradle"

for coordinates in com.github.unhappychoice:color-hash com.github.unhappychoice:unrelated com.example:color-hash; do
    group=${coordinates%:*}
    module=${coordinates#*:}
    group_path=$(printf '%s' "$group" | tr . /)
    module_dir="$test_dir/maven-local/$group_path/$module/1.0"
    mkdir -p "$module_dir"
    cat > "$module_dir/$module-1.0.pom" <<POM
<project>
    <modelVersion>4.0.0</modelVersion>
    <groupId>$group</groupId>
    <artifactId>$module</artifactId>
    <version>1.0</version>
    <packaging>aar</packaging>
</project>
POM
    touch "$module_dir/$module-1.0.aar"
done

cat > "$test_dir/build.gradle" <<'GRADLE'
configurations {
    colorHash
    unrelated
}

dependencies {
    colorHash 'com.github.unhappychoice:color-hash:1.0'
    unrelated 'com.github.unhappychoice:unrelated:1.0'
    unrelated 'com.example:color-hash:1.0'
}

tasks.register('verifyMavenLocalFilter') {
    doLast {
        assert configurations.colorHash.singleFile.name == 'color-hash-1.0.aar'
        def excluded = configurations.unrelated.incoming.resolutionResult.root.dependencies
        assert excluded.size() == 2
        assert excluded.every { it instanceof UnresolvedDependencyResult }
    }
}
GRADLE

./gradlew --no-daemon --warning-mode fail -p "$test_dir" \
    "-Dmaven.repo.local=$test_dir/maven-local" verifyMavenLocalFilter
