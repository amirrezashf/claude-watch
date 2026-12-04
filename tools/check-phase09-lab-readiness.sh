#!/bin/bash
# Read-only Phase 09 isolated-lab preflight. It never captures, transmits,
# resolves a name, starts a container, changes networking, or changes policy.

set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=${CLAUDE_WATCH_ROOT_DIR:-$(cd "$SCRIPT_DIR/.." && pwd -P)}
IFCONFIG=${CLAUDE_WATCH_IFCONFIG:-ifconfig}
TCPDUMP=${CLAUDE_WATCH_TCPDUMP:-tcpdump}
LAB_AUTHORIZED=${CLAUDE_WATCH_LAB_AUTHORIZED:-no}
PHYSICAL_INTERFACE=${CLAUDE_WATCH_LAB_PHYSICAL_INTERFACE:-}
TUNNEL_INTERFACE=${CLAUDE_WATCH_LAB_TUNNEL_INTERFACE:-}
DNS_DOMAIN=${CLAUDE_WATCH_LAB_DNS_DOMAIN:-}
TRAFFIC_HOST=${CLAUDE_WATCH_LAB_TRAFFIC_HOST:-}
PHASE_RECORD="$ROOT_DIR/docs/PHASE_09_DNS_AND_TRAFFIC_VERIFICATION.md"
missing=0

report() {
    local status="$1" label="$2" detail="$3"
    printf '%-7s %s — %s\n' "$status" "$label" "$detail"
}

safe_interface_name() {
    [[ "$1" =~ ^[A-Za-z][A-Za-z0-9_.-]*$ ]]
}

safe_hostname() {
    [[ "$1" =~ ^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$ ]]
}

require_interface() {
    local role="$1" interface="$2"
    if ! safe_interface_name "$interface"; then
        report BLOCKED "$role interface" 'Set a simple explicit interface name; do not allow auto-selection.'
        missing=$((missing + 1))
    elif "$IFCONFIG" "$interface" >/dev/null 2>&1; then
        report PASS "$role interface" 'Named interface exists; this does not prove its path or isolation.'
    else
        report BLOCKED "$role interface" 'The named interface is unavailable.'
        missing=$((missing + 1))
    fi
}

if [[ "$LAB_AUTHORIZED" == yes ]]; then
    report PASS 'Operator authorization' 'Operator attested this is an isolated, controlled laboratory.'
else
    report BLOCKED 'Operator authorization' 'Set CLAUDE_WATCH_LAB_AUTHORIZED=yes only for an isolated, controlled laboratory.'
    missing=$((missing + 1))
fi

require_interface 'Physical' "$PHYSICAL_INTERFACE"
require_interface 'Tunnel' "$TUNNEL_INTERFACE"
if safe_interface_name "$PHYSICAL_INTERFACE" && safe_interface_name "$TUNNEL_INTERFACE" && [[ "$PHYSICAL_INTERFACE" != "$TUNNEL_INTERFACE" ]]; then
    report PASS 'Interface separation' 'Distinct interface names were supplied.'
else
    report BLOCKED 'Interface separation' 'Physical and tunnel interface names must be explicit and differ.'
    missing=$((missing + 1))
fi

if safe_hostname "$DNS_DOMAIN"; then
    report PASS 'Owned DNS test domain' 'A hostname-shaped test domain was supplied; ownership is an operator attestation.'
else
    report BLOCKED 'Owned DNS test domain' 'Set CLAUDE_WATCH_LAB_DNS_DOMAIN to an owned DNS test domain.'
    missing=$((missing + 1))
fi

if safe_hostname "$TRAFFIC_HOST"; then
    report PASS 'Owned traffic destination' 'A hostname-shaped test destination was supplied; ownership is an operator attestation.'
else
    report BLOCKED 'Owned traffic destination' 'Set CLAUDE_WATCH_LAB_TRAFFIC_HOST to an owned TCP/UDP test destination.'
    missing=$((missing + 1))
fi

if command -v "$TCPDUMP" >/dev/null 2>&1; then
    report PASS 'Capture utility' 'A capture utility is present; this preflight does not invoke it.'
else
    report BLOCKED 'Capture utility' 'Install a capture utility in the isolated lab before scheduling observation.'
    missing=$((missing + 1))
fi

if [[ -f "$PHASE_RECORD" ]]; then
    report PASS 'Phase 09 safety record' 'The bounded observation and cleanup requirements are documented.'
else
    report BLOCKED 'Phase 09 safety record' 'The Phase 09 record is missing.'
    missing=$((missing + 1))
fi

printf '\n'
if (( missing > 0 )); then
    printf 'LAB PREPARATION: BLOCKED (%s missing)\n' "$missing"
else
    printf 'LAB PREPARATION: PREPARED — preflight only; no capture or probe has run.\n'
fi
printf 'CAPTURE STATUS: NOT RUN — obtain a per-run operator confirmation, use only the owned test app/endpoints, collect metadata only, and clean up every owned worker/file.\n'
