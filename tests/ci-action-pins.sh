#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
awk '
    /^[[:space:]]*(-[[:space:]]+)?uses:/ {
        count++
        pin = $0
        sub(/^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]+[^[:space:]@]+@/, "", pin)
        match(pin, /^[0-9a-f]+/)
        if (RLENGTH != 40 || substr(pin, 41) !~ /^[[:space:]]+# v[0-9]+\.[0-9]+\.[0-9]+[[:space:]]*$/) {
            print FILENAME ":" FNR ": Expected a full commit SHA and release comment."
            failed = 1
        }
    }
    END {
        if (!count) {
            print FILENAME ": Expected at least one uses entry."
        }
        exit (failed || !count)
    }
' .github/workflows/ci.yml
