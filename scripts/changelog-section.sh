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
    function is_target(line, ver,    rest) {
        if (!sub(/^##[ \t]+/, "", line)) {
            return 0
        }
        if (index(line, ver) != 1) {
            return 0
        }
        rest = substr(line, length(ver) + 1)
        return (rest == "" || substr(rest, 1, 1) ~ /[[:space:]]/)
    }

    # Beyond the list margin and the four-column code indent, more whitespace
    # cannot affect the block type. Count columns without rebuilding the line.
    function indentation(line, margin,    i, ch, width) {
        width = 0
        for (i = 1; width < margin || width < 4; i++) {
            ch = substr(line, i, 1)
            if (ch == " ") width++
            else if (ch == "\t") width += 4 - width % 4
            else break
        }
        return width
    }

    function is_separator(line) {
        gsub(/[ \t\r]/, "", line)
        return line ~ /^(---+|[*][*][*]+|___+)$/
    }

    fence == "" && /^##([ \t]|\r?$)/ {
        keep = is_target($0, ver)
        if (keep) sections++
    }
    /^[ \t\r]*$/ { paragraph = 0 }
    fence == "" && $0 !~ /^[ \t\r]*$/ {
        # Fences inside list items end with the item. Only a document-level
        # fence can contain a release heading in the first column.
        line = $0
        indent = indentation(line, list_indent)
        if (indent < list_indent) list_indent = 0
        separator = indent < 4 && is_separator(line)
        if (!list_indent && !separator && match(line, /^ ? ? ?([-+*]|[0-9]+[.)]) +/)) {
            prefix = substr(line, 1, RLENGTH)
            marker = prefix
            sub(/^ */, "", marker)
            sub(/ +$/, "", marker)
            # An ordered list can interrupt a paragraph only at number one.
            if (length(marker) <= 10 && (!paragraph || marker !~ /^[0-9]/ || (marker + 0) == 1)) {
                padding = length(prefix) - match(prefix, / +$/) + 1
                list_indent = length(prefix) - padding + (padding <= 4 ? padding : 1)
            }
        }
        paragraph = !list_indent && !separator && line !~ /^ ? ? ?(#+([ \t]|\r?$)|>|=+[ \t]*\r?$)/
    }
    !list_indent && match($0, /^ ? ? ?(```+|~~~+)/) {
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
        paragraph = 0
    }
    keep {
        lines[++n] = $0
        if ($0 !~ /^[[:space:]]*$/ && $0 !~ /^ ? ? ?##?#?#?#?#?([[:space:]]|$)/) {
            body = 1
        }
    }
    END {
        if (sections == 0) {
            printf "No CHANGELOG section for %s.\n", ver > "/dev/stderr"
            exit 1
        }
        if (sections > 1) {
            printf "Duplicate CHANGELOG section for %s.\n", ver > "/dev/stderr"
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
