#!/bin/bash
set -u

TEST_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=$(cd "$TEST_DIR/../.." && pwd -P)
PREFLIGHT="$ROOT_DIR/tools/check-phase09-lab-readiness.sh"
failures=0

assert_contains() {
    local expected="$1" actual="$2" label="$3"
    if ! printf '%s\n' "$actual" | grep -Fq "$expected"; then
        printf 'FAIL: %s (missing %s)\n' "$label" "$expected" >&2
        failures=$((failures + 1))
    fi
}

blocked=$(CLAUDE_WATCH_ROOT_DIR="$ROOT_DIR" CLAUDE_WATCH_IFCONFIG=true CLAUDE_WATCH_TCPDUMP=true bash "$PREFLIGHT")
assert_contains 'BLOCKED Operator authorization' "$blocked" 'operator attestation is mandatory'
assert_contains 'BLOCKED Physical interface' "$blocked" 'physical interface is mandatory'
assert_contains 'BLOCKED Tunnel interface' "$blocked" 'tunnel interface is mandatory'
assert_contains 'BLOCKED Interface separation' "$blocked" 'interfaces must be explicit and distinct'
assert_contains 'LAB PREPARATION: BLOCKED' "$blocked" 'incomplete laboratory is blocked'
assert_contains 'CAPTURE STATUS: NOT RUN' "$blocked" 'preflight never captures traffic'

prepared=$(CLAUDE_WATCH_ROOT_DIR="$ROOT_DIR" \
    CLAUDE_WATCH_IFCONFIG=true CLAUDE_WATCH_TCPDUMP=true \
    CLAUDE_WATCH_LAB_AUTHORIZED=yes \
    CLAUDE_WATCH_LAB_PHYSICAL_INTERFACE=en9 \
    CLAUDE_WATCH_LAB_TUNNEL_INTERFACE=utun9 \
    CLAUDE_WATCH_LAB_DNS_DOMAIN=phase09-lab.example.test \
    CLAUDE_WATCH_LAB_TRAFFIC_HOST=traffic.phase09-lab.example.test \
    bash "$PREFLIGHT")
assert_contains 'LAB PREPARATION: PREPARED' "$prepared" 'complete declared laboratory is prepared only'
assert_contains 'CAPTURE STATUS: NOT RUN' "$prepared" 'prepared laboratory still does not capture'

if [[ "$failures" -ne 0 ]]; then
    exit 1
fi

printf 'Claude Watch Phase 09 lab-readiness tests passed.\n'
