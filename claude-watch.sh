#!/bin/bash

# Continuously monitor Claude processes, VPN connectivity, and time zone on macOS.

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
RESET='\033[0m'

REFRESH_SECONDS=${CLAUDE_WATCH_REFRESH_SECONDS:-2}
NETWORK_OBSERVATION_FRESH_MS=${CLAUDE_WATCH_OBSERVATION_FRESH_MS:-5000}
NETWORK_DIAGNOSTIC_INTERVAL_MS=${CLAUDE_WATCH_DIAGNOSTIC_INTERVAL_MS:-30000}
NETWORK_DIAGNOSTIC_TIMEOUT_MS=${CLAUDE_WATCH_DIAGNOSTIC_TIMEOUT_MS:-2000}
REQUIRED_TIMEZONE='America/New_York'
HOME_TIMEZONE='Asia/Tehran'
VPN_DISCONNECT_CONFIRMATIONS=3
VPN_POST_CHANGE_GRACE_SECONDS=10
CLAUDE_WATCH_MACOS_BUNDLE='/Applications/Claude.app'
CLAUDE_WATCH_MACOS_BUNDLE_IDENTIFIER='com.anthropic.claudefordesktop'
CLAUDE_WATCH_MACOS_TEAM_IDENTIFIER='Q6L2SF6YDW'
CLAUDE_WATCH_TERMINATION_MAX_TARGETS=64
CLAUDE_WATCH_TERMINATION_GRACE_SECONDS=1

SCRIPT_SOURCE=${BASH_SOURCE[0]:-$0}
SCRIPT_DIR=$(cd "$(dirname "$SCRIPT_SOURCE")" && pwd -P)
# shellcheck source=lib/claude-watch-core.sh
. "$SCRIPT_DIR/lib/claude-watch-core.sh"

cleanup() {
    # Phase 03 creates no diagnostic workers.  Keep cancellation explicit so
    # later diagnostic phases have one exit boundary rather than orphaning work.
    CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_cancel "${CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE:-idle|-1|-1|-1}") || true
    printf '\033[?25h\033[?1049l%bMonitor stopped.%b\n' "$CYAN" "$RESET"
    stty echo 2>/dev/null || true
    exit 0
}

