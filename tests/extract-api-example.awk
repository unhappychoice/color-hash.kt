BEGIN { marker = "<!-- checked-example: " id " -->" }

{ sub(/\r$/, "") }

$0 == marker {
    markers++
    pending = 1
    next
}

pending && /^[[:space:]]*$/ { next }

pending {
    pending = 0
    if ($0 ~ /^```kotlin[ \t]*$/) {
        in_code = 1
        next
    }
}

in_code && /^```[ \t]*$/ {
    in_code = 0
    complete = 1
    next
}

in_code { source = source $0 "\n" }

END {
    if (markers == 0) {
        error = "missing marker"
    } else if (markers > 1) {
        error = "duplicate marker"
    } else if (!complete || source !~ /[^[:space:]]/) {
        error = "missing, empty, or unclosed Kotlin fence"
    }

    if (error != "") {
        printf "%s: checked example '%s': %s\n", FILENAME, id, error > "/dev/stderr"
        exit 1
    }
    printf "%s", source
}
