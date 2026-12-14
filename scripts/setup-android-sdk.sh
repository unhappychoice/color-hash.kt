#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. ./gradle/android-sdk.properties

sdk=${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK directory}
platform="android-${android_compile_sdk}"
if [ ! -f "$sdk/platforms/$platform/android.jar" ] ||
   [ ! -x "$sdk/build-tools/$android_build_tools/aapt2" ]; then
    "$sdk/cmdline-tools/latest/bin/sdkmanager" "platforms;$platform" "build-tools;$android_build_tools"
fi
