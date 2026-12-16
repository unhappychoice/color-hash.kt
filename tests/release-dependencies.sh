#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
./gradlew :lib:generatePomFileForReleasePublication :lib:generateMetadataFileForReleasePublication

python3 tests/check-release-dependencies.py lib/build/publications/release

unzip -p lib/build/outputs/aar/lib-release.aar META-INF/com/android/build/gradle/aar-metadata.properties |
    grep -Fx 'minCompileSdk=35'
