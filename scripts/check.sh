#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

shellcheck --shell=sh --severity=style --enable=check-unassigned-uppercase,check-extra-masked-returns --external-sources scripts/*.sh tests/*.sh
ruby tests/ci-workflow.rb
ruby tests/ci-workflow-fixtures.rb
ruby tests/ci-action-pin-fixtures.rb
ruby tests/release-notes.rb
ruby tests/setup-android-sdk.rb
sh tests/setup-kotlin-compiler.sh
sh tests/ci-action-pins.sh
sh tests/release-dependency-scopes.sh
ruby tests/jitpack-jdk.rb
sh tests/color-swatch.sh
./tests/installation-repositories.sh
sh tests/api-example-extraction.sh
sh tests/readme-example-extraction.sh
sh tests/api-examples.sh
./gradlew spotlessCheck
./gradlew assembleDebugUnitTest :lib:assembleDebugAndroidTest :lib:assembleRelease
./gradlew :lib:lintDebug
./gradlew test :lib:verifyCoverage
sh tests/release-dependencies.sh
./gradlew :lib:jacoco
xml_report=lib/build/reports/jacoco/jacoco/jacoco.xml
test -s "$xml_report"
for class in ColorHash HSL RGB; do
  grep -Fq "<class name=\"com/github/unhappychoice/colorhash/$class\"" "$xml_report"
done
report=lib/build/reports/jacoco/jacoco/html/com.github.unhappychoice.colorhash/ColorHash.kt.html
grep -Eq 'class="(fc|pc|nc)( |")' "$report"
sh tests/coverage-execution-data.sh
