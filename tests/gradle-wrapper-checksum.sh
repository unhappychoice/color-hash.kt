#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.gradle-wrapper-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT

GRADLE_USER_HOME="$test_dir/valid-cache" ./gradlew --version

wrapper_dir="$test_dir/invalid-wrapper/gradle/wrapper"
mkdir -p "$wrapper_dir"
cp gradlew "$test_dir/invalid-wrapper/"
cp gradle/wrapper/gradle-wrapper.jar "$wrapper_dir/"
# Change the first checksum digit to a different valid hexadecimal digit.
sed -e 's/^distributionSha256Sum=0/distributionSha256Sum=x/' \
    -e 's/^distributionSha256Sum=[1-9a-f]/distributionSha256Sum=0/' \
    -e 's/^distributionSha256Sum=x/distributionSha256Sum=1/' \
    gradle/wrapper/gradle-wrapper.properties > "$wrapper_dir/gradle-wrapper.properties"

if GRADLE_USER_HOME="$test_dir/invalid-cache" "$test_dir/invalid-wrapper/gradlew" help > "$test_dir/invalid.log" 2>&1; then
    echo "Gradle unexpectedly accepted a mismatched distribution checksum." >&2
    exit 1
fi
cat "$test_dir/invalid.log"
grep -F 'Verification of Gradle distribution failed!' "$test_dir/invalid.log"
