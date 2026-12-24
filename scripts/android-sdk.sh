. ./gradle/android-sdk.properties

cr=$(printf '\r')
android_compile_sdk=${android_compile_sdk%"$cr"}
android_build_tools=${android_build_tools%"$cr"}

sdk=${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK directory}
platform="android-${android_compile_sdk}"
# Used by scripts/setup-android-sdk.sh and tests/api-examples.sh.
# shellcheck disable=SC2034
android_jar="$sdk/platforms/$platform/android.jar"
