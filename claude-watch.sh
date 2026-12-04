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
NETWORK_DIAGNOSTIC_TIMEOUT_MS=${CLAUDE_WATCH_DIAGNOSTIC_TIMEOUT_MS:-5000}
NETWORK_DIAGNOSTIC_PROBE_TIMEOUT_MS=${CLAUDE_WATCH_DIAGNOSTIC_PROBE_TIMEOUT_MS:-1000}
NETWORK_RECONCILIATION_INTERVAL_MS=${CLAUDE_WATCH_NETWORK_RECONCILIATION_MS:-5000}
NETWORK_EVENT_DEBOUNCE_MS=${CLAUDE_WATCH_NETWORK_EVENT_DEBOUNCE_MS:-250}
MACOS_EVENT_MONITOR=${CLAUDE_WATCH_MACOS_EVENT_MONITOR:-auto}
HTTPS_PROBES=${CLAUDE_WATCH_HTTPS_PROBES:-'clients3.google.com|/generate_204|204,www.cloudflare.com|/cdn-cgi/trace|200'}
PUBLIC_IP_MONITORING=${CLAUDE_WATCH_PUBLIC_IP_MONITORING:-disabled}
PUBLIC_IP_INTERVAL_MS=${CLAUDE_WATCH_PUBLIC_IP_INTERVAL_MS:-300000}
PUBLIC_IP_TIMEOUT_MS=${CLAUDE_WATCH_PUBLIC_IP_TIMEOUT_MS:-3000}
PUBLIC_IP_RETRY_LIMIT=${CLAUDE_WATCH_PUBLIC_IP_RETRY_LIMIT:-1}
PUBLIC_IPV4_ENDPOINTS=${CLAUDE_WATCH_PUBLIC_IPV4_ENDPOINTS:-'https://api.ipify.org'}
PUBLIC_IPV6_ENDPOINTS=${CLAUDE_WATCH_PUBLIC_IPV6_ENDPOINTS:-'https://api6.ipify.org'}
QUALITY_MONITORING=${CLAUDE_WATCH_QUALITY_MONITORING:-disabled}
QUALITY_INTERVAL_MS=${CLAUDE_WATCH_QUALITY_INTERVAL_MS:-30000}
QUALITY_TIMEOUT_MS=${CLAUDE_WATCH_QUALITY_TIMEOUT_MS:-5000}
QUALITY_PROBE_TIMEOUT_MS=${CLAUDE_WATCH_QUALITY_PROBE_TIMEOUT_MS:-1000}
QUALITY_SAMPLE_COUNT=${CLAUDE_WATCH_QUALITY_SAMPLE_COUNT:-4}
QUALITY_MINIMUM_SAMPLES=${CLAUDE_WATCH_QUALITY_MINIMUM_SAMPLES:-3}
QUALITY_IPV4_DESTINATION=${CLAUDE_WATCH_QUALITY_IPV4_DESTINATION:-1.1.1.1}
QUALITY_IPV6_DESTINATION=${CLAUDE_WATCH_QUALITY_IPV6_DESTINATION:-2606:4700:4700::1111}
QUALITY_GOOD_RTT_MS=${CLAUDE_WATCH_QUALITY_GOOD_RTT_MS:-100}
QUALITY_GOOD_JITTER_MS=${CLAUDE_WATCH_QUALITY_GOOD_JITTER_MS:-40}
QUALITY_GOOD_LOSS_PERCENT=${CLAUDE_WATCH_QUALITY_GOOD_LOSS_PERCENT:-5}
QUALITY_FAIR_RTT_MS=${CLAUDE_WATCH_QUALITY_FAIR_RTT_MS:-200}
QUALITY_FAIR_JITTER_MS=${CLAUDE_WATCH_QUALITY_FAIR_JITTER_MS:-80}
QUALITY_FAIR_LOSS_PERCENT=${CLAUDE_WATCH_QUALITY_FAIR_LOSS_PERCENT:-20}
VPN_INTERFACE=${CLAUDE_WATCH_VPN_INTERFACE:-}
IPV6_POLICY=${CLAUDE_WATCH_IPV6_POLICY:-required}
ROUTE_DESTINATIONS_IPV4=${CLAUDE_WATCH_ROUTE_DESTINATIONS_IPV4:-'1.1.1.1,8.8.8.8'}
ROUTE_DESTINATIONS_IPV6=${CLAUDE_WATCH_ROUTE_DESTINATIONS_IPV6:-'2606:4700:4700::1111,2001:4860:4860::8888'}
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
    if [[ -n "${CLAUDE_WATCH_DIAGNOSTIC_PID:-}" ]] && kill -0 "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null; then
        kill -TERM "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
        wait "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
    fi
    claude_watch_cleanup_diagnostic_workspace
    claude_watch_cleanup_lifecycle_monitor
    printf '\033[?25h\033[?1049l%bMonitor stopped.%b\n' "$CYAN" "$RESET"
    stty echo 2>/dev/null || true
    exit 0
}

claude_watch_cleanup_diagnostic_workspace() {
    local workspace="${CLAUDE_WATCH_DIAGNOSTIC_DIR:-}"
    case "$workspace" in
        "${TMPDIR:-/tmp}"/claude-watch-diagnostic.*)
            rm -f "$workspace/result" 2>/dev/null || true
            rmdir "$workspace" 2>/dev/null || true
            ;;
    esac
    CLAUDE_WATCH_DIAGNOSTIC_DIR=''
}

