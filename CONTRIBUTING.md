# Contributing

## Set up your environment

1. Fork and clone the repository, then create a branch from `master`.
2. Install JDK 21 to match CI and make it the Java version used by Gradle.
3. Install Android SDK Platform 35 and set `ANDROID_HOME` to your Android SDK directory.
4. Install Kotlin compiler 2.4.21 and put `kotlinc` on your path. The versioned documentation check needs the release tags and history for the revisions cited in the docs. If you cloned with `--depth`, run `git fetch --unshallow --tags`.

Run commands from the repository root. The Gradle wrapper uses the version pinned in the repository.

## Run the checks

Run these commands in order and stop if any command fails.

```sh
ruby tests/ci-workflow.rb
./tests/jitpack-content-filter.sh
sh tests/api-examples.sh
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

These commands mirror the checks in [CI](.github/workflows/ci.yml). The first command uses Ruby to verify that the local commands match the CI test job and that Codecov's OIDC permission is confined to the upload job. The remaining commands verify the README's JitPack repository filter and source formatting, build the test artifacts and release AAR, run Android lint and unit tests, and verify coverage.

Pull requests and pushes to `master` run the same build, lint, test, and coverage checks. On a successful push to `master`, CI passes the JaCoCo XML report to a separate job that downloads the artifact and uploads it to Codecov using OIDC.

Run `./gradlew spotlessApply` to fix trailing whitespace and missing final newlines in Kotlin sources and Gradle scripts.

The release dependency check uses Python 3 to verify that the release POM and Gradle module metadata omit `kotlin-reflect` and that the POM and Gradle runtime variants retain `kotlin-stdlib`.

Android lint and Kotlin compilation treat warnings as errors. Open `lib/build/reports/lint-results-debug.html` to view lint findings and `lib/build/reports/jacoco/jacoco/html/index.html` to view the coverage report.

The versioned documentation example check runs on pull requests and pushes to `master`. The script compiles the Getting started and API reference snippets against their documented revisions and checks the published version's hex output.

## Open a pull request

Follow the [Code of Conduct](CODE_OF_CONDUCT.md). Keep your changes focused and update the unit tests in `lib/src/test` when you change behavior.

Push your branch to your fork and open a pull request against `master`. Use a Conventional Commit title, such as `docs: clarify installation`, and describe the change and the checks you ran.
