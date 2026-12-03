#!/bin/bash
set -u

TEST_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=$(cd "$TEST_DIR/../.." && pwd -P)
PREFLIGHT="$ROOT_DIR/tools/check-macos-enforcement-readiness.sh"
failures=0

assert_contains() {
    local expected="$1"
    local actual="$2"
    local label="$3"

    if ! printf '%s\n' "$actual" | grep -Fq "$expected"; then
        printf 'FAIL: %s (missing %s)\n' "$label" "$expected" >&2
        failures=$((failures + 1))
    fi
}

output=$(CLAUDE_WATCH_ROOT_DIR="$ROOT_DIR" CLAUDE_WATCH_XCODEBUILD=claude-watch-missing-xcodebuild bash "$PREFLIGHT")
assert_contains 'BLOCKED Xcode build tools' "$output" 'missing full Xcode is explicit'
assert_contains 'BLOCKED Native provider project' "$output" 'missing native provider is explicit'
assert_contains 'BLOCKED Content-filter entitlement manifest' "$output" 'example entitlement is not treated as deployment entitlement'
assert_contains 'IMPLEMENTATION PREREQUISITES: BLOCKED' "$output" 'incomplete prerequisites are blocked'
assert_contains 'ENFORCEMENT READINESS: BLOCKED' "$output" 'preflight never claims traffic enforcement'

if [[ "$failures" -ne 0 ]]; then
    exit 1
fi

printf 'Claude Watch enforcement-readiness tests passed.\n'
