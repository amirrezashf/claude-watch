#!/bin/bash
# Pure, Bash 3.2-compatible helpers shared by the monitor and shell tests.

claude_watch_normalize_pids() {
    awk '/^[0-9]+$/'
}

claude_watch_parse_connected_services() {
    sed -nE '/\(Connected\)/s/.*"([^"]+)".*/\1/p' | paste -sd ',' - | sed 's/,/, /g'
}

claude_watch_parse_nwi_tunnels() {
    awk '
        /Network interfaces:/ {
            for (i = 3; i <= NF; i++) {
                gsub(/,/, "", $i)
                if ($i ~ /^utun[0-9]+$/) print $i
            }
        }
    ' | sort -u | paste -sd ',' - | sed 's/,/, /g'
}

claude_watch_parse_routed_tunnels() {
    awk '
        /^Destination/ {
            for (i = 1; i <= NF; i++)
                if ($i == "Netif") interface_column = i
            next
        }
        interface_column &&
        ($1 == "default" || $1 == "0/1" || $1 == "0.0.0.0/1" ||
         $1 == "128/1" || $1 == "128.0/1" || $1 == "128.0.0.0/1") &&
        $interface_column ~ /^(utun|tun|tap|ppp|ipsec)[0-9]*$/ {
            print $interface_column
        }
    ' | sort -u | paste -sd ',' - | sed 's/,/, /g'
}

# Route parsing is deliberately narrow: it consumes the stable tabular fields
# emitted by macOS netstat and never infers a tunnel from a service name.
# Output records are destination|interface, one per route.
claude_watch_parse_route_interfaces() {
    awk '
        /^Destination/ {
            for (i = 1; i <= NF; i++) if ($i == "Netif") interface_column = i
            next
        }
        interface_column && NF >= interface_column &&
        $1 !~ /^(Destination|Internet|Internet6|Routing)$/ &&
        $interface_column ~ /^[A-Za-z][A-Za-z0-9._-]*$/ {
            print $1 "|" $interface_column
        }
    '
}

claude_watch_route_interface_for_destination() {
    local destination="$1"
    awk -F '|' -v destination="$destination" '$1 == destination { print $2 }' | sort -u
}

claude_watch_route_coverage_for_interface() {
    # Arguments: parsed destination|interface records, address family, interface.
    # IPv4 supports a default route or OpenVPN's two split-default routes.
    # IPv6 intentionally has no split-default equivalence here.
    local records="$1"
    local family="$2"
    local interface="$3"
    local default_interfaces split_low split_high

    default_interfaces=$(printf '%s\n' "$records" | claude_watch_route_interface_for_destination default)
    if printf '%s\n' "$default_interfaces" | grep -F -x -- "$interface" >/dev/null 2>&1; then
        printf 'default'
        return 0
    fi

    if [[ "$family" == ipv4 ]]; then
        split_low=$(printf '%s\n' "$records" | claude_watch_route_interface_for_destination 0/1)
        split_high=$(printf '%s\n' "$records" | claude_watch_route_interface_for_destination 128/1)
        if printf '%s\n' "$split_low" | grep -F -x -- "$interface" >/dev/null 2>&1 &&
           printf '%s\n' "$split_high" | grep -F -x -- "$interface" >/dev/null 2>&1; then
            printf 'split-default'
            return 0
        fi
    fi

    if [[ -n "$default_interfaces" ]]; then
        printf 'physical-fallback'
    else
        printf 'missing'
    fi
}

claude_watch_select_vpn_interface() {
    # The explicit selection is the only supported way to disambiguate more
    # than one plausible tunnel.  Names are candidates, never proof.
    local candidates="$1"
    local selected="$2"
    local normalized

    normalized=$(printf '%s\n' "$candidates" | awk 'NF && /^[A-Za-z][A-Za-z0-9._-]*$/ { print }' | sort -u)
    if [[ -n "$selected" ]]; then
        if printf '%s\n' "$normalized" | grep -F -x -- "$selected" >/dev/null 2>&1; then
            printf '%s' "$selected"
            return 0
        fi
        return 1
    fi
    [[ "$(printf '%s\n' "$normalized" | awk 'NF { count++ } END { print count + 0 }')" == 1 ]] || return 1
    printf '%s\n' "$normalized"
}

