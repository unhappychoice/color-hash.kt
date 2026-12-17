#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. ./scripts/android-sdk.sh

if [ ! -f "$android_jar" ] ||
   [ ! -x "$sdk/build-tools/$android_build_tools/aapt2" ]; then
    "$sdk/cmdline-tools/latest/bin/sdkmanager" "platforms;$platform" "build-tools;$android_build_tools"
fi