claude_watch_validate_configuration() {
    claude_watch_network_nonnegative_integer "$REFRESH_SECONDS" && (( REFRESH_SECONDS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_OBSERVATION_FRESH_MS" && (( NETWORK_OBSERVATION_FRESH_MS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_DIAGNOSTIC_INTERVAL_MS" && (( NETWORK_DIAGNOSTIC_INTERVAL_MS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_DIAGNOSTIC_TIMEOUT_MS" && (( NETWORK_DIAGNOSTIC_TIMEOUT_MS > 0 )) || return 1
}

claude_watch_now_milliseconds() {
    # macOS Bash 3.2 has no monotonic clock builtin.  Prefer the system Perl
    # monotonic clock when available; otherwise use SECONDS and fail closed on
    # a backwards wall-clock observation during freshness evaluation.
    if [[ "${CLAUDE_WATCH_CLOCK_MODE:-fallback}" == monotonic ]]; then
        perl -MTime::HiRes=clock_gettime,CLOCK_MONOTONIC -e 'printf "%.0f", clock_gettime(CLOCK_MONOTONIC) * 1000' 2>/dev/null && return 0
    fi
    printf '%s' "$((SECONDS * 1000))"
}

claude_watch_initialize_clock() {
    if perl -MTime::HiRes=clock_gettime,CLOCK_MONOTONIC -e 'clock_gettime(CLOCK_MONOTONIC)' >/dev/null 2>&1; then
        CLAUDE_WATCH_CLOCK_MODE=monotonic
    else
        CLAUDE_WATCH_CLOCK_MODE=fallback
    fi
}

if [[ "${CLAUDE_WATCH_LIBRARY:-false}" != true ]]; then
    trap cleanup INT TERM HUP
fi

claude_watch_macos_reset_bundle_cache() {
    CLAUDE_WATCH_MACOS_BUNDLE_VERIFIED='unknown'
}

claude_watch_macos_verify_bundle() {
    local identifier signature

    case "${CLAUDE_WATCH_MACOS_BUNDLE_VERIFIED:-unknown}" in
        true) return 0 ;;
        false) return 1 ;;
    esac

    if [[ ! -d "$CLAUDE_WATCH_MACOS_BUNDLE" ]]; then
        CLAUDE_WATCH_MACOS_BUNDLE_VERIFIED=false
        return 1
    fi

    identifier=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' \
        "$CLAUDE_WATCH_MACOS_BUNDLE/Contents/Info.plist" 2>/dev/null) || identifier=''
    signature=$(/usr/bin/codesign -dvv "$CLAUDE_WATCH_MACOS_BUNDLE" 2>&1) || signature=''

    if [[ "$identifier" == "$CLAUDE_WATCH_MACOS_BUNDLE_IDENTIFIER" ]] && \
       /usr/bin/codesign --verify --deep --strict "$CLAUDE_WATCH_MACOS_BUNDLE" >/dev/null 2>&1 && \
       printf '%s\n' "$signature" | grep -F -x "Identifier=$CLAUDE_WATCH_MACOS_BUNDLE_IDENTIFIER" >/dev/null && \
       printf '%s\n' "$signature" | grep -F -x "TeamIdentifier=$CLAUDE_WATCH_MACOS_TEAM_IDENTIFIER" >/dev/null && \
       printf '%s\n' "$signature" | grep -F -x 'Authority=Apple Root CA' >/dev/null; then
        CLAUDE_WATCH_MACOS_BUNDLE_VERIFIED=true
        return 0
    fi

    CLAUDE_WATCH_MACOS_BUNDLE_VERIFIED=false
    return 1
}

claude_watch_macos_process_snapshot() {
    local pid ppid weekday month day clock year executable

    ps -axo pid=,ppid=,lstart=,comm= 2>/dev/null |
        while IFS=' ' read -r pid ppid weekday month day clock year executable; do
            [[ "$pid" =~ ^[0-9]+$ && "$ppid" =~ ^[0-9]+$ && -n "$executable" ]] || continue
            printf '%s|%s|%s %s %s %s %s|%s\n' \
                "$pid" "$ppid" "$weekday" "$month" "$day" "$clock" "$year" "$executable"
        done
}

claude_watch_append_record() {
    local variable_name="$1"
    local record="$2"
    local current_value

    eval "current_value=\${$variable_name}"
    if [[ -n "$current_value" ]]; then
        eval "$variable_name=\"\${$variable_name}
\$record\""
    else
        eval "$variable_name=\"\$record\""
    fi
}

claude_watch_macos_collect_processes() {
    local snapshot pid ppid started executable role bundle record
    local desktop_records helper_candidates helper_record helper_ppid

    if [[ "${CLAUDE_WATCH_KEEP_BUNDLE_CACHE:-false}" != true ]]; then
        claude_watch_macos_reset_bundle_cache
    fi

    CLAUDE_WATCH_CONFIRMED_PROCESSES=''
    CLAUDE_WATCH_UNKNOWN_PROCESSES=''
    desktop_records=''
    helper_candidates=''
    snapshot=$(claude_watch_macos_process_snapshot)

    while IFS='|' read -r pid ppid started executable; do
        [[ -n "$pid" && "$pid" != "$$" ]] || continue
        role=$(claude_watch_macos_path_role "$executable")
        [[ "$role" != none ]] || continue
        bundle=$(claude_watch_macos_bundle_from_executable "$executable") || continue
        record="$pid|$ppid|$started|$executable|$role"

        # Only the locally verified official installation root is supported.
        # A similarly shaped bundle elsewhere remains visible as unknown, but
        # is never a termination target.
        if [[ "$bundle" != "$CLAUDE_WATCH_MACOS_BUNDLE" ]] || ! claude_watch_macos_verify_bundle; then
            claude_watch_append_record CLAUDE_WATCH_UNKNOWN_PROCESSES "$record"
        elif [[ "$role" == desktop ]]; then
            claude_watch_append_record desktop_records "$record"
        else
            claude_watch_append_record helper_candidates "$record"
        fi
    done <<EOF
$snapshot
EOF

    CLAUDE_WATCH_CONFIRMED_PROCESSES="$desktop_records"
    while IFS= read -r helper_record; do
        [[ -n "$helper_record" ]] || continue
        helper_ppid=$(claude_watch_record_field "$helper_record" 2)
        if printf '%s\n' "$desktop_records" | awk -F '|' -v parent="$helper_ppid" '$1 == parent { found=1 } END { exit !found }'; then
            claude_watch_append_record CLAUDE_WATCH_CONFIRMED_PROCESSES "$helper_record"
        else
            # Helpers require an independently verified desktop parent.  A
            # process tree is never terminated merely because a parent matched.
            claude_watch_append_record CLAUDE_WATCH_UNKNOWN_PROCESSES "$helper_record"
        fi
    done <<EOF
$helper_candidates
EOF
}

claude_pids() {
    printf '%s\n' "$CLAUDE_WATCH_CONFIRMED_PROCESSES" | awk -F '|' 'NF { print $1 }'
}

refresh_claude_processes() {
    claude_watch_macos_collect_processes
    pids=$(claude_pids)
    unknown_processes="$CLAUDE_WATCH_UNKNOWN_PROCESSES"
}

claude_watch_macos_pid_exists() {
    local pid="$1"
    ps -p "$pid" -o pid= 2>/dev/null | awk -v expected="$pid" '$1 == expected { found=1 } END { exit !found }'
}

claude_watch_macos_record_is_current() {
    local record="$1"

    claude_watch_macos_collect_processes
    claude_watch_record_in_list "$record" "$CLAUDE_WATCH_CONFIRMED_PROCESSES"
}

kill_claude() {
    local targets record pid target_count processed_count
    local requested_records force_records stopped_count already_exited_count
    local failed_count skipped_count remaining_count unknown_count

    CLAUDE_WATCH_KEEP_BUNDLE_CACHE=true
    claude_watch_macos_reset_bundle_cache
    claude_watch_macos_collect_processes
    targets="$CLAUDE_WATCH_CONFIRMED_PROCESSES"
    target_count=$(claude_watch_count_records "$targets")
    requested_records=''
    force_records=''
    stopped_count=0
    already_exited_count=0
    failed_count=0
    skipped_count=0
    processed_count=0

    while IFS= read -r record; do
        [[ -n "$record" ]] || continue
        processed_count=$((processed_count + 1))
        if (( processed_count > CLAUDE_WATCH_TERMINATION_MAX_TARGETS )); then
            skipped_count=$((skipped_count + 1))
            continue
        fi
        pid=$(claude_watch_record_field "$record" 1)
        if claude_watch_macos_record_is_current "$record"; then
            if kill -TERM "$pid" 2>/dev/null; then
                claude_watch_append_record requested_records "$record"
            else
                failed_count=$((failed_count + 1))
            fi
        elif claude_watch_macos_pid_exists "$pid"; then
            skipped_count=$((skipped_count + 1))
        else
            already_exited_count=$((already_exited_count + 1))
        fi
    done <<EOF
$targets
EOF

    if [[ -n "$requested_records" ]]; then
        sleep "$CLAUDE_WATCH_TERMINATION_GRACE_SECONDS"
    fi

    while IFS= read -r record; do
        [[ -n "$record" ]] || continue
        pid=$(claude_watch_record_field "$record" 1)
        if ! claude_watch_macos_record_is_current "$record"; then
            if claude_watch_macos_pid_exists "$pid"; then
                skipped_count=$((skipped_count + 1))
            else
                stopped_count=$((stopped_count + 1))
            fi
        elif kill -KILL "$pid" 2>/dev/null; then
            claude_watch_append_record force_records "$record"
        else
            failed_count=$((failed_count + 1))
        fi
    done <<EOF
$requested_records
EOF

    if [[ -n "$force_records" ]]; then
        sleep 0.2
    fi
    while IFS= read -r record; do
        [[ -n "$record" ]] || continue
        if claude_watch_macos_record_is_current "$record"; then
            failed_count=$((failed_count + 1))
        elif claude_watch_macos_pid_exists "$(claude_watch_record_field "$record" 1)"; then
            skipped_count=$((skipped_count + 1))
        else
            stopped_count=$((stopped_count + 1))
        fi
    done <<EOF
$force_records
EOF

    CLAUDE_WATCH_KEEP_BUNDLE_CACHE=false
    claude_watch_macos_collect_processes
    remaining_count=$(claude_watch_count_records "$CLAUDE_WATCH_CONFIRMED_PROCESSES")
    unknown_count=$(claude_watch_count_records "$CLAUDE_WATCH_UNKNOWN_PROCESSES")
    CLAUDE_WATCH_TERMINATION_SUMMARY="targets=$target_count stopped=$stopped_count already-exited=$already_exited_count skipped-uncertain=$skipped_count failed=$failed_count remaining=$remaining_count unknown=$unknown_count"

    [[ "$failed_count" -eq 0 && "$remaining_count" -eq 0 ]]
}

claude_watch_collect_vpn_observation() {
    local now="$1"
    local generation="$2"
    local output connected_service nwi_interfaces routed_tunnels
    local command_failed=false

    CLAUDE_WATCH_VPN_DIAGNOSTIC=''
    CLAUDE_WATCH_VPN_MESSAGE=''

    if output=$(scutil --nc list 2>&1); then
        connected_service=$(printf '%s\n' "$output" | claude_watch_parse_connected_services)
        if [[ -n "$connected_service" ]]; then
            CLAUDE_WATCH_VPN_MESSAGE='legacy service signal'
            claude_watch_network_observation_create vpn CANDIDATE scutil-nc legacy-service-connected \
                "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation"
            return 0
        fi
    else
        command_failed=true
        CLAUDE_WATCH_VPN_DIAGNOSTIC='scutil-nc-command-failed'
    fi

    if output=$(scutil --nwi 2>&1); then
        nwi_interfaces=$(printf '%s\n' "$output" | claude_watch_parse_nwi_tunnels)
        if [[ -n "$nwi_interfaces" ]]; then
            CLAUDE_WATCH_VPN_MESSAGE='legacy tunnel-interface signal'
            claude_watch_network_observation_create vpn CANDIDATE scutil-nwi legacy-interface-present \
                "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation"
            return 0
        fi
    else
        command_failed=true
        CLAUDE_WATCH_VPN_DIAGNOSTIC="${CLAUDE_WATCH_VPN_DIAGNOSTIC:+$CLAUDE_WATCH_VPN_DIAGNOSTIC,}scutil-nwi-command-failed"
    fi

    # OpenVPN clients may keep the normal default route while using two
    # half-default routes.  This remains a candidate signal, not verification.
    if output=$(netstat -rn -f inet 2>&1); then
        routed_tunnels=$(printf '%s\n' "$output" | claude_watch_parse_routed_tunnels)
        if [[ -n "$routed_tunnels" ]]; then
            CLAUDE_WATCH_VPN_MESSAGE='legacy routed-tunnel signal'
            claude_watch_network_observation_create vpn CANDIDATE netstat legacy-route-present \
                "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation"
            return 0
        fi
    else
        command_failed=true
        CLAUDE_WATCH_VPN_DIAGNOSTIC="${CLAUDE_WATCH_VPN_DIAGNOSTIC:+$CLAUDE_WATCH_VPN_DIAGNOSTIC,}netstat-command-failed"
    fi

    if [[ "$command_failed" == true ]]; then
        claude_watch_network_observation_create vpn ERROR legacy-vpn legacy-command-failed \
            "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation"
    else
        claude_watch_network_observation_create vpn ABSENT legacy-vpn legacy-no-candidate \
            "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation"
    fi
}

claude_watch_collect_network_state() {
    local now="$1"
    local generation="$2"

    CLAUDE_WATCH_VPN_OBSERVATION=$(claude_watch_collect_vpn_observation "$now" "$generation") || return 1
    CLAUDE_WATCH_INTERNET_OBSERVATION=$(claude_watch_network_observation_create internet NOT_IMPLEMENTED phase-05 deferred-phase-05 "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_DNS_OBSERVATION=$(claude_watch_network_observation_create dns NOT_IMPLEMENTED phase-09 deferred-phase-09 "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_ROUTING_OBSERVATION=$(claude_watch_network_observation_create routing NOT_IMPLEMENTED phase-04 deferred-phase-04 "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_PROTECTION_OBSERVATION=$(claude_watch_network_observation_create protection NOT_IMPLEMENTED phase-07 deferred-phase-07 "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_QUALITY_OBSERVATION=$(claude_watch_network_observation_create quality NOT_IMPLEMENTED phase-11 deferred-phase-11 "$now" 0 "$generation") || return 1
}

# Compatibility shim for callers that still expect a legacy positive/negative
# result.  The monitor itself consumes the structured observation and policy.
vpn_status() {
    local now generation
    now=$(claude_watch_now_milliseconds) || return 1
    generation=${CLAUDE_WATCH_NETWORK_GENERATION:-0}
    claude_watch_collect_vpn_observation "$now" "$generation" || return 1
    if claude_watch_network_is_positive_vpn "$CLAUDE_WATCH_VPN_OBSERVATION" "$now" "$generation"; then
        printf '%s' "${CLAUDE_WATCH_VPN_MESSAGE:-legacy VPN candidate}"
        return 0
    fi
    return 1
}

get_timezone() {
    local timezone_link

    timezone_link=$(readlink /etc/localtime 2>/dev/null) || return 1
    case "$timezone_link" in
        */zoneinfo/*) printf '%s' "${timezone_link#*/zoneinfo/}" ;;
        *) return 1 ;;
    esac
}

target_timezone_for_state() {
    local stable_vpn_state="$1"
    local hold_iran="$2"
    local claude_running="$3"

    claude_watch_target_timezone_for_state "$REQUIRED_TIMEZONE" "$HOME_TIMEZONE" \
        "$stable_vpn_state" "$hold_iran" "$claude_running"
}

timezone_action_for_authorization() {
    claude_watch_timezone_action_for_authorization "$1"
}

update_vpn_state() {
    local raw_connected="$1"

    if [[ "$raw_connected" == true ]]; then
        vpn_state='connected'
        vpn_misses=0
        return
    fi

    # A time-zone change can briefly refresh macOS network state. Keep the
    # previous stable state during this grace period, but Claude is still
    # blocked immediately by the raw VPN check in the main loop.
    if (( SECONDS < vpn_grace_until )); then
        vpn_misses=0
        return
    fi

    vpn_misses=$((vpn_misses + 1))
    if (( vpn_misses >= VPN_DISCONNECT_CONFIRMATIONS )); then
        vpn_state='disconnected'
    fi
}

set_timezone() {
    local target_timezone="$1"
    local target_name="$2"
    local change_output changed_timezone attempt

    # Leave the alternate screen so macOS can show sudo's password prompt.
    printf '\033[?25h\033[?1049l\n'
    printf 'The current Claude Watch state requires the %s time zone.\n' "$target_name"
    printf 'Enter your Mac administrator password to change it to %s.\n' "$target_timezone"

    change_output=$(sudo /usr/sbin/systemsetup -settimezone "$target_timezone" 2>&1)
    changed_timezone=''
    for attempt in 1 2 3 4 5; do
        changed_timezone=$(get_timezone)
        [[ "$changed_timezone" == "$target_timezone" ]] && break
        sleep 0.2
    done

    # systemsetup can emit Error:-99 or return a non-zero status even though
    # macOS applied the requested time zone. The observed system state is the
    # authoritative result.
    if [[ "$changed_timezone" != "$target_timezone" ]]; then
        printf 'Time-zone change failed.\n'
        if [[ -n "$change_output" ]]; then
            printf '%s\n' "$change_output"
        fi
    fi

    printf '\033[?1049h\033[2J\033[H\033[?25l'
    [[ "$changed_timezone" == "$target_timezone" ]]
}

request_timezone_action() {
    local target_timezone="$1"
    local target_name="$2"
    local current_timezone="$3"
    local choice

    printf '\033[?25h\033[?1049l\n'
    printf 'Time-zone protection found a mismatch.\n\n'
    printf 'Current time zone:  %s\n' "${current_timezone:-Unknown}"
    printf 'Required time zone: %s (%s)\n\n' "$target_name" "$target_timezone"
    printf 'Reading the current time zone does not require administrator access.\n'
    printf 'macOS requires administrator access only to change this system-wide setting.\n\n'
    printf '[c] Change the time zone (administrator password required)\n'
    printf '[s] Skip time-zone protection for this session (no sudo)\n'
    printf '[x] Exit Claude Watch\n\n'
    printf 'Choosing Change once enables automatic corrections for this monitor session.\n\n'

    if [[ -t 0 ]]; then
        IFS= read -r -p 'Choice [c/s/x]: ' choice
    else
        choice='s'
        printf 'No interactive terminal detected; skipping time-zone protection for this session.\n'
    fi

    printf '\033[?1049h\033[2J\033[H\033[?25l'
    case "$choice" in
        c|C) timezone_action='change' ;;
        x|X|q|Q) timezone_action='exit' ;;
        *) timezone_action='skip' ;;
    esac
}

