#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
./gradlew :lib:generatePomFileForReleasePublication :lib:generateMetadataFileForReleasePublication

python3 tests/check-release-dependencies.py lib/build/publications/release
