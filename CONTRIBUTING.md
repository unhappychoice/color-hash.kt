# Contributing

## Set up your environment

1. Fork and clone the repository, then create a branch from `master`.
2. Install JDK 27 to match CI and make it the Java version used by Gradle.
3. Set `ANDROID_HOME` to your Android SDK directory and run `sh scripts/setup-android-sdk.sh` to install the SDK platform and Build-Tools declared in [gradle/android-sdk.properties](gradle/android-sdk.properties). The script uses the SDK command-line tools installed under `cmdline-tools/latest`.
4. Install the Kotlin compiler version specified by `KOTLIN_COMPILER_VERSION` in [CI](.github/workflows/ci.yml) and put `kotlinc` on your path. The versioned documentation check needs the release tags and history for the revisions cited in the docs. If you cloned with `--depth`, run `git fetch --unshallow --tags`.
5. Install Ruby with `YAML.safe_load_file` support and put `ruby` on your path for the CI workflow check.
6. Install Python 3 and put `python3` on your path for the color swatch and release dependency checks.
7. Install ShellCheck and put `shellcheck` on your path.

Run commands from the repository root. The Gradle wrapper uses the version pinned in the repository.

## Run the checks

Run the same checks as [CI](.github/workflows/ci.yml) from the repository root.

<!-- checked-example: local-checks -->

```sh
./scripts/check.sh
```

The script stops at the first failure. It verifies the CI workflow structure and checks that every action is pinned to a full commit SHA with a release version comment. It also checks the documented exclusive repository filters and versioned documentation examples, checks formatting, builds the test artifacts and release AAR, runs Android lint and unit tests, and verifies release dependencies and coverage.

Pull requests and pushes to `master` run the same build, lint, test, and coverage checks. On a successful push to `master`, CI passes the JaCoCo XML report to a separate job that downloads the artifact and uploads it to Codecov using OIDC.

To run individual checks, use the same commands as CI.

- Shell lint (all severities, including unassigned uppercase variables and masked return values): `shellcheck --shell=sh --severity=style --enable=check-unassigned-uppercase,check-extra-masked-returns --external-sources scripts/*.sh tests/*.sh`
- Android lint: `./gradlew :lib:lintDebug`
- Formatting check: `./gradlew spotlessCheck`
- Apply formatting fixes: `./gradlew spotlessApply`

Spotless removes trailing whitespace and adds missing final newlines in Kotlin sources, Gradle scripts, YAML files at the repository root and under `.github/`, and the Java, Python, Ruby, and shell files under `scripts/` and `tests/`. It also checks `gradle.properties`, `gradle/android-sdk.properties`, and `gradle/wrapper/gradle-wrapper.properties`.

The release dependency check requires the release POM and Gradle module metadata to declare the same version on every build, including snapshots. It uses Python 3 to verify that the release POM and Gradle module metadata omit `kotlin-reflect` and that the release POM declares a non-optional dependency on the unclassified `kotlin-stdlib` JAR with compile (including the default) or runtime scope. It also requires at least one Gradle `java-runtime` variant outside the `documentation` category and checks that each such variant declares `kotlin-stdlib` either without an artifact selector or with one that selects the unclassified `kotlin-stdlib` JAR.

Use `MAJOR.MINOR.PATCH` release tags with no leading zeros in any component. Before pushing a release tag such as `1.2.3`, add a nonempty section for that version to [CHANGELOG.md](CHANGELOG.md) using the existing linked heading format. The tag workflow runs the same checks, verifies that both the release POM and Gradle module metadata use the tag as their version, and writes that section to the workflow run summary as release notes. Preview the notes locally with `ruby scripts/release-notes.rb 1.2.3`. JitPack builds the tagged release on demand.

Android lint checks both production and test sources. Gradle treats Android lint and Kotlin compiler warnings as errors. Open `lib/build/reports/lint-results-debug.html` to view lint findings and `lib/build/reports/jacoco/jacoco/html/index.html` to view the coverage report.

Run `sh tests/color-swatch.sh` to test the SVG validator against standalone fixtures without the Android SDK or Kotlin compiler.

The versioned documentation example check runs on pull requests and pushes to `master`. It compiles `scripts/CheckedExample.java` with `javac -Xlint:all -Werror` and the examples with `kotlinc -Werror`. Library sources compile separately without `-Werror` so warnings in older releases do not block the examples. Run it locally with `sh tests/api-examples.sh` after setting up the SDK and compiler. The script compiles the README, Getting started, and API reference snippets against their documented revisions, checks the published-version hex output and its README swatch, checks the fixed RGB palette hex output, and verifies hue wrapping.

### Build the documentation

For changes to `docs/`, `mkdocs.yml`, `requirements.txt`, or the [Documentation workflow](.github/workflows/pages.yml), run the strict MkDocs build separately from `./scripts/check.sh`. From the repository root, use a Python virtual environment with Python 3.15 to match the workflow.

```sh
python3 -m venv build/docs-venv
. build/docs-venv/bin/activate
python -m pip install -r requirements.txt
python -m mkdocs build --strict --site-dir build/docs
```

The local build writes to `build/docs` and treats warnings as errors. The workflow writes to `_site` for GitHub Pages.

## Open a pull request

Follow the [Code of Conduct](CODE_OF_CONDUCT.md). Keep your changes focused and update the unit tests in `lib/src/test` when you change behavior.

Push your branch to your fork and open a pull request against `master`. Use a Conventional Commit title, such as `docs: clarify installation`, and describe the change and the checks you ran.
