#!/bin/bash
set -u

TEST_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=$(cd "$TEST_DIR/../.." && pwd -P)
. "$ROOT_DIR/lib/claude-watch-core.sh"

failures=0

assert_equals() {
    local expected="$1"
    local actual="$2"
    local label="$3"
    if [[ "$expected" != "$actual" ]]; then
        printf 'FAIL: %s (expected %s, got %s)\n' "$label" "$expected" "$actual" >&2
        failures=$((failures + 1))
    fi
}

assert_fails() {
    local label="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        printf 'FAIL: %s unexpectedly succeeded\n' "$label" >&2
        failures=$((failures + 1))
    fi
}

assert_equals 'Work VPN' "$(claude_watch_parse_connected_services < "$TEST_DIR/../fixtures/macos/scutil-nc-connected.txt")" 'connected-service fixture'
assert_equals 'utun2, utun4' "$(claude_watch_parse_nwi_tunnels < "$TEST_DIR/../fixtures/macos/scutil-nwi-tunnels.txt")" 'active-tunnel fixture'
assert_equals 'utun3' "$(claude_watch_parse_routed_tunnels < "$TEST_DIR/../fixtures/macos/netstat-routes.txt")" 'routed-tunnel fixture'
assert_equals '' "$(printf 'unavailable command output\n' | claude_watch_parse_connected_services)" 'unavailable service output'
assert_equals '' "$(printf 'malformed output\n' | claude_watch_parse_nwi_tunnels)" 'malformed interface output'
assert_equals '' "$(printf 'malformed output\n' | claude_watch_parse_routed_tunnels)" 'malformed route output'
assert_equals $'12\n34' "$(claude_watch_normalize_pids < "$TEST_DIR/../fixtures/macos/pgrep-output.txt")" 'process-enumeration fixture normalization'

assert_equals 'America/New_York' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran connected false false)" 'connected target'
assert_equals 'Asia/Tehran' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran connected true false)" 'Iran hold target'
assert_equals 'America/New_York' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran connected true true)" 'running releases Iran hold'
assert_equals 'Asia/Tehran' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran disconnected false true)" 'disconnected target'
assert_fails 'unknown VPN state' claude_watch_target_timezone_for_state America/New_York Asia/Tehran unknown false false
assert_equals 'prompt' "$(claude_watch_timezone_action_for_authorization false)" 'unauthorized action'
assert_equals 'change' "$(claude_watch_timezone_action_for_authorization true)" 'authorized action'
assert_fails 'unknown authorization state' claude_watch_timezone_action_for_authorization unknown

signals=''
kill() {
    signals="${signals}${1#-}:$2 "
}
claude_watch_signal_pids TERM $'42\ninvalid\n43'
assert_equals 'TERM:42 TERM:43 ' "$signals" 'mock termination dispatch'

if [[ "$failures" -ne 0 ]]; then
    exit 1
fi

printf 'Claude Watch Bash core tests passed.\n'
