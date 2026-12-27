#!/bin/sh
set -e

usage() {
    printf '%s\n' \
        'Usage: scripts/check.sh [--lua lua5.1|luajit | --proofs | --help]' \
        '  No arguments  Run the Lua suites on both interpreters, Luacheck, the warning-model' \
        '                and invariant checks on Lua 5.1, the Python tests, the art check' \
        '                and a two-event smoke check (lua5.1 scripts/benchmark-events.lua 2).' \
        '  --lua ENGINE  Run all Lua suites and proofs with one interpreter.' \
        '  --proofs      Run the warning-model and invariant checks on Lua 5.1.' \
        '  --help        Show this help.' \
        '' \
        'On Debian and Ubuntu, install python3-pil and python3-yaml for the Python checks.'
}

require_command() {
    if ! command -v "$1" >/dev/null 2>&1; then
        printf 'scripts/check.sh: missing command %s\n' "$1" >&2
        exit 1
    fi
}

require_python_module() {
    if ! python3 -B -c 'import importlib, sys; importlib.import_module(sys.argv[1])' "$1" >/dev/null 2>&1; then
        printf 'scripts/check.sh: missing Python module %s (%s)\n' "$1" "$2" >&2
        exit 1
    fi
}

require_nonempty_file() {
    if [ ! -f "$1" ] || [ ! -s "$1" ]; then
        printf 'scripts/check.sh: missing or empty input %s\n' "$1" >&2
        exit 1
    fi
}

run_lint() {
    for file in HoldThePull/*.lua scripts/*.lua tests/*.lua tests/proofs/*.lua; do
        require_nonempty_file "$file"
    done

    expected_files=38
    lint_status=0
    lint_report=$(luacheck --no-color --formatter default .) || lint_status=$?
    printf '%s\n' "$lint_report"
    [ "$lint_status" -eq 0 ] || return "$lint_status"
    case "$lint_report" in
        *"Total: 0 warnings / 0 errors in $expected_files files") ;;
        *)
            printf 'scripts/check.sh: expected Luacheck to report %d checked files\n' "$expected_files" >&2
            return 1
            ;;
    esac
}

run_suites() {
    printf 'Running tests with %s\n' "$1"
    for suite in run drink-alert break-finish meal-properties roster-security thank-buffers-security whats-new group-properties; do
        require_nonempty_file "tests/$suite.lua"
        "$1" "tests/$suite.lua"
    done
}

run_proofs() {
    engine=$1
    shift
    [ "$#" -gt 0 ] || set -- warning check break-machine party-marks
    for proof do
        require_nonempty_file "tests/proofs/$proof.lua"
        "$engine" "tests/proofs/$proof.lua"
    done
}

case "$0" in
    */*) check_dir=${0%/*} ;;
    *) check_dir=. ;;
esac
CDPATH= cd -- "$check_dir/.."

case "$#:${1-}" in
    0:)
        for prerequisite in lua5.1 luajit luacheck python3 bash git awk; do
            require_command "$prerequisite"
        done
        require_python_module PIL Pillow
        require_python_module yaml PyYAML
        # Wait for background output so the failure appears last.
        trap 'status=$?; wait; [ "$status" -eq 0 ] || printf "\nscripts/check.sh: FAILED (exit %s)\n" "$status" >&2' EXIT
        # The invariant check takes the longest, so it runs beside the other proofs.
        run_proofs lua5.1 check &
        invariant_pid=$!
        run_proofs lua5.1 warning break-machine party-marks &
        proof_pid=$!
        run_suites lua5.1 &
        lua_pid=$!
        run_suites luajit &
        jit_pid=$!
        run_lint &
        lint_pid=$!
        for check in \
            tests/test_package_preflight.py \
            tests/test_publish_config.py \
            tests/test_doc_links.py \
            tests/test_changelog_section.py \
            docs/art/check_assets.py
        do
            printf 'Running %s\n' "$check"
            require_nonempty_file "$check"
            python3 -B "$check"
        done
        wait "$lua_pid"
        wait "$jit_pid"
        wait "$invariant_pid"
        wait "$proof_pid"
        wait "$lint_pid"
        lua5.1 scripts/benchmark-events.lua 2
        printf '\nscripts/check.sh: all checks passed\n'
        ;;
    1:--proofs)
        require_command lua5.1
        run_proofs lua5.1
        ;;
    2:--lua)
        case "$2" in lua5.1|luajit) ;; *) usage >&2; exit 2 ;; esac
        require_command "$2"
        run_suites "$2"
        run_proofs "$2"
        ;;
    1:--help | 1:-h)
        usage
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
