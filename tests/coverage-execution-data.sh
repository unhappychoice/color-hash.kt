#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
mkdir -p .gradle
coverage_workspace=$(mktemp -d "$PWD/.gradle/coverage-test.XXXXXX")
trap 'rm -rf "$coverage_workspace"' EXIT
export COVERAGE_TEST_BUILD_DIR="$coverage_workspace/build"

cat > "$coverage_workspace/relocate.gradle" <<'GRADLE'
gradle.beforeProject { project ->
    if (project.path == ':lib') {
        project.layout.buildDirectory.set(new File(System.getenv('COVERAGE_TEST_BUILD_DIR')))
    }
}
GRADLE

coverage_gradle() {
    ./gradlew -I "$coverage_workspace/relocate.gradle" "$@"
}

execution_data="$COVERAGE_TEST_BUILD_DIR/jacoco/testDebugUnitTest.exec"
report="$COVERAGE_TEST_BUILD_DIR/reports/jacoco/jacoco/jacoco.xml"

coverage_gradle :lib:verifyCoverage
test -s "$execution_data"
test ! -e "$report"

# Running only RGBTest leaves most production lines uncovered.
if coverage_gradle :lib:testDebugUnitTest --tests '*RGBTest*' :lib:verifyCoverage > "$coverage_workspace/gate.log" 2>&1; then
    echo "Expected verifyCoverage to fail with partial line coverage." >&2
    exit 1
fi
if ! grep -E 'Rule violated for bundle .+: lines covered ratio is .+, but expected minimum is ' "$coverage_workspace/gate.log"; then
    cat "$coverage_workspace/gate.log" >&2
    exit 1
fi
test ! -e "$report"

# The report must also be able to produce its own execution data.
rm "$execution_data"
coverage_gradle :lib:jacoco
test -s "$execution_data"
test -s "$report"