invoke_self_test() {
    local observation schedule

    observation=$(claude_watch_network_observation_create vpn CANDIDATE self-test legacy-service-connected 100 50 1) || return 1
    [[ "$(claude_watch_network_effective_status "$observation" 120 1)" == CANDIDATE ]] || return 1
    [[ "$(claude_watch_network_effective_status "$observation" 151 1)" == STALE ]] || return 1
    [[ "$(claude_watch_network_policy_evaluate "$observation" 120 1)" == 'allow-process|legacy-vpn-candidate' ]] || return 1
    schedule=$(claude_watch_diagnostic_schedule_new)
    schedule=$(claude_watch_diagnostic_schedule_start "$schedule" 100 1 50) || return 1
    claude_watch_diagnostic_schedule_complete "$schedule" 151 1 50 >/dev/null 2>&1 && return 1
    [[ "$(claude_watch_diagnostic_schedule_complete "$schedule" 120 1 50)" == 'idle|100|-1|-1' ]] || return 1

    [[ "$(target_timezone_for_state connected false false)" == "$REQUIRED_TIMEZONE" ]] || return 1
    [[ "$(target_timezone_for_state connected true false)" == "$HOME_TIMEZONE" ]] || return 1
    [[ "$(target_timezone_for_state connected true true)" == "$REQUIRED_TIMEZONE" ]] || return 1
    [[ "$(target_timezone_for_state disconnected false false)" == "$HOME_TIMEZONE" ]] || return 1
    [[ "$(target_timezone_for_state disconnected true false)" == "$HOME_TIMEZONE" ]] || return 1
    [[ "$(target_timezone_for_state disconnected true true)" == "$HOME_TIMEZONE" ]] || return 1
    target_timezone_for_state unknown false false >/dev/null 2>&1 && return 1
    [[ "$(timezone_action_for_authorization false)" == 'prompt' ]] || return 1
    [[ "$(timezone_action_for_authorization true)" == 'change' ]] || return 1
    timezone_action_for_authorization unknown >/dev/null 2>&1 && return 1
    vpn_state='unknown'
    vpn_misses=0
    vpn_grace_until=0
    update_vpn_state false
    [[ "$vpn_state" == 'unknown' ]] || return 1
    update_vpn_state false
    [[ "$vpn_state" == 'unknown' ]] || return 1
    update_vpn_state false
    [[ "$vpn_state" == 'disconnected' ]] || return 1
    update_vpn_state true
    [[ "$vpn_state" == 'connected' && $vpn_misses -eq 0 ]] || return 1
    update_vpn_state false
    update_vpn_state false
    [[ "$vpn_state" == 'connected' ]] || return 1
    update_vpn_state false
    [[ "$vpn_state" == 'disconnected' ]] || return 1
    vpn_state='connected'
    vpn_misses=0
    vpn_grace_until=$((SECONDS + 60))
    update_vpn_state false
    [[ "$vpn_state" == 'connected' && $vpn_misses -eq 0 ]] || return 1

    printf 'Claude Watch macOS self-test passed.\n'
}

