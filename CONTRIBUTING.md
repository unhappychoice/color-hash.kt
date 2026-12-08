# Contributing

## Set up your environment

1. Fork and clone the repository, then create a branch from `master`.
2. Install JDK 21 to match CI and make it the Java version used by Gradle.
3. Install Android SDK Platform 35. Set `ANDROID_HOME` to your Android SDK directory or set `sdk.dir` in a local `local.properties` file.

Run commands from the repository root. The Gradle wrapper uses the version pinned in the repository.

## Run the checks

Run these commands in order and stop if any command fails.

```sh
./tests/jitpack-content-filter.sh
./gradlew spotlessCheck
./gradlew assembleDebugUnitTest :lib:assembleDebugAndroidTest :lib:assembleRelease
./gradlew :lib:lintDebug
./gradlew test :lib:verifyCoverage
sh tests/release-dependencies.sh
./gradlew :lib:jacoco
test -s lib/build/reports/jacoco/jacoco/jacoco.xml
for class in ColorHash HSL RGB; do
  grep -Fq "<class name=\"com/github/unhappychoice/colorhash/$class\"" lib/build/reports/jacoco/jacoco/jacoco.xml || exit 1
done
report=lib/build/reports/jacoco/jacoco/html/com.github.unhappychoice.colorhash/ColorHash.kt.html
grep -Eq 'class="(fc|pc|nc)( |")' "$report"
sh tests/coverage-execution-data.sh
```

These commands mirror [CI](.github/workflows/ci.yml). They verify the README's JitPack repository filter and source formatting, build the test artifacts and release AAR, run Android lint and unit tests, and verify coverage.

Run `./gradlew spotlessApply` to fix trailing whitespace and missing final newlines in Kotlin sources and Gradle scripts.

The release dependency check uses Python 3 to verify that the release POM and Gradle module metadata omit `kotlin-reflect` and that the POM and Gradle runtime variants retain `kotlin-stdlib`.

Android lint and Kotlin compilation treat warnings as errors. Open `lib/build/reports/lint-results-debug.html` to view lint findings and `lib/build/reports/jacoco/jacoco/html/index.html` to view the coverage report.

For changes to the API examples, run `sh tests/api-examples.sh` with `ANDROID_HOME` set and `kotlinc` on your path. The script compiles the Markdown snippets against their documented revisions and checks the hex output of the published-version and fixed RGB palette examples.

## Open a pull request

Follow the [Code of Conduct](CODE_OF_CONDUCT.md). Keep your changes focused and update the unit tests in `lib/src/test` when you change behavior.

Push your branch to your fork and open a pull request against `master`. Use a Conventional Commit title, such as `docs: clarify installation`, and describe the change and the checks you ran.