claude_watch_interface_is_operational() {
    # An UP tunnel without an assigned address is retained as a candidate but
    # cannot verify routing.  Link-local IPv6 alone is insufficient.
    awk '
        /flags=.*<[^>]*UP/ { up = 1 }
        /^\t?inet[[:space:]]+[0-9]/ { address = 1 }
        /^\t?inet6[[:space:]]+/ && $2 !~ /^fe80:/ { address = 1 }
        END { exit !(up && address) }
    '
}

claude_watch_parse_route_get_interface() {
    sed -nE 's/^[[:space:]]*interface: ([A-Za-z][A-Za-z0-9._-]*)$/\1/p' | head -n 1
}

claude_watch_target_timezone_for_state() {
    local required_timezone="$1"
    local home_timezone="$2"
    local stable_vpn_state="$3"
    local hold_iran="$4"
    local claude_running="$5"

    case "$stable_vpn_state" in
        disconnected) printf '%s' "$home_timezone" ;;
        connected)
            if [[ "$hold_iran" == true && "$claude_running" == false ]]; then
                printf '%s' "$home_timezone"
            else
                printf '%s' "$required_timezone"
            fi
            ;;
        *) return 1 ;;
    esac
}

claude_watch_timezone_action_for_authorization() {
    case "$1" in
        true) printf 'change' ;;
        false) printf 'prompt' ;;
        *) return 1 ;;
    esac
}

claude_watch_signal_pids() {
    local signal="$1"
    local pids="$2"
    local pid

    while IFS= read -r pid; do
        [[ -n "$pid" ]] || continue
        [[ "$pid" =~ ^[0-9]+$ ]] || continue
        kill -"$signal" "$pid" 2>/dev/null || true
    done <<EOF
$pids
EOF
}

# Process records use a pipe-separated, internal-only format:
# pid|ppid|lstart|executable|role.  `ps` supplies the executable path rather
# than arguments, so arbitrary command-line text never enters identification.
claude_watch_macos_path_role() {
    local executable="$1"

    case "$executable" in
        */Contents/MacOS/Claude) printf 'desktop' ;;
        */Contents/Frameworks/Claude\ Helper.app/Contents/MacOS/Claude\ Helper) printf 'helper' ;;
        */Contents/Frameworks/Claude\ Helper\ \(Renderer\).app/Contents/MacOS/Claude\ Helper\ \(Renderer\)) printf 'helper' ;;
        */Contents/Frameworks/Claude\ Helper\ \(GPU\).app/Contents/MacOS/Claude\ Helper\ \(GPU\)) printf 'helper' ;;
        */Contents/Frameworks/Claude\ Helper\ \(Plugin\).app/Contents/MacOS/Claude\ Helper\ \(Plugin\)) printf 'helper' ;;
        *) printf 'none' ;;
    esac
}

claude_watch_macos_bundle_from_executable() {
    local executable="$1"

    case "$executable" in
        */Contents/MacOS/Claude)
            printf '%s' "${executable%/Contents/MacOS/Claude}"
            ;;
        */Contents/Frameworks/Claude\ Helper.app/Contents/MacOS/Claude\ Helper)
            printf '%s' "${executable%/Contents/Frameworks/Claude Helper.app/Contents/MacOS/Claude Helper}"
            ;;
        */Contents/Frameworks/Claude\ Helper\ \(Renderer\).app/Contents/MacOS/Claude\ Helper\ \(Renderer\))
            printf '%s' "${executable%/Contents/Frameworks/Claude Helper (Renderer).app/Contents/MacOS/Claude Helper (Renderer)}"
            ;;
        */Contents/Frameworks/Claude\ Helper\ \(GPU\).app/Contents/MacOS/Claude\ Helper\ \(GPU\))
            printf '%s' "${executable%/Contents/Frameworks/Claude Helper (GPU).app/Contents/MacOS/Claude Helper (GPU)}"
            ;;
        */Contents/Frameworks/Claude\ Helper\ \(Plugin\).app/Contents/MacOS/Claude\ Helper\ \(Plugin\))
            printf '%s' "${executable%/Contents/Frameworks/Claude Helper (Plugin).app/Contents/MacOS/Claude Helper (Plugin)}"
            ;;
        *) return 1 ;;
    esac
}

