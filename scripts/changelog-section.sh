#!/bin/sh
set -e

usage() {
    printf 'Usage: scripts/changelog-section.sh VERSION [CHANGELOG]\n' >&2
    exit 2
}

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ] || [ -z "$1" ]; then
    usage
fi

ver=$1
file=${2:-CHANGELOG.md}

if [ ! -f "$file" ]; then
    printf 'scripts/changelog-section.sh: %s not found\n' "$file" >&2
    exit 1
fi

awk -v ver="$ver" '
    function is_target(line, ver,    prefix, rest) {
        prefix = "## " ver
        if (index(line, prefix) != 1) {
            return 0
        }
        rest = substr(line, length(prefix) + 1)
        return (rest == "" || substr(rest, 1, 1) ~ /[[:space:]]/)
    }

    fence == "" && /^## / {
        if (is_target($0, ver)) {
            keep = 1
        } else if (keep) {
            exit
        }
    }
    match($0, /^ ? ? ?(```+|~~~+)/) {
        markers = substr($0, 1, RLENGTH)
        suffix = substr($0, RLENGTH + 1)
        sub(/^ +/, "", markers)
        if (fence == "") {
            if (substr(markers, 1, 1) == "~" || index(suffix, "`") == 0) {
                fence = markers
            }
        } else if (index(markers, fence) == 1 && suffix ~ /^[ \t]*\r?$/) {
            fence = ""
        }
    }
    keep {
        lines[++n] = $0
        if ($0 !~ /^[[:space:]]*$/ && $0 !~ /^#{1,6}[[:space:]]/) {
            body = 1
        }
    }
    END {
        if (n == 0) {
            printf "No CHANGELOG section for %s.\n", ver > "/dev/stderr"
            exit 1
        }
        if (!body) {
            printf "CHANGELOG section for %s has no body.\n", ver > "/dev/stderr"
            exit 1
        }
        for (i = 1; i <= n; i++) {
            print lines[i]
        }
    }
' "$file"
