#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
fixture_dir=$(mktemp -d "$PWD/.release-dependency-test.XXXXXX")
trap 'rm -rf "$fixture_dir"' EXIT
export EXPECTED_RELEASE_VERSION=1.2.3

cat > "$fixture_dir/module.json" <<'JSON'
{
    "component": {"version": "1.2.3"},
    "variants": [{
        "attributes": {"org.gradle.usage": "java-runtime"},
        "dependencies": [{"group": "org.jetbrains.kotlin", "module": "kotlin-stdlib"}]
    }]
}
JSON

write_pom() {
    cat > "$fixture_dir/pom-default.xml" <<POM
<project xmlns="http://maven.apache.org/POM/4.0.0">
    <version>1.2.3</version>
    <dependencies>
        <dependency>
            <groupId>org.jetbrains.kotlin</groupId>
            <artifactId>kotlin-stdlib</artifactId>
            $1
        </dependency>
    </dependencies>
</project>
POM
}

for scope in '' '<scope>compile</scope>' '<scope>runtime</scope>'; do
    write_pom "$scope"
    python3 tests/check-release-dependencies.py "$fixture_dir"
done

for scope in test provided; do
    write_pom "<scope>$scope</scope>"
    if output=$(python3 tests/check-release-dependencies.py "$fixture_dir" 2>&1); then
        echo "Checker accepted kotlin-stdlib with $scope scope" >&2
        exit 1
    fi
    if [ "$output" != "POM is missing kotlin-stdlib with compile or runtime scope" ]; then
        echo "Unexpected failure for $scope scope: $output" >&2
        exit 1
    fi
done
