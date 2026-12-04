#!/bin/bash
set -u

TEST_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=$(cd "$TEST_DIR/../.." && pwd -P)

if [[ "$(uname -s)" != Darwin ]]; then
    printf 'Claude Watch Phase 10 lifecycle monitor test skipped: macOS required.\n'
    exit 0
fi

command -v clang >/dev/null 2>&1 || {
    printf 'Claude Watch Phase 10 lifecycle monitor test skipped: clang unavailable.\n'
    exit 0
}

CLAUDE_WATCH_LIBRARY=true
. "$ROOT_DIR/claude-watch.sh"

failures=0

assert_true() {
    local label="$1"
    shift
    if ! "$@"; then
        printf 'FAIL: %s\n' "$label" >&2
        failures=$((failures + 1))
    fi
}

MACOS_EVENT_MONITOR=auto
CLAUDE_WATCH_LIFECYCLE_MONITOR_PID=''
CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR=''
CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED=false
CLAUDE_WATCH_LIFECYCLE_MONITOR_START_FAILED=false
trap 'claude_watch_cleanup_lifecycle_monitor' EXIT

# This compiles and starts only the unprivileged observer. It injects the
# observer's normalized token through its private event file; it never changes host
# networking, Dynamic Store values, routes, DNS, sleep state, or processes.
assert_true 'native lifecycle monitor starts' claude_watch_start_lifecycle_monitor
monitor_pid=$CLAUDE_WATCH_LIFECYCLE_MONITOR_PID
assert_true 'native lifecycle monitor remains alive' kill -0 "$monitor_pid"
printf '%s\n' network-event > "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events"
monitor_event=$(claude_watch_poll_lifecycle_monitor)
[[ "$monitor_event" == network-event ]] || {
    printf 'FAIL: normalized lifecycle event was not delivered (got %s)\n' "$monitor_event" >&2
    failures=$((failures + 1))
}
printf '%s\n' resume-event > "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events"
monitor_event=$(claude_watch_poll_lifecycle_monitor)
[[ "$monitor_event" == resume-detected ]] || {
    printf 'FAIL: normalized resume event was not delivered (got %s)\n' "$monitor_event" >&2
    failures=$((failures + 1))
}
claude_watch_cleanup_lifecycle_monitor
if kill -0 "$monitor_pid" 2>/dev/null; then
    printf 'FAIL: native lifecycle monitor was not cleaned up\n' >&2
    failures=$((failures + 1))
fi

if [[ "$failures" -ne 0 ]]; then
    exit 1
fi

printf 'Claude Watch Phase 10 lifecycle monitor tests passed.\n'