claude_watch_record_field() {
    local record="$1"
    local field="$2"

    printf '%s\n' "$record" | awk -F '|' -v field="$field" '{ print $field }'
}

claude_watch_record_in_list() {
    local record="$1"
    local records="$2"

    printf '%s\n' "$records" | grep -F -x -- "$record" >/dev/null 2>&1
}

claude_watch_count_records() {
    local records="$1"

    if [[ -z "$records" ]]; then
        printf '0'
    else
        printf '%s\n' "$records" | awk 'NF { count++ } END { print count + 0 }'
    fi
}

# Network observations are an internal, pipe-separated contract:
# kind|status|source|reason-code|observed-monotonic-ms|valid-for-ms|generation
#
# They intentionally contain no command output.  Callers retain diagnostics
# separately so that implementation details never become terminal claims.
claude_watch_network_kind_is_valid() {
    case "$1" in
        vpn|internet|dns|routing|protection|quality) return 0 ;;
        *) return 1 ;;
    esac
}

claude_watch_network_status_is_valid() {
    case "$1" in
        UNKNOWN|CANDIDATE|VERIFIED|ABSENT|ERROR|STALE|NOT_IMPLEMENTED) return 0 ;;
        *) return 1 ;;
    esac
}

claude_watch_network_safe_token() {
    [[ "$1" =~ ^[A-Za-z0-9_.:-]+$ ]]
}

claude_watch_network_nonnegative_integer() {
    [[ "$1" =~ ^[0-9]+$ ]]
}

claude_watch_network_observation_create() {
    local kind="$1"
    local status="$2"
    local source="$3"
    local reason="$4"
    local observed_at="$5"
    local valid_for="$6"
    local generation="$7"

    claude_watch_network_kind_is_valid "$kind" || return 1
    claude_watch_network_status_is_valid "$status" || return 1
    claude_watch_network_safe_token "$source" || return 1
    claude_watch_network_safe_token "$reason" || return 1
    claude_watch_network_nonnegative_integer "$observed_at" || return 1
    claude_watch_network_nonnegative_integer "$valid_for" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1

    printf '%s|%s|%s|%s|%s|%s|%s' \
        "$kind" "$status" "$source" "$reason" "$observed_at" "$valid_for" "$generation"
}

claude_watch_network_observation_field() {
    local record="$1"
    local field="$2"

    [[ "$field" =~ ^[1-7]$ ]] || return 1
    printf '%s\n' "$record" | awk -F '|' -v field="$field" 'NF == 7 { print $field }'
}

claude_watch_network_observation_is_valid() {
    local record="$1"
    local kind status source reason observed_at valid_for generation

    kind=$(claude_watch_network_observation_field "$record" 1) || return 1
    status=$(claude_watch_network_observation_field "$record" 2) || return 1
    source=$(claude_watch_network_observation_field "$record" 3) || return 1
    reason=$(claude_watch_network_observation_field "$record" 4) || return 1
    observed_at=$(claude_watch_network_observation_field "$record" 5) || return 1
    valid_for=$(claude_watch_network_observation_field "$record" 6) || return 1
    generation=$(claude_watch_network_observation_field "$record" 7) || return 1

    claude_watch_network_kind_is_valid "$kind" &&
        claude_watch_network_status_is_valid "$status" &&
        claude_watch_network_safe_token "$source" &&
        claude_watch_network_safe_token "$reason" &&
        claude_watch_network_nonnegative_integer "$observed_at" &&
        claude_watch_network_nonnegative_integer "$valid_for" &&
        claude_watch_network_nonnegative_integer "$generation"
}

claude_watch_network_observation_is_fresh() {
    local record="$1"
    local now="$2"
    local expected_generation="$3"
    local observed_at valid_for generation

    claude_watch_network_observation_is_valid "$record" || return 1
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$expected_generation" || return 1
    observed_at=$(claude_watch_network_observation_field "$record" 5)
    valid_for=$(claude_watch_network_observation_field "$record" 6)
    generation=$(claude_watch_network_observation_field "$record" 7)

    [[ "$generation" == "$expected_generation" ]] || return 1
    (( now >= observed_at )) || return 1
    (( now - observed_at <= valid_for ))
}

