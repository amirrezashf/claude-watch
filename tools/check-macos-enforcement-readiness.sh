#!/bin/bash
# Read-only Phase 07 preflight. It neither contacts Apple nor changes the host.

set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=${CLAUDE_WATCH_ROOT_DIR:-$(cd "$SCRIPT_DIR/.." && pwd -P)}
XCODEBUILD=${CLAUDE_WATCH_XCODEBUILD:-xcodebuild}
PROJECT_PATH="$ROOT_DIR/native/macos/ClaudeWatchEnforcement.xcodeproj"
ENTITLEMENTS_PATH="$ROOT_DIR/native/macos/ClaudeWatchEnforcement.entitlements"
ADR_PATH="$ROOT_DIR/docs/ADR-006-network-enforcement.md"
missing=0

report() {
    local status="$1"
    local label="$2"
    local detail="$3"

    printf '%-7s %s — %s\n' "$status" "$label" "$detail"
}

if command -v "$XCODEBUILD" >/dev/null 2>&1 && xcode_version=$("$XCODEBUILD" -version 2>/dev/null); then
    report PASS 'Xcode build tools' "${xcode_version%%$'\n'*}"
else
    report BLOCKED 'Xcode build tools' 'Install full Xcode; Command Line Tools cannot build a Network Extension target.'
    missing=$((missing + 1))
fi

if [[ -d "$PROJECT_PATH" ]]; then
    report PASS 'Native provider project' 'Project directory exists.'
else
    report BLOCKED 'Native provider project' 'A signed Network Extension target has not been created.'
    missing=$((missing + 1))
fi

if [[ -f "$ENTITLEMENTS_PATH" ]] && grep -q '<string>content-filter-provider-systemextension</string>' "$ENTITLEMENTS_PATH"; then
    report PASS 'Content-filter entitlement manifest' 'Manifest declares the required provider capability.'
else
    report BLOCKED 'Content-filter entitlement manifest' 'Create it only after Apple enables the capability for this product.'
    missing=$((missing + 1))
fi

if [[ -f "$ADR_PATH" ]]; then
    report PASS 'Traffic acceptance plan' 'ADR-006 is present; packet-capture validation remains mandatory.'
else
    report BLOCKED 'Traffic acceptance plan' 'ADR-006 is missing.'
    missing=$((missing + 1))
fi

printf '\n'
if (( missing > 0 )); then
    printf 'IMPLEMENTATION PREREQUISITES: BLOCKED (%s missing)\n' "$missing"
else
    printf 'IMPLEMENTATION PREREQUISITES: PREPARED\n'
fi
printf 'ENFORCEMENT READINESS: BLOCKED — this preflight cannot verify entitlement approval, signing, user approval, installed policy, or traffic blocking.\n'
