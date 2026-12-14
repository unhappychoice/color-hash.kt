BEGIN { marker = "<!-- checked-example: " id " -->" }

{ sub(/\r$/, "") }

fence_length {
    if (match($0, /^ ? ? ?(```+|~~~+)/) &&
        substr($0, RLENGTH + 1) ~ /^[ \t]*$/) {
        delimiter = substr($0, 1, RLENGTH)
        sub(/^ +/, "", delimiter)
        if (substr(delimiter, 1, 1) == fence_char && length(delimiter) >= fence_length) {
            fence_length = 0
            if (in_code) {
                in_code = 0
                complete = 1
            }
            next
        }
    }
    if (in_code) source = source $0 "\n"
    next
}

$0 == marker {
    markers++
    pending = 1
    next
}

pending && /^[[:space:]]*$/ { next }

pending {
    pending = 0
    if ($0 ~ /^```kotlin[ \t]*$/) in_code = 1
}

/^ ? ? ?(```+[^`]*|~~~+.*)$/ {
    delimiter = $0
    sub(/^ +/, "", delimiter)
    match(delimiter, /^(`+|~+)/)
    fence_char = substr(delimiter, 1, 1)
    fence_length = RLENGTH
}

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