claude_watch_network_effective_status() {
    local record="$1"
    local now="$2"
    local expected_generation="$3"
    local status

    if ! claude_watch_network_observation_is_fresh "$record" "$now" "$expected_generation"; then
        printf 'STALE'
        return 0
    fi

    status=$(claude_watch_network_observation_field "$record" 2) || return 1
    printf '%s' "$status"
}

# The Phase 04 policy remains fail-closed only for the existing local
# process-stop behavior.  A profile, adapter, or interface candidate can never
# authorize Claude: only fresh route-verified evidence can.  It does not claim
# or perform network enforcement.
claude_watch_network_policy_evaluate() {
    local vpn_observation="$1"
    local now="$2"
    local generation="$3"
    local vpn_status

    vpn_status=$(claude_watch_network_effective_status "$vpn_observation" "$now" "$generation") || return 1
    case "$vpn_status" in
        VERIFIED) printf 'allow-process|verified-vpn' ;;
        CANDIDATE) printf 'stop-process|vpn-candidate-unverified' ;;
        ABSENT) printf 'stop-process|legacy-vpn-absent' ;;
        ERROR) printf 'stop-process|legacy-vpn-error' ;;
        STALE) printf 'stop-process|legacy-vpn-stale' ;;
        UNKNOWN|NOT_IMPLEMENTED) printf 'stop-process|legacy-vpn-unknown' ;;
        *) return 1 ;;
    esac
}

claude_watch_network_is_positive_vpn() {
    local vpn_observation="$1"
    local now="$2"
    local generation="$3"
    local status

    status=$(claude_watch_network_effective_status "$vpn_observation" "$now" "$generation") || return 1
    [[ "$status" == VERIFIED ]]
}

# Diagnostic scheduling is a deterministic state machine.  Phase 03 does not
# launch diagnostic workers or probes; later phases must use this contract so a
# single bounded worker cannot delay the synchronous safety observation.
# record: state|last-started-ms|active-generation|active-started-ms
claude_watch_diagnostic_schedule_new() {
    printf 'idle|-1|-1|-1'
}

claude_watch_diagnostic_schedule_start() {
    local record="$1"
    local now="$2"
    local generation="$3"
    local interval="$4"
    local state last_started active_generation active_started

    IFS='|' read -r state last_started active_generation active_started <<EOF
$record
EOF
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1
    claude_watch_network_nonnegative_integer "$interval" || return 1
    [[ "$state" == idle || "$state" == running ]] || return 1
    [[ "$last_started" == -1 || "$last_started" =~ ^[0-9]+$ ]] || return 1

    [[ "$state" == idle ]] || return 1
    if [[ "$last_started" != -1 ]] && (( now < last_started || now - last_started < interval )); then
        return 1
    fi
    printf 'running|%s|%s|%s' "$now" "$generation" "$now"
}

claude_watch_diagnostic_schedule_complete() {
    local record="$1"
    local now="$2"
    local result_generation="$3"
    local timeout="$4"
    local state last_started active_generation active_started

    IFS='|' read -r state last_started active_generation active_started <<EOF
$record
EOF
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$result_generation" || return 1
    claude_watch_network_nonnegative_integer "$timeout" || return 1
    [[ "$state" == running && "$active_generation" =~ ^[0-9]+$ && "$active_started" =~ ^[0-9]+$ ]] || return 1
    [[ "$active_generation" == "$result_generation" ]] || return 1
    (( now >= active_started && now - active_started <= timeout )) || return 1
    printf 'idle|%s|-1|-1' "$last_started"
}

claude_watch_diagnostic_schedule_cancel() {
    local record="$1"
    local state last_started active_generation active_started

    IFS='|' read -r state last_started active_generation active_started <<EOF
$record
EOF
    [[ "$state" == idle || "$state" == running ]] || return 1
    [[ "$last_started" == -1 || "$last_started" =~ ^[0-9]+$ ]] || return 1
    printf 'idle|%s|-1|-1' "$last_started"
}
