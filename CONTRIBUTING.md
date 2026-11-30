# Contributing

## Set up your environment

1. Fork and clone the repository, then create a branch from `master`.
2. Install JDK 21 to match CI and make it the Java version used by Gradle.
3. Install Android SDK Platform 35. Set `ANDROID_HOME` to your Android SDK directory or set `sdk.dir` in a local `local.properties` file.

Run commands from the repository root. The Gradle wrapper uses the version pinned in the repository.

## Run the checks

```sh
./gradlew assembleDebugUnitTest
./gradlew test :lib:verifyCoverage
./gradlew jacoco
```

These are the build, unit test, and coverage tasks used in [CI](.github/workflows/ci.yml). Open `lib/build/reports/jacoco/jacoco/html/index.html` to view the coverage report.

## Open a pull request

Follow the [Code of Conduct](CODE_OF_CONDUCT.md). Keep your changes focused and update the unit tests in `lib/src/test` when you change behavior.

Push your branch to your fork and open a pull request against `master`. Use a Conventional Commit title, such as `docs: clarify installation`, and describe the change and the checks you ran.
