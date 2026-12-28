#!/bin/sh
set -eu

: "${RUNNER_TEMP:?Set RUNNER_TEMP to the runner temporary directory}"
: "${KOTLIN_COMPILER_VERSION:?Set KOTLIN_COMPILER_VERSION to the compiler version}"
: "${GITHUB_PATH:?Set GITHUB_PATH to the runner path file}"

cd "$RUNNER_TEMP"
archive="kotlin-compiler-${KOTLIN_COMPILER_VERSION}.zip"
if [ ! -f "$archive" ]; then
    curl --fail --silent --show-error --location --retry 3 \
      --max-time 60 --retry-max-time 180 \
      --output "$archive" \
      "https://github.com/JetBrains/kotlin/releases/download/v${KOTLIN_COMPILER_VERSION}/${archive}"
fi
echo "eed3e0c994d7588d27f74e80c5623a97118006d78ed2c5bb756af97903815a27  $archive" | sha256sum --check
unzip -q "$archive"
echo "$RUNNER_TEMP/kotlinc/bin" >> "$GITHUB_PATH"
