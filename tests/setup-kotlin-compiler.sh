#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
test_dir=$(mktemp -d "$PWD/.kotlin-setup-test.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT

export PATH="$test_dir:$PATH"
export KOTLIN_COMPILER_VERSION=1.2.3
export ARCHIVE=kotlin-compiler-1.2.3.zip
export GITHUB_PATH="$test_dir/github-path"
export LOG="$test_dir/commands"

cat > "$test_dir/curl" <<'SH'
#!/bin/sh
set -eu
echo curl >> "$LOG"
for option in '--retry 3' '--max-time 60' '--retry-max-time 180' "--output $ARCHIVE"; do
    case " $* " in
        *" $option "*) ;;
        *) echo "Missing curl option: $option" >&2; exit 1 ;;
    esac
done
url="https://github.com/JetBrains/kotlin/releases/download/v1.2.3/$ARCHIVE"
case " $* " in
    *" $url "*) echo downloaded > "$ARCHIVE" ;;
    *) echo "Expected download from $url" >&2; exit 1 ;;
esac
SH

cat > "$test_dir/sha256sum" <<'SH'
#!/bin/sh
set -eu
test "$1" = --check
grep -Eqx '[0-9a-f]{64}  kotlin-compiler-1\.2\.3\.zip'
test -f "$ARCHIVE"
echo sha256sum >> "$LOG"
test "$(cat "$ARCHIVE")" != corrupt
SH

cat > "$test_dir/unzip" <<'SH'
#!/bin/sh
set -eu
echo unzip >> "$LOG"
test "$*" = "-q $ARCHIVE"
test -f "$ARCHIVE"
mkdir -p kotlinc/bin
SH
chmod +x "$test_dir/curl" "$test_dir/sha256sum" "$test_dir/unzip"

check_setup() {
    export RUNNER_TEMP="$test_dir/runner $1"
    mkdir "$RUNNER_TEMP"
    : > "$LOG"
    echo existing > "$GITHUB_PATH"
    if [ "$1" != uncached ]; then
        echo "$1" > "$RUNNER_TEMP/$ARCHIVE"
    fi

    if sh scripts/setup-kotlin-compiler.sh; then
        test "$1" != corrupt
        test -d "$RUNNER_TEMP/kotlinc/bin"
        printf 'existing\n%s/kotlinc/bin\n' "$RUNNER_TEMP" | diff -u - "$GITHUB_PATH"
    else
        test "$1" = corrupt
        echo existing | diff -u - "$GITHUB_PATH"
    fi
    shift
    printf '%s\n' "$@" | diff -u - "$LOG"
}

for variable in RUNNER_TEMP KOTLIN_COMPILER_VERSION GITHUB_PATH; do
    : > "$LOG"
    if env RUNNER_TEMP="$test_dir" "$variable=" sh scripts/setup-kotlin-compiler.sh 2> "$test_dir/error"; then
        echo "Expected setup to reject empty $variable" >&2
        exit 1
    fi
    grep -Fq "$variable" "$test_dir/error"
    test ! -s "$LOG"
done

check_setup uncached curl sha256sum unzip
check_setup cached sha256sum unzip
check_setup corrupt sha256sum
