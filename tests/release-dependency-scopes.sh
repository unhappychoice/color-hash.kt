#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
fixture_dir=$(mktemp -d "$PWD/.release-dependency-test.XXXXXX")
trap 'rm -rf "$fixture_dir"' EXIT
export EXPECTED_RELEASE_VERSION=0.10.0

stdlib='{"group": "org.jetbrains.kotlin", "module": "kotlin-stdlib"}'

selected_stdlib() {
    cat <<JSON
{
    "group": "org.jetbrains.kotlin",
    "module": "kotlin-stdlib",
    "thirdPartyCompatibility": {
        "artifactSelector": {"name": "kotlin-stdlib", "type": "jar", $1}
    }
}
JSON
}

write_module() {
    cat > "$fixture_dir/module.json" <<JSON
{
    "component": {"version": "$EXPECTED_RELEASE_VERSION"},
    "variants": [{
        "name": "first",
        "attributes": {"org.gradle.usage": "$1"},
        "dependencies": [$2]
    }, {
        "name": "second",
        "attributes": {"org.gradle.usage": "$1"},
        "dependencies": [$3]
    }, {
        "name": "sources",
        "attributes": {
            "org.gradle.usage": "${4:-java-runtime}",
            "org.gradle.category": "documentation"
        }
    }]
}
JSON
}

write_pom() {
    cat > "$fixture_dir/pom-default.xml" <<POM
<project xmlns="http://maven.apache.org/POM/4.0.0">
    <version>$EXPECTED_RELEASE_VERSION</version>
    <dependencies>
        <dependency>
            <groupId>${3:-org.jetbrains.kotlin}</groupId>
            <artifactId>${2:-kotlin-stdlib}</artifactId>
            $1
        </dependency>
    </dependencies>
</project>
POM
}

expect_failure() {
    if output=$(python3 tests/check-release-dependencies.py "$fixture_dir" 2>&1); then
        echo "Checker succeeded but expected: $1" >&2
        exit 1
    fi
    if [ "$output" != "$1" ]; then
        echo "Expected: $1" >&2
        echo "Actual: $output" >&2
        exit 1
    fi
}

write_module java-runtime "$stdlib" "$stdlib"
for scope in '' '<scope>compile</scope>' '<scope>runtime</scope>'; do
    for optional in '' '<optional>false</optional>'; do
        write_pom "$scope$optional"
        python3 tests/check-release-dependencies.py "$fixture_dir"
    done
    write_pom "$scope<type>jar</type>"
    python3 tests/check-release-dependencies.py "$fixture_dir"
    write_pom "$scope<optional>true</optional>"
    expect_failure "POM is missing non-optional kotlin-stdlib with compile or runtime scope"
done

for artifact in '<classifier>sources</classifier>' '<classifier>javadoc</classifier>' '<type>pom</type>'; do
    write_pom "$artifact"
    expect_failure "POM is missing non-optional kotlin-stdlib with compile or runtime scope"
done

for scope in test provided; do
    write_pom "<scope>$scope</scope>"
    expect_failure "POM is missing non-optional kotlin-stdlib with compile or runtime scope"
done

write_pom '<optional>true</optional>' kotlin-reflect
expect_failure "POM declares kotlin-reflect"

write_pom '' kotlin-reflect ' org.jetbrains.kotlin '
expect_failure "POM declares kotlin-reflect"
write_pom '' '
    kotlin-reflect
'
expect_failure "POM declares kotlin-reflect"
write_pom '<scope>runtime</scope>' ' kotlin-stdlib ' ' org.jetbrains.kotlin '
python3 tests/check-release-dependencies.py "$fixture_dir"

write_pom ''
write_module java-runtime '' "$stdlib"
expect_failure "Gradle runtime variant 'first' is missing kotlin-stdlib"
write_module java-runtime "$stdlib" ''
expect_failure "Gradle runtime variant 'second' is missing kotlin-stdlib"

selected_dependency=$(selected_stdlib '"extension": "jar"')
write_module java-runtime "$stdlib" "$selected_dependency"
python3 tests/check-release-dependencies.py "$fixture_dir"
for selector in '"extension": "jar", "classifier": "sources"' \
                '"extension": "jar", "classifier": "javadoc"' \
                '"extension": "pom"'; do
    selected_dependency=$(selected_stdlib "$selector")
    write_module java-runtime "$stdlib" "$selected_dependency"
    expect_failure "Gradle runtime variant 'second' is missing kotlin-stdlib"
done

write_module java-api "$stdlib" "$stdlib"
expect_failure "Gradle module metadata has no non-documentation java-runtime variants"
write_module java-api "$stdlib" "$stdlib" java-api
expect_failure "Gradle module metadata has no non-documentation java-runtime variants"

for EXPECTED_RELEASE_VERSION in 01.2.3 1.02.3 1.2.03; do
    write_pom ''
    write_module java-runtime "$stdlib" "$stdlib"
    expect_failure "Invalid release tag '$EXPECTED_RELEASE_VERSION': expected MAJOR.MINOR.PATCH without leading zeros"
done

EXPECTED_RELEASE_VERSION=0.10.1-SNAPSHOT
write_pom ''
write_module java-runtime "$stdlib" "$stdlib"
EXPECTED_RELEASE_VERSION=''
python3 tests/check-release-dependencies.py "$fixture_dir"

EXPECTED_RELEASE_VERSION=0.10.0
write_pom ''
expect_failure "Gradle module metadata version '0.10.1-SNAPSHOT' does not match tag '0.10.0'"
unset EXPECTED_RELEASE_VERSION
expect_failure "Gradle module metadata version '0.10.1-SNAPSHOT' does not match POM version '0.10.0'"