# The test suite sources all process functions and replaces their small side
# effect wrappers.  It never enters the interactive monitor.
if [[ "${CLAUDE_WATCH_LIBRARY:-false}" == true ]]; then
    return 0 2>/dev/null || exit 0
fi

if ! claude_watch_validate_configuration; then
    printf 'Invalid Claude Watch timing configuration. Values must be positive integers.\n' >&2
    exit 2
fi
claude_watch_initialize_clock

if [[ "${1:-}" == '--self-test' ]]; then
    invoke_self_test
    exit $?
fi

timezone_enforcement=true
if [[ "${1:-}" == '--no-timezone' ]]; then
    timezone_enforcement=false
fi

printf '\033[?1049h\033[2J\033[H\033[?25l'

timezone_attempted_for=''
timezone_changed_to=''
timezone_change_failed=false
timezone_change_authorized=false
vpn_state='unknown'
vpn_misses=0
vpn_grace_until=0
iran_hold=false
last_termination_summary=''
CLAUDE_WATCH_NETWORK_GENERATION=0
CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_new)

while true; do
    printf '\033[H'

    refresh_claude_processes
    vpn=''
    raw_vpn_connected=false
    vpn_connected=false
    auto_killed=false
    auto_kill_reason=''
    timezone=$(get_timezone)
    timezone_ready=false
    timezone_synced=false
    timezone_target_known=false

    if [[ "$timezone" == "$REQUIRED_TIMEZONE" ]]; then
        timezone_ready=true
    fi

    CLAUDE_WATCH_NETWORK_GENERATION=$((CLAUDE_WATCH_NETWORK_GENERATION + 1))
    network_now=$(claude_watch_now_milliseconds)
    if ! claude_watch_collect_network_state "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION"; then
        CLAUDE_WATCH_VPN_OBSERVATION=$(claude_watch_network_observation_create vpn ERROR monitor observation-collection-failed \
            "$network_now" "$NETWORK_OBSERVATION_FRESH_MS" "$CLAUDE_WATCH_NETWORK_GENERATION")
    fi
    network_policy=$(claude_watch_network_policy_evaluate "$CLAUDE_WATCH_VPN_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    vpn_effective_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_VPN_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    if claude_watch_network_is_positive_vpn "$CLAUDE_WATCH_VPN_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION"; then
        raw_vpn_connected=true
        vpn_connected=true
        vpn=${CLAUDE_WATCH_VPN_MESSAGE:-legacy VPN candidate}
    fi
    update_vpn_state "$raw_vpn_connected"

    if [[ -n "$pids" ]]; then
        iran_hold=false
    fi

    claude_running=false
    [[ -n "$pids" ]] && claude_running=true
    if target_timezone=$(target_timezone_for_state "$vpn_state" "$iran_hold" "$claude_running"); then
        timezone_target_known=true
        if [[ "$target_timezone" == "$HOME_TIMEZONE" ]]; then
            target_timezone_name='Tehran'
        else
            target_timezone_name='New York'
        fi
    else
        target_timezone=''
        target_timezone_name=''
    fi

    if [[ "$timezone_target_known" == true && "$timezone" == "$target_timezone" ]]; then
        timezone_synced=true
        timezone_attempted_for=''
        timezone_change_failed=false
    fi

    # Only a fresh positive legacy signal permits the existing process policy;
    # unknown, stale, absent, and failed collection all remain fail-closed.
    if [[ -n "$pids" && "${network_policy%%|*}" == stop-process ]]; then
        kill_claude
        auto_killed=true
        auto_kill_reason="legacy VPN evidence is not positive (${network_policy#*|}; $CLAUDE_WATCH_TERMINATION_SUMMARY)"
        last_termination_summary="$CLAUDE_WATCH_TERMINATION_SUMMARY"
        refresh_claude_processes
    fi

    # Ask before requesting elevated access. Skipping disables this protection
    # for the current session and guarantees that sudo will not be called.
    if [[ "$timezone_enforcement" == true && "$timezone_target_known" == true && "$timezone_synced" == false && "$timezone_attempted_for" != "$target_timezone" ]]; then
        timezone_attempted_for="$target_timezone"
        timezone_action=$(timezone_action_for_authorization "$timezone_change_authorized")
        if [[ "$timezone_action" == 'prompt' ]]; then
            request_timezone_action "$target_timezone" "$target_timezone_name" "$timezone"
        fi
        case "$timezone_action" in
            skip)
                timezone_enforcement=false
                timezone_change_failed=false
                ;;
            exit)
                cleanup
                ;;
            change)
                # One explicit approval applies to automatic corrections for
                # the remainder of this monitor session.
                timezone_change_authorized=true
                if [[ -n "$pids" ]]; then
                    kill_claude
                    auto_killed=true
                    auto_kill_reason="time-zone protection requires $REQUIRED_TIMEZONE ($CLAUDE_WATCH_TERMINATION_SUMMARY)"
                    last_termination_summary="$CLAUDE_WATCH_TERMINATION_SUMMARY"
                    refresh_claude_processes
                fi
                if set_timezone "$target_timezone" "$target_timezone_name"; then
                    timezone=$(get_timezone)
                    timezone_synced=true
                    timezone_changed_to="$target_timezone"
                    timezone_change_failed=false
                    vpn_grace_until=$((SECONDS + VPN_POST_CHANGE_GRACE_SECONDS))
                    if [[ "$timezone" == "$REQUIRED_TIMEZONE" ]]; then
                        timezone_ready=true
                    else
                        timezone_ready=false
                    fi
                else
                    timezone=$(get_timezone)
                    timezone_change_failed=true
                fi
                ;;
        esac
    fi

    # If protected time-zone correction failed, newly opened Claude processes
    # remain blocked until the user retries or skips this protection.
    if [[ -n "$pids" && "$vpn_connected" == true && "$timezone_enforcement" == true && "$timezone_ready" == false ]]; then
        kill_claude
        auto_killed=true
        auto_kill_reason="the time zone is ${timezone:-unknown}, not $REQUIRED_TIMEZONE ($CLAUDE_WATCH_TERMINATION_SUMMARY)"
        last_termination_summary="$CLAUDE_WATCH_TERMINATION_SUMMARY"
        refresh_claude_processes
    fi

    render_status() {
    printf '\033[2K%b\n' "${BOLD}${CYAN}macOS Claude + VPN + Time Zone Monitor${RESET}"
    printf '\033[2KUpdated: %s  |  Refresh: %ss\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$REFRESH_SECONDS"
    printf '\033[2K\n'

    if [[ -n "$pids" ]]; then
        process_count=$(printf '%s\n' "$pids" | wc -l | tr -d ' ')
        if [[ "$vpn_connected" == true && ("$timezone_enforcement" == false || "$timezone_ready" == true) ]]; then
            claude_color="$YELLOW"
        else
            claude_color="$RED"
        fi

        if [[ "$process_count" -eq 1 ]]; then
            printf '\033[2K%b\n' "${claude_color}${BOLD}CLAUDE IS RUNNING: 1 process${RESET}"
        else
            printf '\033[2K%b\n' "${claude_color}${BOLD}CLAUDE IS RUNNING: ${process_count} processes${RESET}"
        fi
    else
        printf '\033[2K%b\n' "${GREEN}No Claude processes are running.${RESET}"
    fi

    unknown_process_count=$(claude_watch_count_records "$unknown_processes")
    if [[ "$unknown_process_count" -gt 0 ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}PROCESS IDENTIFICATION: ${unknown_process_count} plausible Claude process(es) are unverified and will not be terminated.${RESET}"
    fi

    if [[ "$auto_killed" == true ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}Claude was automatically stopped because ${auto_kill_reason}.${RESET}"
    elif [[ -n "$last_termination_summary" ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}Last verified stop result: ${last_termination_summary}.${RESET}"
    fi

    printf '\033[2K\n'
    if [[ "$raw_vpn_connected" == true ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}VPN: Legacy candidate (${vpn}) — not verified; no network enforcement${RESET}"
    elif [[ "$vpn_effective_status" == ERROR ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}VPN: Legacy detection error — Claude process stop is armed; no network enforcement${RESET}"
    elif [[ "$vpn_effective_status" == STALE ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}VPN: Stale observation — Claude process stop is armed; no network enforcement${RESET}"
    elif [[ "$vpn_state" != 'disconnected' ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}VPN: Rechecking (${vpn_misses}/${VPN_DISCONNECT_CONFIRMATIONS}) — Claude blocked; time zone unchanged${RESET}"
    else
        printf '\033[2K%b\n' "${RED}${BOLD}VPN: Not connected — Claude auto-kill is armed${RESET}"
    fi

    if [[ "$timezone_enforcement" == false ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}TIME ZONE: ${timezone:-Unknown} — protection skipped for this session${RESET}"
    elif [[ "$timezone_target_known" == false ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}TIME ZONE: ${timezone:-Unknown} — waiting for stable VPN state${RESET}"
    elif [[ "$timezone_synced" == true ]]; then
        printf '\033[2K%b\n' "${GREEN}${BOLD}TIME ZONE: ${timezone}${RESET}"
    else
        printf '\033[2K%b\n' "${RED}${BOLD}TIME ZONE: ${timezone:-Unknown} — expected ${target_timezone}${RESET}"
    fi

    if [[ "$timezone_change_failed" == true ]]; then
        if [[ "$target_timezone" == "$HOME_TIMEZONE" && -z "$pids" ]]; then
            printf '\033[2K%b\n' "${RED}${BOLD}Time zone change failed. Press [i] to retry restoring Iran.${RESET}"
        else
            printf '\033[2K%b\n' "${RED}${BOLD}Time zone change failed. Claude remains blocked; press [t] to retry.${RESET}"
        fi
    elif [[ "$vpn_connected" == true && "$timezone_enforcement" == true && "$iran_hold" == true && "$timezone_synced" == true && -z "$pids" ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}STANDBY: Iran time is restored. Press [t] to prepare New York before opening Claude.${RESET}"
    elif [[ "$vpn_connected" == true && "$timezone_enforcement" == false ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}READY: Legacy VPN candidate detected. Time-zone protection is disabled; tunnel connectivity is not verified.${RESET}"
    elif [[ "$vpn_connected" == true && "$timezone_ready" == true ]]; then
        if [[ "$timezone_changed_to" == "$REQUIRED_TIMEZONE" ]]; then
            printf '\033[2K%b\n' "${GREEN}${BOLD}READY: Time zone changed to New York. You can open Claude now.${RESET}"
        else
            printf '\033[2K%b\n' "${YELLOW}${BOLD}READY: Legacy VPN candidate and New York time zone observed. Tunnel connectivity is not verified.${RESET}"
        fi
    elif [[ "$vpn_connected" == false && "$timezone_enforcement" == false ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}PROCESS POLICY: Legacy VPN evidence is not positive. Claude is stopped; network traffic is not blocked.${RESET}"
    elif [[ "$vpn_connected" == false && "$timezone_synced" == true ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}PROCESS POLICY: Tehran time is restored; Claude is stopped until a legacy VPN candidate appears.${RESET}"
    else
        printf '\033[2K\n'
    fi

    printf '\033[2K\n'
    if [[ -z "$pids" ]]; then
        printf '\033[2K%s\n' 'Options: [k] Kill   [t] Prepare New York   [i] Restore Iran   [x] Exit'
    else
        printf '\033[2K%s\n' 'Options: [k] Kill   [t] Prepare New York   [x] Exit'
    fi
    printf '\033[2K%s' 'Choice (monitor keeps refreshing): '
    printf '\033[J'
    }
    render_status

    if [[ ! -t 0 ]]; then
        sleep "$REFRESH_SECONDS"
        continue
    fi

    choice=''
    if IFS= read -r -s -n 1 -t "$REFRESH_SECONDS" choice; then
        case "$choice" in
            k|K)
                kill_claude
                last_termination_summary="$CLAUDE_WATCH_TERMINATION_SUMMARY"
                ;;
            t|T)
                timezone_enforcement=true
                iran_hold=false
                timezone_attempted_for=''
                timezone_changed_to=''
                ;;
            i|I)
                if [[ -z "$pids" ]]; then
                    timezone_enforcement=true
                    iran_hold=true
                    timezone_attempted_for=''
                    timezone_changed_to=''
                fi
                ;;
            x|X|q|Q) cleanup ;;
        esac
    fi
done