claude_watch_validate_configuration() {
    claude_watch_network_nonnegative_integer "$REFRESH_SECONDS" && (( REFRESH_SECONDS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_OBSERVATION_FRESH_MS" && (( NETWORK_OBSERVATION_FRESH_MS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_DIAGNOSTIC_INTERVAL_MS" && (( NETWORK_DIAGNOSTIC_INTERVAL_MS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_DIAGNOSTIC_TIMEOUT_MS" && (( NETWORK_DIAGNOSTIC_TIMEOUT_MS > 0 )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_DIAGNOSTIC_PROBE_TIMEOUT_MS" && (( NETWORK_DIAGNOSTIC_PROBE_TIMEOUT_MS > 0 && NETWORK_DIAGNOSTIC_PROBE_TIMEOUT_MS <= NETWORK_DIAGNOSTIC_TIMEOUT_MS )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_RECONCILIATION_INTERVAL_MS" && (( NETWORK_RECONCILIATION_INTERVAL_MS >= 1000 && NETWORK_RECONCILIATION_INTERVAL_MS <= 300000 )) || return 1
    (( REFRESH_SECONDS * 1000 <= NETWORK_RECONCILIATION_INTERVAL_MS )) || return 1
    claude_watch_network_nonnegative_integer "$NETWORK_EVENT_DEBOUNCE_MS" && (( NETWORK_EVENT_DEBOUNCE_MS <= NETWORK_RECONCILIATION_INTERVAL_MS )) || return 1
    [[ "$MACOS_EVENT_MONITOR" == auto || "$MACOS_EVENT_MONITOR" == disabled ]] || return 1
    [[ "$HTTPS_PROBES" =~ ^[A-Za-z0-9.,\|/_~?=%-]+$ ]] || return 1
    [[ "$PUBLIC_IP_MONITORING" == disabled || "$PUBLIC_IP_MONITORING" == enabled ]] || return 1
    claude_watch_network_nonnegative_integer "$PUBLIC_IP_INTERVAL_MS" && (( PUBLIC_IP_INTERVAL_MS >= 30000 )) || return 1
    claude_watch_network_nonnegative_integer "$PUBLIC_IP_TIMEOUT_MS" && (( PUBLIC_IP_TIMEOUT_MS > 0 && PUBLIC_IP_TIMEOUT_MS <= PUBLIC_IP_INTERVAL_MS )) || return 1
    claude_watch_network_nonnegative_integer "$PUBLIC_IP_RETRY_LIMIT" && (( PUBLIC_IP_RETRY_LIMIT <= 3 )) || return 1
    claude_watch_public_ip_endpoint_list_is_valid "$PUBLIC_IPV4_ENDPOINTS" || return 1
    claude_watch_public_ip_endpoint_list_is_valid "$PUBLIC_IPV6_ENDPOINTS" || return 1
    [[ "$QUALITY_MONITORING" == disabled || "$QUALITY_MONITORING" == enabled ]] || return 1
    claude_watch_network_nonnegative_integer "$QUALITY_INTERVAL_MS" && (( QUALITY_INTERVAL_MS >= 30000 )) || return 1
    claude_watch_network_nonnegative_integer "$QUALITY_TIMEOUT_MS" && (( QUALITY_TIMEOUT_MS > 0 && QUALITY_TIMEOUT_MS <= QUALITY_INTERVAL_MS )) || return 1
    claude_watch_network_nonnegative_integer "$QUALITY_PROBE_TIMEOUT_MS" && (( QUALITY_PROBE_TIMEOUT_MS > 0 && QUALITY_PROBE_TIMEOUT_MS <= QUALITY_TIMEOUT_MS )) || return 1
    claude_watch_network_nonnegative_integer "$QUALITY_SAMPLE_COUNT" && (( QUALITY_SAMPLE_COUNT >= 3 && QUALITY_SAMPLE_COUNT <= 10 )) || return 1
    claude_watch_network_nonnegative_integer "$QUALITY_MINIMUM_SAMPLES" && (( QUALITY_MINIMUM_SAMPLES >= 3 && QUALITY_MINIMUM_SAMPLES <= QUALITY_SAMPLE_COUNT )) || return 1
    claude_watch_quality_destination_is_valid ipv4 "$QUALITY_IPV4_DESTINATION" || return 1
    claude_watch_quality_destination_is_valid ipv6 "$QUALITY_IPV6_DESTINATION" || return 1
    for quality_threshold in "$QUALITY_GOOD_RTT_MS" "$QUALITY_GOOD_JITTER_MS" "$QUALITY_GOOD_LOSS_PERCENT" "$QUALITY_FAIR_RTT_MS" "$QUALITY_FAIR_JITTER_MS" "$QUALITY_FAIR_LOSS_PERCENT"; do claude_watch_network_nonnegative_integer "$quality_threshold" || return 1; done
    (( QUALITY_GOOD_RTT_MS <= QUALITY_FAIR_RTT_MS && QUALITY_GOOD_JITTER_MS <= QUALITY_FAIR_JITTER_MS && QUALITY_GOOD_LOSS_PERCENT <= QUALITY_FAIR_LOSS_PERCENT )) || return 1
    [[ "$IPV6_POLICY" == required || "$IPV6_POLICY" == disabled ]] || return 1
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

# The Phase 10 observer uses only documented SystemConfiguration Dynamic Store
# callbacks.  It emits the generic token `network-event`; raw keys and values
# never cross this process boundary.  If the optional local build cannot run,
# reconciliation remains active and the failure is represented explicitly.
claude_watch_cleanup_lifecycle_monitor() {
    if [[ -n "${CLAUDE_WATCH_LIFECYCLE_MONITOR_PID:-}" ]] && kill -0 "$CLAUDE_WATCH_LIFECYCLE_MONITOR_PID" 2>/dev/null; then
        kill -TERM "$CLAUDE_WATCH_LIFECYCLE_MONITOR_PID" 2>/dev/null || true
        wait "$CLAUDE_WATCH_LIFECYCLE_MONITOR_PID" 2>/dev/null || true
    fi
    CLAUDE_WATCH_LIFECYCLE_MONITOR_PID=''
    case "${CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR:-}" in
        "${TMPDIR:-/tmp}"/claude-watch-lifecycle.*)
            rm -f "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/monitor" "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events" 2>/dev/null || true
            rmdir "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR" 2>/dev/null || true
            ;;
    esac
    CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR=''
}

claude_watch_start_lifecycle_monitor() {
    local monitor_source monitor_binary
    [[ "$MACOS_EVENT_MONITOR" == auto ]] || return 0
    [[ -z "${CLAUDE_WATCH_LIFECYCLE_MONITOR_PID:-}" ]] || return 0
    command -v clang >/dev/null 2>&1 || return 1
    monitor_source="$SCRIPT_DIR/native/macos/claude-watch-lifecycle-monitor.c"
    [[ -r "$monitor_source" ]] || return 1
    umask 077
    CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR=$(mktemp -d "${TMPDIR:-/tmp}/claude-watch-lifecycle.XXXXXX") || return 1
    monitor_binary="$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/monitor"
    if ! clang -std=c11 -Wall -Wextra -Werror -framework SystemConfiguration -framework CoreFoundation -framework IOKit \
        "$monitor_source" -o "$monitor_binary" >/dev/null 2>&1; then
        claude_watch_cleanup_lifecycle_monitor
        return 1
    fi
    : > "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events"
    "$monitor_binary" >> "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events" 2>/dev/null &
    CLAUDE_WATCH_LIFECYCLE_MONITOR_PID=$!
}

claude_watch_poll_lifecycle_monitor() {
    local lifecycle_event
    [[ "$MACOS_EVENT_MONITOR" == auto ]] || return 0
    if [[ -z "${CLAUDE_WATCH_LIFECYCLE_MONITOR_PID:-}" ]]; then
        if [[ "${CLAUDE_WATCH_LIFECYCLE_MONITOR_START_FAILED:-false}" == true && "${CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED:-false}" != true ]]; then
            CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED=true
            printf 'monitor-subscription-failed'
        fi
        return 0
    fi
    if ! kill -0 "$CLAUDE_WATCH_LIFECYCLE_MONITOR_PID" 2>/dev/null; then
        wait "$CLAUDE_WATCH_LIFECYCLE_MONITOR_PID" 2>/dev/null || true
        claude_watch_cleanup_lifecycle_monitor
        if [[ "${CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED:-false}" != true ]]; then
            CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED=true
            printf 'monitor-subscription-failed'
        fi
        return 0
    fi
    CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED=false
    if [[ -s "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events" ]]; then
        # The helper can write only the fixed token. Clearing a concurrent
        # second token can at worst defer its hint to reconciliation; it cannot
        # authorize traffic or preserve an obsolete observation.
        if grep -F -x 'resume-event' "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events" >/dev/null 2>&1; then
            lifecycle_event='resume-detected'
        else
            lifecycle_event='network-event'
        fi
        : > "$CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR/events"
        printf '%s' "$lifecycle_event"
    fi
}

# Start the optional compiler-backed observer only after the synchronous
# process-policy decision for this refresh. A missing compiler can therefore
# never delay the restrictive path; the next refresh reports the failure and
# reconciliation remains active.
claude_watch_ensure_lifecycle_monitor() {
    [[ "$MACOS_EVENT_MONITOR" == auto ]] || return 0
    [[ -n "${CLAUDE_WATCH_LIFECYCLE_MONITOR_PID:-}" ]] && return 0
    if claude_watch_start_lifecycle_monitor; then
        CLAUDE_WATCH_LIFECYCLE_MONITOR_START_FAILED=false
    else
        CLAUDE_WATCH_LIFECYCLE_MONITOR_START_FAILED=true
    fi
}

claude_watch_invalidate_network_evidence() {
    local now="$1" generation="$2" reason="$3"
    CLAUDE_WATCH_VPN_OBSERVATION=$(claude_watch_network_observation_create vpn UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_ROUTING_OBSERVATION=$(claude_watch_network_observation_create routing UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_INTERNET_OBSERVATION=$(claude_watch_network_observation_create internet UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_DNS_OBSERVATION=$(claude_watch_network_observation_create dns UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_QUALITY_OBSERVATION=$(claude_watch_network_observation_create quality UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_QUALITY_IPV4_OBSERVATION=$(claude_watch_quality_observation_create ipv4 "$QUALITY_IPV4_DESTINATION" icmp-echo UNKNOWN UNKNOWN UNKNOWN 0 0 0 0 0 - - - 0 "$now" 0 "$generation" "$reason") || return 1
    CLAUDE_WATCH_QUALITY_IPV6_OBSERVATION=$(claude_watch_quality_observation_create ipv6 "$QUALITY_IPV6_DESTINATION" icmp-echo UNKNOWN UNKNOWN UNKNOWN 0 0 0 0 0 - - - 0 "$now" 0 "$generation" "$reason") || return 1
    CLAUDE_WATCH_DNS_CONFIGURATION_OBSERVATION=$(claude_watch_network_observation_create dns UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_DNS_LEAK_OBSERVATION=$(claude_watch_network_observation_create dns UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_TRAFFIC_OBSERVATION=$(claude_watch_network_observation_create traffic UNKNOWN phase-10 "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION=$(claude_watch_public_ip_observation_mark_unavailable "$CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION" STALE "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_PUBLIC_IPV6_OBSERVATION=$(claude_watch_public_ip_observation_mark_unavailable "$CLAUDE_WATCH_PUBLIC_IPV6_OBSERVATION" STALE "$reason" "$now" 0 "$generation") || return 1
    CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_cancel "$CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE") || return 1
    if [[ -n "${CLAUDE_WATCH_DIAGNOSTIC_PID:-}" ]] && kill -0 "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null; then
        kill -TERM "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
        wait "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
    fi
    CLAUDE_WATCH_DIAGNOSTIC_PID=''
    claude_watch_cleanup_diagnostic_workspace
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

    # Every call site uses one of these private accumulator variables. Keep
    # that contract explicit and avoid eval so record metadata is never
    # interpreted as shell syntax.
    case "$variable_name" in
        CLAUDE_WATCH_UNKNOWN_PROCESSES|CLAUDE_WATCH_CONFIRMED_PROCESSES|\
        desktop_records|helper_candidates|requested_records|force_records)
            ;;
        *) return 1 ;;
    esac

    current_value="${!variable_name}"
    if [[ -n "$current_value" ]]; then
        printf -v "$variable_name" '%s\n%s' "$current_value" "$record"
    else
        printf -v "$variable_name" '%s' "$record"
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

claude_watch_macos_route_get() {
    local family="$1"
    local destination="$2"
    if [[ "$family" == ipv4 ]]; then
        route -n get -inet "$destination" 2>&1
    else
        route -n get -inet6 "$destination" 2>&1
    fi
}

claude_watch_macos_interface_output() {
    ifconfig "$1" 2>&1
}

claude_watch_parse_dns_servers() {
    sed -nE 's/^[[:space:]]*nameserver\[[0-9]+\][[:space:]]*:[[:space:]]*([0-9A-Fa-f:.]+).*$/\1/p' | sort -u
}

claude_watch_parse_system_dns_addresses() {
    sed -nE 's/^[[:space:]]*ip_address:[[:space:]]*([0-9A-Fa-f:.]+).*$/\1/p' | sort -u
}

claude_watch_milliseconds_to_timeout_seconds() {
    local milliseconds="$1"
    claude_watch_network_nonnegative_integer "$milliseconds" || return 1
    (( milliseconds > 0 )) || return 1
    printf '%s' "$(( (milliseconds + 999) / 1000 ))"
}

# macOS has no portable timeout(1). This tiny Perl supervisor preserves a
# bounded child lifetime without interpolating any command text through a shell.
claude_watch_run_bounded() {
    local timeout_seconds="$1"
    shift
    perl -e '
        $seconds = shift @ARGV;
        $pid = fork(); defined $pid or exit 125;
        if (!$pid) { exec @ARGV; exit 127; }
        $SIG{ALRM} = sub { kill "TERM", $pid; select undef, undef, undef, 0.1; kill "KILL", $pid; waitpid($pid, 0); exit 124; };
        alarm $seconds; waitpid($pid, 0); exit($? >> 8);
    ' "$timeout_seconds" "$@"
}

claude_watch_route_destination_matches_interface() {
    local family="$1"
    local destination="$2"
    local interface="$3"
    local output routed_interface
    output=$(claude_watch_macos_route_get "$family" "$destination") || return 1
    routed_interface=$(printf '%s\n' "$output" | claude_watch_parse_route_get_interface)
    [[ "$routed_interface" == "$interface" ]]
}

# The worker uses only a privacy-minimal pair of configured HTTPS GETs. It
# refuses proxy-configured sessions rather than bypassing them, pins each HTTPS
# connection to the system-resolved, route-checked address, and leaves TLS
# verification enabled. Its sole stdout is a validated classification record.
claude_watch_macos_connectivity_worker() {
    local interface="$1"
    local probe_timeout_seconds dns_servers server host path expected addresses address family
    local ip_success=0 ip_attempted=0 dns_success=0 dns_attempted=0 https_success=0 https_attempted=0 https_failure=none
    local proxy_value status probe probes candidate

    probe_timeout_seconds=$(claude_watch_milliseconds_to_timeout_seconds "$NETWORK_DIAGNOSTIC_PROBE_TIMEOUT_MS") || return 1
    for proxy_value in "${HTTPS_PROXY:-}" "${https_proxy:-}" "${ALL_PROXY:-}" "${all_proxy:-}"; do
        if [[ -n "$proxy_value" ]]; then
            claude_watch_connectivity_classify VERIFIED VERIFIED 0 0 0 0 0 0 proxy
            return 0
        fi
    done
    command -v curl >/dev/null 2>&1 && command -v dscacheutil >/dev/null 2>&1 && command -v nc >/dev/null 2>&1 || {
        claude_watch_connectivity_classify VERIFIED VERIFIED 0 0 0 0 0 0 unavailable
        return 0
    }

    dns_servers=$(scutil --dns 2>/dev/null | claude_watch_parse_dns_servers)
    [[ -n "$dns_servers" ]] || { claude_watch_connectivity_classify VERIFIED VERIFIED 0 0 0 0 0 0 unavailable; return 0; }
    while IFS= read -r server; do
        [[ -n "$server" ]] || continue
        case "$server" in *:*) family=ipv6 ;; *) family=ipv4 ;; esac
        claude_watch_route_destination_matches_interface "$family" "$server" "$interface" || {
            claude_watch_connectivity_classify UNKNOWN VERIFIED 0 0 0 0 0 0 none
            return 0
        }
    done <<EOF
$dns_servers
EOF

    probes=$(printf '%s' "$HTTPS_PROBES" | tr ',' '\n')
    while IFS='|' read -r host path expected; do
        [[ "$host" =~ ^[A-Za-z0-9.-]+$ && "$path" =~ ^/[A-Za-z0-9/_~.?=%-]*$ && "$expected" =~ ^[0-9]{3}$ ]] || continue
        dns_attempted=$((dns_attempted + 1))
        addresses=$(claude_watch_run_bounded "$probe_timeout_seconds" dscacheutil -q host -a name "$host" 2>/dev/null | claude_watch_parse_system_dns_addresses)
        if [[ -z "$addresses" ]]; then
            https_failure=timeout
            continue
        fi
        dns_success=$((dns_success + 1))
        address=''
        while IFS= read -r candidate; do
            [[ -n "$candidate" ]] || continue
            case "$candidate" in *:*) family=ipv6 ;; *) family=ipv4 ;; esac
            if claude_watch_route_destination_matches_interface "$family" "$candidate" "$interface"; then
                address="$candidate"
                break
            fi
        done <<EOF
$addresses
EOF
        [[ -n "$address" ]] || { https_failure=endpoint; continue; }
        ip_attempted=$((ip_attempted + 1))
        if claude_watch_run_bounded "$probe_timeout_seconds" nc -G "$probe_timeout_seconds" -z "$address" 443 >/dev/null 2>&1; then
            ip_success=$((ip_success + 1))
        else
            https_failure=timeout
            continue
        fi
        https_attempted=$((https_attempted + 1))
        status=$(claude_watch_run_bounded "$probe_timeout_seconds" curl --silent --show-error --output /dev/null --write-out '%{http_code}' --proto '=https' --tlsv1.2 --connect-timeout "$probe_timeout_seconds" --max-time "$probe_timeout_seconds" --resolve "$host:443:$address" "https://$host$path" 2>/dev/null)
        if [[ "$status" == "$expected" ]]; then
            https_success=$((https_success + 1))
        elif [[ -z "$status" ]]; then
            https_failure=tls
        else
            https_failure=endpoint
        fi
    done <<EOF
$probes
EOF

    claude_watch_connectivity_classify VERIFIED VERIFIED "$ip_success" "$ip_attempted" "$dns_success" "$dns_attempted" "$https_success" "$https_attempted" "$https_failure"
}

claude_watch_set_vpn_observation() {
    # Preserve sibling routing evidence in the current shell.  Command
    # substitution would run the collector in a subshell and silently discard
    # that evidence, so callers consume this explicit state assignment.
    CLAUDE_WATCH_VPN_OBSERVATION=$(claude_watch_network_observation_create vpn "$1" "$2" "$3" "$4" "$NETWORK_OBSERVATION_FRESH_MS" "$5")
}

claude_watch_set_routing_observation() {
    CLAUDE_WATCH_ROUTING_OBSERVATION=$(claude_watch_network_observation_create routing "$1" "$2" "$3" "$4" "$NETWORK_OBSERVATION_FRESH_MS" "$5")
}

claude_watch_verify_policy_destinations() {
    local family="$1"
    local destinations="$2"
    local interface="$3"
    local destination output routed_interface

    printf '%s' "$destinations" | tr ',' '\n' | while IFS= read -r destination; do
        [[ "$destination" =~ ^[0-9A-Fa-f:.]+$ ]] || exit 1
        output=$(claude_watch_macos_route_get "$family" "$destination") || exit 1
        routed_interface=$(printf '%s\n' "$output" | claude_watch_parse_route_get_interface)
        [[ "$routed_interface" == "$interface" ]] || exit 1
    done
}

claude_watch_collect_vpn_observation() {
    local now="$1"
    local generation="$2"
    local profile_output nwi_output route4_output route6_output interface_output
    local connected_service nwi_interfaces route4_records route6_records route_candidates
    local selected_interface ipv4_coverage ipv6_coverage profile_candidate=false

    CLAUDE_WATCH_VPN_DIAGNOSTIC=''
    CLAUDE_WATCH_VPN_MESSAGE=''
    claude_watch_set_routing_observation UNKNOWN routing route-collection-pending "$now" "$generation"

    # Connected profiles and tunnel-shaped names are candidates only.  macOS
    # does not expose a documented stable profile-to-utun identifier here, so
    # route/interface identity is the evidence boundary.
    if profile_output=$(scutil --nc list 2>&1); then
        connected_service=$(printf '%s\n' "$profile_output" | claude_watch_parse_connected_services)
        if [[ -n "$connected_service" ]]; then
            profile_candidate=true
        fi
    else
        CLAUDE_WATCH_VPN_DIAGNOSTIC='scutil-nc-command-failed'
    fi

    nwi_output=$(scutil --nwi 2>&1) || {
        claude_watch_set_vpn_observation ERROR scutil-nwi interface-evidence-unavailable "$now" "$generation"
        return 0
    }
    route4_output=$(netstat -rn -f inet 2>&1) || {
        claude_watch_set_vpn_observation ERROR netstat ipv4-route-evidence-unavailable "$now" "$generation"
        claude_watch_set_routing_observation ERROR netstat ipv4-route-evidence-unavailable "$now" "$generation"
        return 0
    }
    route6_output=$(netstat -rn -f inet6 2>&1) || {
        if [[ "$IPV6_POLICY" != disabled ]]; then
            claude_watch_set_vpn_observation ERROR netstat ipv6-route-evidence-unavailable "$now" "$generation"
            claude_watch_set_routing_observation ERROR netstat ipv6-route-evidence-unavailable "$now" "$generation"
            return 0
        fi
        route6_output=''
    }

    nwi_interfaces=$(printf '%s\n' "$nwi_output" | claude_watch_parse_nwi_tunnels | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    route4_records=$(printf '%s\n' "$route4_output" | claude_watch_parse_route_interfaces)
    route6_records=$(printf '%s\n' "$route6_output" | claude_watch_parse_route_interfaces)
    route_candidates=$(printf '%s\n%s\n' "$route4_records" "$route6_records" | awk -F '|' '$2 ~ /^(utun|tun|tap|ppp|ipsec)[0-9._-]*$/ { print $2 }')
    if ! selected_interface=$(claude_watch_select_vpn_interface "$(printf '%s\n%s\n' "$nwi_interfaces" "$route_candidates")" "$VPN_INTERFACE"); then
        if [[ -n "$VPN_INTERFACE" ]]; then
            claude_watch_set_vpn_observation UNKNOWN routing explicit-interface-not-candidate "$now" "$generation"
            claude_watch_set_routing_observation UNKNOWN routing explicit-interface-not-candidate "$now" "$generation"
        elif [[ -n "$nwi_interfaces$route_candidates" ]]; then
            claude_watch_set_vpn_observation UNKNOWN routing ambiguous-tunnel-identity "$now" "$generation"
            claude_watch_set_routing_observation UNKNOWN routing ambiguous-tunnel-identity "$now" "$generation"
        elif [[ "$profile_candidate" == true ]]; then
            claude_watch_set_vpn_observation CANDIDATE scutil-nc profile-not-route-correlated "$now" "$generation"
            claude_watch_set_routing_observation UNKNOWN routing no-tunnel-interface "$now" "$generation"
        else
            claude_watch_set_vpn_observation ABSENT routing no-vpn-candidate "$now" "$generation"
            claude_watch_set_routing_observation ABSENT routing no-tunnel-interface "$now" "$generation"
        fi
        return 0
    fi

    interface_output=$(claude_watch_macos_interface_output "$selected_interface") || {
        claude_watch_set_vpn_observation UNKNOWN ifconfig interface-state-unavailable "$now" "$generation"
        claude_watch_set_routing_observation UNKNOWN routing interface-state-unavailable "$now" "$generation"
        return 0
    }
    if ! printf '%s\n' "$interface_output" | claude_watch_interface_is_operational; then
        claude_watch_set_vpn_observation CANDIDATE ifconfig interface-not-operational "$now" "$generation"
        claude_watch_set_routing_observation UNKNOWN routing interface-not-operational "$now" "$generation"
        return 0
    fi

    ipv4_coverage=$(claude_watch_route_coverage_for_interface "$route4_records" ipv4 "$selected_interface")
    ipv6_coverage=$(claude_watch_route_coverage_for_interface "$route6_records" ipv6 "$selected_interface")
    claude_watch_set_routing_observation CANDIDATE netstat route-coverage-pending "$now" "$generation"
    if [[ "$ipv4_coverage" == missing || "$ipv4_coverage" == physical-fallback ]]; then
        claude_watch_set_vpn_observation CANDIDATE netstat ipv4-route-not-tunnel "$now" "$generation"
        claude_watch_set_routing_observation CANDIDATE netstat ipv4-route-not-tunnel "$now" "$generation"
        return 0
    fi
    if [[ "$IPV6_POLICY" == required && "$ipv6_coverage" != default ]]; then
        claude_watch_set_vpn_observation CANDIDATE netstat ipv6-route-not-tunnel "$now" "$generation"
        claude_watch_set_routing_observation CANDIDATE netstat ipv6-route-not-tunnel "$now" "$generation"
        return 0
    fi

    # Destination lookups detect table selection that conflicts with the
    # summary routes. They are read-only samples, not proof of all traffic.
    if ! claude_watch_verify_policy_destinations ipv4 "$ROUTE_DESTINATIONS_IPV4" "$selected_interface" ||
       [[ "$IPV6_POLICY" == required ]] && ! claude_watch_verify_policy_destinations ipv6 "$ROUTE_DESTINATIONS_IPV6" "$selected_interface"; then
        claude_watch_set_vpn_observation UNKNOWN route-get destination-policy-not-tunnel "$now" "$generation"
        claude_watch_set_routing_observation UNKNOWN route-get destination-policy-not-tunnel "$now" "$generation"
        return 0
    fi

    CLAUDE_WATCH_VPN_MESSAGE="route-verified $selected_interface (IPv4 $ipv4_coverage; IPv6 ${IPV6_POLICY})"
    CLAUDE_WATCH_VPN_INTERFACE_OBSERVED="$selected_interface"
    claude_watch_set_routing_observation VERIFIED netstat route-correlated "$now" "$generation"
    claude_watch_set_vpn_observation VERIFIED routing route-interface-correlated "$now" "$generation"
}

claude_watch_collect_network_state() {
    local now="$1"
    local generation="$2"

    claude_watch_collect_vpn_observation "$now" "$generation" || return 1
    CLAUDE_WATCH_INTERNET_OBSERVATION=$(claude_watch_network_observation_create internet UNKNOWN phase-05 diagnostic-pending "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    CLAUDE_WATCH_DNS_OBSERVATION=$(claude_watch_network_observation_create dns UNKNOWN phase-05 diagnostic-pending "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    [[ -n "${CLAUDE_WATCH_ROUTING_OBSERVATION:-}" ]] || CLAUDE_WATCH_ROUTING_OBSERVATION=$(claude_watch_network_observation_create routing UNKNOWN phase-04 routing-observation-unavailable "$now" 0 "$generation")
    # This is intentionally an availability observation, not an adapter
    # invocation. Phase 06 rejected PF and this product has no signed,
    # entitled Network Extension provider. A route-verified VPN and the
    # process-stop policy must never be rendered as network enforcement.
    CLAUDE_WATCH_PROTECTION_OBSERVATION=$(claude_watch_network_observation_create protection UNAVAILABLE phase-07 macos-network-extension-unavailable "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    CLAUDE_WATCH_QUALITY_OBSERVATION=$(claude_watch_network_observation_create quality UNKNOWN phase-05 diagnostic-pending "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    claude_watch_collect_phase09_observations "$now" "$generation"
}

claude_watch_collect_phase09_observations() {
    local now="$1" generation="$2" dns_output

    # `scutil --dns` is configuration evidence only. It is read-only and its
    # address/domain values are reduced immediately to counters so diagnostics
    # do not retain sensitive resolver metadata.
    if dns_output=$(scutil --dns 2>/dev/null); then
        CLAUDE_WATCH_DNS_CONFIGURATION_SUMMARY=$(printf '%s\n' "$dns_output" | claude_watch_dns_configuration_summary)
        CLAUDE_WATCH_DNS_CONFIGURATION_OBSERVATION=$(claude_watch_dns_configuration_observation_from_summary "$CLAUDE_WATCH_DNS_CONFIGURATION_SUMMARY" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    else
        CLAUDE_WATCH_DNS_CONFIGURATION_SUMMARY='0|0|0|0|0|0'
        CLAUDE_WATCH_DNS_CONFIGURATION_OBSERVATION=$(claude_watch_network_observation_create dns ERROR scutil-dns dns-configuration-unavailable "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    fi

    # No product-owned capture/flow-attribution adapter exists.  In particular,
    # do not infer a DNS or application path from resolver configuration,
    # route lookup, public IP, or successful connectivity diagnostics.
    CLAUDE_WATCH_DNS_LEAK_OBSERVATION=$(claude_watch_dns_leak_observation_from_evidence unavailable "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    CLAUDE_WATCH_TRAFFIC_OBSERVATION=$(claude_watch_traffic_path_observation_from_evidence unavailable "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation")
}

claude_watch_initialize_public_ip_observations() {
    CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION=$(claude_watch_public_ip_observation_create ipv4 DISABLED '' '' 0 0 phase-08 0 monitoring-disabled) || return 1
    CLAUDE_WATCH_PUBLIC_IPV6_OBSERVATION=$(claude_watch_public_ip_observation_create ipv6 DISABLED '' '' 0 0 phase-08 0 monitoring-disabled)
}

claude_watch_initialize_quality_observations() {
    CLAUDE_WATCH_QUALITY_IPV4_OBSERVATION=$(claude_watch_quality_observation_create ipv4 "$QUALITY_IPV4_DESTINATION" icmp-echo DISABLED UNKNOWN UNKNOWN 0 0 0 0 0 - - - 0 0 0 0 monitoring-disabled) || return 1
    CLAUDE_WATCH_QUALITY_IPV6_OBSERVATION=$(claude_watch_quality_observation_create ipv6 "$QUALITY_IPV6_DESTINATION" icmp-echo DISABLED UNKNOWN UNKNOWN 0 0 0 0 0 - - - 0 0 0 0 monitoring-disabled)
}

# No native enforcement adapter exists in this project.  Therefore even an
# opt-in quality setting must not resolve a name or send an ICMP echo request.
claude_watch_refresh_quality_availability() {
    local now="$1" generation="$2" status reason
    if [[ "$QUALITY_MONITORING" == disabled ]]; then
        status=DISABLED; reason=monitoring-disabled
    elif claude_watch_public_ip_probe_allowed "$CLAUDE_WATCH_VPN_OBSERVATION" "$CLAUDE_WATCH_ROUTING_OBSERVATION" "$CLAUDE_WATCH_PROTECTION_OBSERVATION" "$now" "$generation"; then
        status=UNAVAILABLE; reason=quality-worker-unavailable
    else
        status=UNAVAILABLE; reason=enforcement-or-route-unverified
    fi
    CLAUDE_WATCH_QUALITY_IPV4_OBSERVATION=$(claude_watch_quality_observation_create ipv4 "$QUALITY_IPV4_DESTINATION" icmp-echo "$status" UNKNOWN UNKNOWN 0 0 0 0 0 - - - 0 "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation" "$reason") || return 1
    CLAUDE_WATCH_QUALITY_IPV6_OBSERVATION=$(claude_watch_quality_observation_create ipv6 "$QUALITY_IPV6_DESTINATION" icmp-echo "$status" UNKNOWN UNKNOWN 0 0 0 0 0 - - - 0 "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation" "$reason")
}

claude_watch_render_quality_observation() {
    local record="$1" now="$2" generation="$3" family destination status classification stability sent replies median jitter loss observed reason
    IFS='|' read -r family destination _ status classification stability sent replies _ _ _ median jitter loss _ observed _ _ reason <<EOF
$record
EOF
    status=$(claude_watch_quality_observation_status "$record" "$now" "$generation")
    if [[ "$status" == CURRENT ]]; then
        printf '%s/%s: %s %s (rtt=%sms; jitter=%sms; loss=%s%%; samples=%s/%s; last=%sms)' "$family" "$destination" "$classification" "$stability" "$median" "$jitter" "$loss" "$replies" "$sent" "$observed"
    else
        printf '%s/%s: %s (%s)' "$family" "$destination" "$status" "$reason"
    fi
}

# Phase 08 intentionally has no route-only escape hatch.  The current product
# has no validated native enforcement adapter, so even an explicit `enabled`
# setting only reports the honest unavailable state and starts no DNS/HTTP work.
claude_watch_refresh_public_ip_availability() {
    local now="$1" generation="$2" status reason
    if [[ "$PUBLIC_IP_MONITORING" == disabled ]]; then
        status=DISABLED
        reason=monitoring-disabled
    elif claude_watch_public_ip_probe_allowed "$CLAUDE_WATCH_VPN_OBSERVATION" "$CLAUDE_WATCH_ROUTING_OBSERVATION" "$CLAUDE_WATCH_PROTECTION_OBSERVATION" "$now" "$generation"; then
        status=UNAVAILABLE
        reason=public-ip-worker-unavailable
    else
        status=UNAVAILABLE
        reason=enforcement-or-route-unverified
    fi
    CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION=$(claude_watch_public_ip_observation_mark_unavailable "$CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION" "$status" "$reason" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    CLAUDE_WATCH_PUBLIC_IPV6_OBSERVATION=$(claude_watch_public_ip_observation_mark_unavailable "$CLAUDE_WATCH_PUBLIC_IPV6_OBSERVATION" "$status" "$reason" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation")
}

claude_watch_render_public_ip_observation() {
    local label="$1" record="$2" now="$3" generation="$4" status current previous observed reason
    status=$(claude_watch_public_ip_observation_status "$record" "$now" "$generation")
    current=$(claude_watch_public_ip_observation_field "$record" 3)
    previous=$(claude_watch_public_ip_observation_field "$record" 4)
    observed=$(claude_watch_public_ip_observation_field "$record" 5)
    reason=$(claude_watch_public_ip_observation_field "$record" 9)
    if [[ "$status" == BASELINE || "$status" == CURRENT || "$status" == CHANGED ]]; then
        printf '%s: %s (last-success=%sms; %s)' "$label" "$current" "$observed" "$status"
        [[ "$status" != CHANGED || -z "$previous" ]] || printf '; previous=%s' "$previous"
    elif [[ -n "$current" ]]; then
        printf '%s: last-known=%s (not current; last-success=%sms; %s)' "$label" "$current" "$observed" "$status"
    else
        printf '%s: unavailable (%s)' "$label" "$reason"
    fi
}

claude_watch_set_connectivity_unknown() {
    local now="$1" generation="$2" reason="$3"
    CLAUDE_WATCH_INTERNET_OBSERVATION=$(claude_watch_network_observation_create internet UNKNOWN phase-05 "$reason" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation")
    CLAUDE_WATCH_DNS_OBSERVATION=$(claude_watch_network_observation_create dns UNKNOWN phase-05 "$reason" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation")
    CLAUDE_WATCH_QUALITY_OBSERVATION=$(claude_watch_network_observation_create quality UNKNOWN phase-05 "$reason" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation")
}

claude_watch_apply_connectivity_classification() {
    local classification="$1" now="$2" generation="$3"
    local records
    records=$(claude_watch_connectivity_observations_from_classification "$classification" "$now" "$NETWORK_OBSERVATION_FRESH_MS" "$generation") || return 1
    CLAUDE_WATCH_INTERNET_OBSERVATION=$(printf '%s\n' "$records" | sed -n '1p')
    CLAUDE_WATCH_DNS_OBSERVATION=$(printf '%s\n' "$records" | sed -n '2p')
    CLAUDE_WATCH_QUALITY_OBSERVATION=$(printf '%s\n' "$records" | sed -n '3p')
    claude_watch_network_observation_is_valid "$CLAUDE_WATCH_INTERNET_OBSERVATION" &&
        claude_watch_network_observation_is_valid "$CLAUDE_WATCH_DNS_OBSERVATION" &&
        claude_watch_network_observation_is_valid "$CLAUDE_WATCH_QUALITY_OBSERVATION"
}

claude_watch_poll_connectivity_worker() {
    local now="$1" generation="$2" classification
    [[ -n "${CLAUDE_WATCH_DIAGNOSTIC_PID:-}" ]] || return 0
    if kill -0 "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null; then
        if (( now - CLAUDE_WATCH_DIAGNOSTIC_STARTED_AT > NETWORK_DIAGNOSTIC_TIMEOUT_MS )); then
            kill -TERM "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
            wait "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
            CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_cancel "$CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE")
            claude_watch_set_connectivity_unknown "$now" "$generation" diagnostic-timeout
            CLAUDE_WATCH_DIAGNOSTIC_PID=''
            claude_watch_cleanup_diagnostic_workspace
        fi
        return 0
    fi
    wait "$CLAUDE_WATCH_DIAGNOSTIC_PID" 2>/dev/null || true
    classification=$(tr -d '\r\n' < "$CLAUDE_WATCH_DIAGNOSTIC_DIR/result" 2>/dev/null)
    CLAUDE_WATCH_DIAGNOSTIC_PID=''
    if [[ "$(claude_watch_network_effective_status "$CLAUDE_WATCH_ROUTING_OBSERVATION" "$now" "$generation")" != VERIFIED ]] ||
       ! CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_complete "$CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE" "$now" "$generation" "$NETWORK_DIAGNOSTIC_TIMEOUT_MS"); then
        claude_watch_set_connectivity_unknown "$now" "$generation" diagnostic-result-discarded
        claude_watch_cleanup_diagnostic_workspace
        return 0
    fi
    claude_watch_apply_connectivity_classification "$classification" "$now" "$generation" ||
        claude_watch_set_connectivity_unknown "$now" "$generation" diagnostic-malformed-result
    claude_watch_cleanup_diagnostic_workspace
}

claude_watch_start_connectivity_worker() {
    local now="$1" generation="$2"
    [[ -z "${CLAUDE_WATCH_DIAGNOSTIC_PID:-}" ]] || return 0
    [[ "$(claude_watch_network_effective_status "$CLAUDE_WATCH_ROUTING_OBSERVATION" "$now" "$generation")" == VERIFIED ]] || return 0
    CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_start "$CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE" "$now" "$generation" "$NETWORK_DIAGNOSTIC_INTERVAL_MS") || return 0
    umask 077
    CLAUDE_WATCH_DIAGNOSTIC_DIR=$(mktemp -d "${TMPDIR:-/tmp}/claude-watch-diagnostic.XXXXXX") || {
        CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE=$(claude_watch_diagnostic_schedule_cancel "$CLAUDE_WATCH_DIAGNOSTIC_SCHEDULE")
        claude_watch_set_connectivity_unknown "$now" "$generation" diagnostic-workspace-unavailable
        return 0
    }
    (claude_watch_macos_connectivity_worker "$CLAUDE_WATCH_VPN_INTERFACE_OBSERVED" > "$CLAUDE_WATCH_DIAGNOSTIC_DIR/result") &
    CLAUDE_WATCH_DIAGNOSTIC_PID=$!
    CLAUDE_WATCH_DIAGNOSTIC_STARTED_AT=$now
}

# Compatibility shim for callers that still expect a positive/negative result.
# It returns success only for Phase 04 route-verified evidence.
vpn_status() {
    local now generation
    now=$(claude_watch_now_milliseconds) || return 1
    generation=${CLAUDE_WATCH_NETWORK_GENERATION:-0}
    claude_watch_collect_vpn_observation "$now" "$generation" || return 1
    if claude_watch_network_is_positive_vpn "$CLAUDE_WATCH_VPN_OBSERVATION" "$now" "$generation"; then
        printf '%s' "${CLAUDE_WATCH_VPN_MESSAGE:-route-verified VPN}"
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

    observation=$(claude_watch_network_observation_create vpn VERIFIED self-test route-interface-correlated 100 50 1) || return 1
    [[ "$(claude_watch_network_effective_status "$observation" 120 1)" == VERIFIED ]] || return 1
    [[ "$(claude_watch_network_effective_status "$observation" 151 1)" == STALE ]] || return 1
    [[ "$(claude_watch_network_policy_evaluate "$observation" 120 1)" == 'allow-process|verified-vpn' ]] || return 1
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
    printf 'Invalid Claude Watch configuration. Check timing, public-IP, endpoint, and IPv6-policy values.\n' >&2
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
CLAUDE_WATCH_DIAGNOSTIC_PID=''
CLAUDE_WATCH_DIAGNOSTIC_DIR=''
CLAUDE_WATCH_DIAGNOSTIC_STARTED_AT=0
CLAUDE_WATCH_NETWORK_FINGERPRINT=''
CLAUDE_WATCH_DNS_CONFIGURATION_SUMMARY='0|0|0|0|0|0'
CLAUDE_WATCH_LIFECYCLE_STATE=$(claude_watch_lifecycle_state_new)
CLAUDE_WATCH_LIFECYCLE_MONITOR_PID=''
CLAUDE_WATCH_LIFECYCLE_MONITOR_DIR=''
CLAUDE_WATCH_LIFECYCLE_MONITOR_FAILURE_REPORTED=false
CLAUDE_WATCH_LIFECYCLE_MONITOR_START_FAILED=false
CLAUDE_WATCH_LAST_WALL_SECONDS=''
CLAUDE_WATCH_LAST_RECONCILIATION_AT=0
claude_watch_initialize_public_ip_observations || exit 2
claude_watch_initialize_quality_observations || exit 2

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

    network_now=$(claude_watch_now_milliseconds)
    lifecycle_reason=$(claude_watch_poll_lifecycle_monitor)
    wall_now=$(date +%s 2>/dev/null || printf '')
    if [[ "$wall_now" =~ ^[0-9]+$ && -n "$CLAUDE_WATCH_LAST_WALL_SECONDS" ]]; then
        if (( wall_now < CLAUDE_WATCH_LAST_WALL_SECONDS )); then
            lifecycle_reason=clock-change-detected
        elif (( wall_now - CLAUDE_WATCH_LAST_WALL_SECONDS > REFRESH_SECONDS * 3 )); then
            lifecycle_reason=resume-detected
        fi
    fi
    [[ "$wall_now" =~ ^[0-9]+$ ]] && CLAUDE_WATCH_LAST_WALL_SECONDS=$wall_now
    if [[ -n "$lifecycle_reason" ]]; then
        CLAUDE_WATCH_LIFECYCLE_STATE=$(claude_watch_lifecycle_invalidate "$CLAUDE_WATCH_LIFECYCLE_STATE" "$lifecycle_reason" "$network_now" "$NETWORK_EVENT_DEBOUNCE_MS") || exit 2
        CLAUDE_WATCH_NETWORK_GENERATION=$(claude_watch_lifecycle_generation "$CLAUDE_WATCH_LIFECYCLE_STATE") || exit 2
        claude_watch_invalidate_network_evidence "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION" "$lifecycle_reason" || exit 2
    fi
    if ! claude_watch_collect_network_state "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION"; then
        CLAUDE_WATCH_VPN_OBSERVATION=$(claude_watch_network_observation_create vpn ERROR monitor observation-collection-failed \
            "$network_now" "$NETWORK_OBSERVATION_FRESH_MS" "$CLAUDE_WATCH_NETWORK_GENERATION")
    fi
    network_fingerprint="$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 2):$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 4):$(claude_watch_network_observation_field "$CLAUDE_WATCH_ROUTING_OBSERVATION" 2):$(claude_watch_network_observation_field "$CLAUDE_WATCH_ROUTING_OBSERVATION" 4):${CLAUDE_WATCH_VPN_INTERFACE_OBSERVED:-}:$CLAUDE_WATCH_DNS_CONFIGURATION_SUMMARY"
    if [[ -n "$CLAUDE_WATCH_NETWORK_FINGERPRINT" && "$network_fingerprint" != "$CLAUDE_WATCH_NETWORK_FINGERPRINT" ]]; then
        CLAUDE_WATCH_LIFECYCLE_STATE=$(claude_watch_lifecycle_invalidate "$CLAUDE_WATCH_LIFECYCLE_STATE" network-fingerprint-changed "$network_now" "$NETWORK_EVENT_DEBOUNCE_MS") || exit 2
        CLAUDE_WATCH_NETWORK_GENERATION=$(claude_watch_lifecycle_generation "$CLAUDE_WATCH_LIFECYCLE_STATE") || exit 2
        claude_watch_invalidate_network_evidence "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION" network-fingerprint-changed || exit 2
        CLAUDE_WATCH_NETWORK_FINGERPRINT="$network_fingerprint"
        claude_watch_collect_network_state "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION" || true
    elif [[ -z "$CLAUDE_WATCH_NETWORK_FINGERPRINT" ]]; then
        CLAUDE_WATCH_NETWORK_FINGERPRINT="$network_fingerprint"
    fi
    CLAUDE_WATCH_LAST_RECONCILIATION_AT=$network_now
    CLAUDE_WATCH_LIFECYCLE_STATE=$(claude_watch_lifecycle_revalidation_complete "$CLAUDE_WATCH_LIFECYCLE_STATE") || exit 2
    claude_watch_poll_connectivity_worker "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION"
    claude_watch_start_connectivity_worker "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION"
    claude_watch_refresh_public_ip_availability "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION" || true
    claude_watch_refresh_quality_availability "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION" || true
    network_policy=$(claude_watch_network_policy_evaluate "$CLAUDE_WATCH_VPN_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    vpn_effective_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_VPN_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    if claude_watch_network_is_positive_vpn "$CLAUDE_WATCH_VPN_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION"; then
        raw_vpn_connected=true
        vpn_connected=true
        vpn=${CLAUDE_WATCH_VPN_MESSAGE:-route-verified VPN}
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

    # Only fresh route-verified evidence permits the existing process policy;
    # candidates, unknown, stale, absent, and failures all remain fail-closed.
    if [[ -n "$pids" && "${network_policy%%|*}" == stop-process ]]; then
        kill_claude
        auto_killed=true
        auto_kill_reason="VPN routing is not verified (${network_policy#*|}; $CLAUDE_WATCH_TERMINATION_SUMMARY)"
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
        printf '\033[2K%b\n' "${YELLOW}${BOLD}VPN: Route verified (${vpn}) — no internet, traffic, leak, or enforcement claim${RESET}"
    elif [[ "$vpn_effective_status" == ERROR ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}VPN: Evidence collection error — Claude process stop is armed; no network enforcement${RESET}"
    elif [[ "$vpn_effective_status" == STALE ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}VPN: Stale observation — Claude process stop is armed; no network enforcement${RESET}"
    elif [[ "$vpn_state" != 'disconnected' ]]; then
        printf '\033[2K%b\n' "${YELLOW}${BOLD}VPN: Rechecking (${vpn_misses}/${VPN_DISCONNECT_CONFIRMATIONS}) — Claude blocked; time zone unchanged${RESET}"
    else
        printf '\033[2K%b\n' "${RED}${BOLD}VPN: Routing not verified — Claude auto-kill is armed${RESET}"
    fi

    connectivity_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_INTERNET_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    connectivity_reason=$(claude_watch_network_observation_field "$CLAUDE_WATCH_INTERNET_OBSERVATION" 4)
    dns_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_DNS_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    quality_reason=$(claude_watch_network_observation_field "$CLAUDE_WATCH_QUALITY_OBSERVATION" 4)
    printf '\033[2K%b\n' "${YELLOW}${BOLD}CONNECTIVITY: ${connectivity_status} (${connectivity_reason}); DNS: ${dns_status}; diagnosis: ${quality_reason}. Route evidence remains separate; no protection or leak claim.${RESET}"
    dns_configuration_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_DNS_CONFIGURATION_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    dns_configuration_reason=$(claude_watch_network_observation_field "$CLAUDE_WATCH_DNS_CONFIGURATION_OBSERVATION" 4)
    IFS='|' read -r dns_resolvers dns_ipv4 dns_ipv6 dns_scoped dns_search dns_local_stubs <<EOF
$CLAUDE_WATCH_DNS_CONFIGURATION_SUMMARY
EOF
    printf '\033[2K%b\n' "${YELLOW}${BOLD}DNS CONFIGURATION: ${dns_configuration_status} (${dns_configuration_reason}); resolvers=${dns_resolvers}, IPv4=${dns_ipv4}, IPv6=${dns_ipv6}, scoped=${dns_scoped}, search=${dns_search}, local-stubs=${dns_local_stubs}. Configuration is not traffic evidence.${RESET}"
    dns_leak_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_DNS_LEAK_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    dns_leak_reason=$(claude_watch_network_observation_field "$CLAUDE_WATCH_DNS_LEAK_OBSERVATION" 4)
    traffic_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_TRAFFIC_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    traffic_reason=$(claude_watch_network_observation_field "$CLAUDE_WATCH_TRAFFIC_OBSERVATION" 4)
    printf '\033[2K%b\n' "${YELLOW}${BOLD}DNS LEAK VERIFICATION: ${dns_leak_status} (${dns_leak_reason}); no absence-of-leak claim without authorized flow evidence.${RESET}"
    printf '\033[2K%b\n' "${YELLOW}${BOLD}APPLICATION TRAFFIC PATH: ${traffic_status} (${traffic_reason}); route and public-IP evidence do not prove per-application traversal.${RESET}"
    protection_status=$(claude_watch_network_effective_status "$CLAUDE_WATCH_PROTECTION_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    protection_reason=$(claude_watch_network_observation_field "$CLAUDE_WATCH_PROTECTION_OBSERVATION" 4)
    printf '\033[2K%b\n' "${RED}${BOLD}NETWORK ENFORCEMENT: ${protection_status} (${protection_reason}). No application-level kill switch is active.${RESET}"
    public_ipv4=$(claude_watch_render_public_ip_observation IPv4 "$CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    public_ipv6=$(claude_watch_render_public_ip_observation IPv6 "$CLAUDE_WATCH_PUBLIC_IPV6_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    printf '\033[2K%b\n' "${YELLOW}${BOLD}PUBLIC IP MONITORING: ${PUBLIC_IP_MONITORING}; ${public_ipv4}; ${public_ipv6}. Public IP never authorizes traffic or proves routing.${RESET}"
    quality_ipv4=$(claude_watch_render_quality_observation "$CLAUDE_WATCH_QUALITY_IPV4_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    quality_ipv6=$(claude_watch_render_quality_observation "$CLAUDE_WATCH_QUALITY_IPV6_OBSERVATION" "$network_now" "$CLAUDE_WATCH_NETWORK_GENERATION")
    printf '\033[2K%b\n' "${YELLOW}${BOLD}CONNECTION QUALITY: ${QUALITY_MONITORING}; ${quality_ipv4}; ${quality_ipv6}. ICMP quality is independent of VPN verification, diagnostics, and process policy.${RESET}"
    lifecycle_reason=$(claude_watch_lifecycle_reason "$CLAUDE_WATCH_LIFECYCLE_STATE")
    lifecycle_generation=$(claude_watch_lifecycle_generation "$CLAUDE_WATCH_LIFECYCLE_STATE")
    lifecycle_pending=$(printf '%s\n' "$CLAUDE_WATCH_LIFECYCLE_STATE" | awk -F '|' '{ print $4 }')
    if [[ "$MACOS_EVENT_MONITOR" == auto && -n "${CLAUDE_WATCH_LIFECYCLE_MONITOR_PID:-}" ]]; then
        lifecycle_monitor='active'
    elif [[ "$MACOS_EVENT_MONITOR" == disabled ]]; then
        lifecycle_monitor='disabled'
    else
        lifecycle_monitor='unavailable'
    fi
    printf '\033[2K%b\n' "${YELLOW}${BOLD}NETWORK LIFECYCLE: generation=${lifecycle_generation}; last-change=${lifecycle_reason}; revalidation-pending=${lifecycle_pending}; event-monitor=${lifecycle_monitor}; reconciliation<=${NETWORK_RECONCILIATION_INTERVAL_MS}ms. Event hints never prove protection.${RESET}"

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
        printf '\033[2K%b\n' "${YELLOW}${BOLD}READY: VPN routing is verified. Internet and application traffic are not verified.${RESET}"
    elif [[ "$vpn_connected" == true && "$timezone_ready" == true ]]; then
        if [[ "$timezone_changed_to" == "$REQUIRED_TIMEZONE" ]]; then
            printf '\033[2K%b\n' "${GREEN}${BOLD}READY: Time zone changed to New York. You can open Claude now.${RESET}"
        else
            printf '\033[2K%b\n' "${YELLOW}${BOLD}READY: VPN routing and New York time zone observed. Internet and application traffic are not verified.${RESET}"
        fi
    elif [[ "$vpn_connected" == false && "$timezone_enforcement" == false ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}PROCESS POLICY: VPN routing is not verified. Claude is stopped; network traffic is not blocked.${RESET}"
    elif [[ "$vpn_connected" == false && "$timezone_synced" == true ]]; then
        printf '\033[2K%b\n' "${RED}${BOLD}PROCESS POLICY: Tehran time is restored; Claude is stopped until VPN routing is verified.${RESET}"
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
    claude_watch_ensure_lifecycle_monitor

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
