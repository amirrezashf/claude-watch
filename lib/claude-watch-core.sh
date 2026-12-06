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
        vpn|internet|dns|routing|protection|quality|traffic) return 0 ;;
        *) return 1 ;;
    esac
}

claude_watch_network_status_is_valid() {
    case "$1" in
        UNKNOWN|CANDIDATE|VERIFIED|ABSENT|ERROR|STALE|NOT_IMPLEMENTED|UNAVAILABLE|ENFORCED) return 0 ;;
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

# Public-IP observations deliberately use a separate contract.  A public
# address is sensitive local state, so it is held in memory only and is never
# folded into VPN, routing, connectivity, or process-policy evidence.
# record:
# family|status|current|previous|observed-monotonic-ms|valid-for-ms|source|generation|reason-code
claude_watch_public_ip_family_is_valid() {
    [[ "$1" == ipv4 || "$1" == ipv6 ]]
}

claude_watch_public_ip_status_is_valid() {
    case "$1" in
        DISABLED|UNAVAILABLE|BASELINE|CURRENT|CHANGED|STALE|ERROR|INCONSISTENT) return 0 ;;
        *) return 1 ;;
    esac
}

claude_watch_public_ipv4_is_global() {
    local address="$1" a b c d value
    IFS='.' read -r a b c d <<EOF
$address
EOF
    [[ -n "$a" && -n "$b" && -n "$c" && -n "$d" ]] || return 1
    for value in "$a" "$b" "$c" "$d"; do
        [[ "$value" =~ ^(0|[1-9][0-9]{0,2})$ ]] || return 1
        (( value <= 255 )) || return 1
    done

    # Reject private, loopback, link-local, documentation, benchmarking,
    # multicast, reserved, and other non-globally-reachable special ranges.
    (( a != 0 && a != 10 && a != 127 && a < 224 )) || return 1
    (( !(a == 100 && b >= 64 && b <= 127) )) || return 1
    (( !(a == 169 && b == 254) )) || return 1
    (( !(a == 172 && b >= 16 && b <= 31) )) || return 1
    (( !(a == 192 && b == 0) )) || return 1
    (( !(a == 192 && b == 31 && c == 196) )) || return 1
    (( !(a == 192 && b == 52 && c == 193) )) || return 1
    (( !(a == 192 && b == 88 && c == 99) )) || return 1
    (( !(a == 192 && b == 168) )) || return 1
    (( !(a == 192 && b == 175 && c == 48) )) || return 1
    (( !(a == 198 && (b == 18 || b == 19)) )) || return 1
    (( !(a == 198 && b == 51 && c == 100) )) || return 1
    (( !(a == 203 && b == 0 && c == 113) )) || return 1
}

claude_watch_public_ipv6_is_global() {
    local address="$1"
    [[ "$address" != *%* ]] || return 1
    perl -MSocket=AF_INET6,inet_pton -e '
        my $packed = inet_pton(AF_INET6, shift) or exit 1;
        my @b = unpack("C16", $packed);
        my $zero = !(scalar grep { $_ != 0 } @b);
        my $loopback = !(scalar grep { $_ != 0 } @b[0..14]) && $b[15] == 1;
        my $v4mapped = !(scalar grep { $_ != 0 } @b[0..9]) && $b[10] == 255 && $b[11] == 255;
        exit 1 if $zero || $loopback || $v4mapped;
        exit 1 if ($b[0] & 0xfe) == 0xfc;                 # unique local
        exit 1 if $b[0] == 0xfe && ($b[1] & 0xc0) == 0x80; # link local
        exit 1 if $b[0] == 0xff;                           # multicast
        exit 1 if $b[0] == 0x20 && $b[1] == 0x01 && $b[2] == 0x0d && $b[3] == 0xb8; # documentation
        exit 1 unless ($b[0] & 0xe0) == 0x20;             # global unicast
    ' "$address"
}

claude_watch_public_ip_is_global() {
    local family="$1" address="$2"
    case "$family" in
        ipv4) claude_watch_public_ipv4_is_global "$address" ;;
        ipv6) claude_watch_public_ipv6_is_global "$address" ;;
        *) return 1 ;;
    esac
}

claude_watch_public_ip_endpoint_list_is_valid() {
    local endpoints="$1" endpoint host count=0
    [[ -n "$endpoints" && "$endpoints" =~ ^[A-Za-z0-9.:,/_~?=%-]+$ ]] || return 1
    while IFS= read -r endpoint; do
        [[ -n "$endpoint" ]] || return 1
        [[ "$endpoint" =~ ^https://[A-Za-z0-9][A-Za-z0-9.-]*([/][A-Za-z0-9._~?=%/-]*)?$ ]] || return 1
        host=${endpoint#https://}
        host=${host%%/*}
        [[ "$host" != localhost && "$host" != *.local && "$host" != *..* && "$host" != .* && "$host" != *. && "$host" =~ [A-Za-z] ]] || return 1
        count=$((count + 1))
        (( count <= 3 )) || return 1
    done <<EOF
$(printf '%s' "$endpoints" | tr ',' '\n')
EOF
    (( count > 0 ))
}

claude_watch_public_ip_observation_field() {
    local record="$1" field="$2"
    [[ "$field" =~ ^[1-9]$ ]] || return 1
    printf '%s\n' "$record" | awk -F '|' -v field="$field" 'NF == 9 { print $field }'
}

claude_watch_public_ip_observation_create() {
    local family="$1" status="$2" current="$3" previous="$4" observed_at="$5" valid_for="$6" source="$7" generation="$8" reason="$9"
    claude_watch_public_ip_family_is_valid "$family" || return 1
    claude_watch_public_ip_status_is_valid "$status" || return 1
    [[ -z "$current" ]] || claude_watch_public_ip_is_global "$family" "$current" || return 1
    [[ -z "$previous" ]] || claude_watch_public_ip_is_global "$family" "$previous" || return 1
    claude_watch_network_nonnegative_integer "$observed_at" || return 1
    claude_watch_network_nonnegative_integer "$valid_for" || return 1
    claude_watch_network_safe_token "$source" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1
    claude_watch_network_safe_token "$reason" || return 1
    case "$status" in
        BASELINE|CURRENT|CHANGED) [[ -n "$current" ]] || return 1 ;;
        *) : ;;
    esac
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s' "$family" "$status" "$current" "$previous" "$observed_at" "$valid_for" "$source" "$generation" "$reason"
}

claude_watch_public_ip_observation_is_valid() {
    local record="$1" family status current previous observed_at valid_for source generation reason
    IFS='|' read -r family status current previous observed_at valid_for source generation reason <<EOF
$record
EOF
    [[ -n "$reason" ]] || return 1
    claude_watch_public_ip_observation_create "$family" "$status" "$current" "$previous" "$observed_at" "$valid_for" "$source" "$generation" "$reason" >/dev/null
}

claude_watch_public_ip_observation_status() {
    local record="$1" now="$2" generation="$3" observed_at valid_for record_generation
    claude_watch_public_ip_observation_is_valid "$record" || { printf 'ERROR'; return 0; }
    claude_watch_network_nonnegative_integer "$now" && claude_watch_network_nonnegative_integer "$generation" || { printf 'ERROR'; return 0; }
    observed_at=$(claude_watch_public_ip_observation_field "$record" 5)
    valid_for=$(claude_watch_public_ip_observation_field "$record" 6)
    record_generation=$(claude_watch_public_ip_observation_field "$record" 8)
    if [[ "$record_generation" != "$generation" || "$now" -lt "$observed_at" || $((now - observed_at)) -gt "$valid_for" ]]; then
        printf 'STALE'
    else
        claude_watch_public_ip_observation_field "$record" 2
    fi
}

# Prints a replacement observation.  The first success is a baseline, while a
# changed address is emitted once as CHANGED; a repeated success becomes
# CURRENT and does not duplicate the event.
claude_watch_public_ip_observation_apply_success() {
    local record="$1" address="$2" source="$3" now="$4" valid_for="$5" generation="$6"
    local family current previous
    claude_watch_public_ip_observation_is_valid "$record" || return 1
    family=$(claude_watch_public_ip_observation_field "$record" 1)
    claude_watch_public_ip_is_global "$family" "$address" || return 1
    current=$(claude_watch_public_ip_observation_field "$record" 3)
    previous=$(claude_watch_public_ip_observation_field "$record" 4)
    if [[ -z "$current" ]]; then
        claude_watch_public_ip_observation_create "$family" BASELINE "$address" '' "$now" "$valid_for" "$source" "$generation" initial-observation
    elif [[ "$current" == "$address" ]]; then
        claude_watch_public_ip_observation_create "$family" CURRENT "$address" "$previous" "$now" "$valid_for" "$source" "$generation" unchanged-observation
    else
        claude_watch_public_ip_observation_create "$family" CHANGED "$address" "$current" "$now" "$valid_for" "$source" "$generation" address-changed
    fi
}

# Curl command substitution removes a terminal LF.  A terminal CR from a
# CRLF text response is accepted; all other whitespace/control data and any
# body over 128 bytes are rejected before address classification.
claude_watch_public_ip_normalize_response() {
    local family="$1" response="$2" address
    (( ${#response} <= 128 )) || return 1
    address=${response%$'\r'}
    [[ -n "$address" && "$address" != *$'\r'* && "$address" != *$'\n'* && "$address" != *' '* && "$address" != *$'\t'* ]] || return 1
    claude_watch_public_ip_is_global "$family" "$address" || return 1
    printf '%s' "$address"
}

# Candidate records are source|address lines supplied by a future bounded
# worker.  A family mismatch or invalid response never becomes evidence.  Two
# distinct valid answers are an explicit disagreement, never an IP change.
claude_watch_public_ip_select_consensus() {
    local family="$1" candidates="$2" source address selected='' count=0
    while IFS='|' read -r source address; do
        [[ -n "$source" && -n "$address" ]] || continue
        claude_watch_network_safe_token "$source" || continue
        address=$(claude_watch_public_ip_normalize_response "$family" "$address") || continue
        if [[ -z "$selected" ]]; then
            selected="$address"
        elif [[ "$selected" != "$address" ]]; then
            return 2
        fi
        count=$((count + 1))
    done <<EOF
$candidates
EOF
    (( count > 0 )) || return 1
    printf '%s' "$selected"
}

claude_watch_public_ip_observation_apply_candidates() {
    local record="$1" candidates="$2" source="$3" now="$4" valid_for="$5" generation="$6"
    local selected result
    selected=$(claude_watch_public_ip_select_consensus "$(claude_watch_public_ip_observation_field "$record" 1)" "$candidates")
    result=$?
    case "$result" in
        0) claude_watch_public_ip_observation_apply_success "$record" "$selected" "$source" "$now" "$valid_for" "$generation" ;;
        1) claude_watch_public_ip_observation_mark_unavailable "$record" ERROR all-endpoints-failed "$now" "$valid_for" "$generation" ;;
        2) claude_watch_public_ip_observation_mark_unavailable "$record" INCONSISTENT endpoint-disagreement "$now" "$valid_for" "$generation" ;;
        *) return 1 ;;
    esac
}

claude_watch_public_ip_observation_mark_unavailable() {
    local record="$1" status="$2" reason="$3" now="$4" valid_for="$5" generation="$6"
    local family current previous source
    [[ "$status" == DISABLED || "$status" == UNAVAILABLE || "$status" == STALE || "$status" == ERROR || "$status" == INCONSISTENT ]] || return 1
    claude_watch_public_ip_observation_is_valid "$record" || return 1
    family=$(claude_watch_public_ip_observation_field "$record" 1)
    current=$(claude_watch_public_ip_observation_field "$record" 3)
    previous=$(claude_watch_public_ip_observation_field "$record" 4)
    source=$(claude_watch_public_ip_observation_field "$record" 7)
    claude_watch_public_ip_observation_create "$family" "$status" "$current" "$previous" "$now" "$valid_for" "$source" "$generation" "$reason"
}

# A probe is permitted only with independently fresh route/VPN evidence and a
# real enforcement adapter.  A route lookup alone can never authorize traffic.
claude_watch_public_ip_probe_allowed() {
    local vpn="$1" routing="$2" protection="$3" now="$4" generation="$5"
    [[ "$(claude_watch_network_effective_status "$vpn" "$now" "$generation")" == VERIFIED ]] &&
        [[ "$(claude_watch_network_effective_status "$routing" "$now" "$generation")" == VERIFIED ]] &&
        [[ "$(claude_watch_network_effective_status "$protection" "$now" "$generation")" == ENFORCED ]]
}

# Phase 11 keeps ICMP quality data separate from route, connectivity, and
# process-policy observations.  A record describes one destination and one
# address family only:
# family|destination|method|status|classification|stability|sent|replies|timeouts|errors|cancelled|median-rtt-ms|jitter-ms|loss-percent|last-success-ms|observed-ms|valid-for-ms|generation|reason
# Empty numeric metrics are represented by '-' rather than zero.  This is an
# in-memory contract for a future enforcement-gated worker; it does not itself
# dispatch a probe.
claude_watch_quality_destination_is_valid() {
    local family="$1" destination="$2"
    claude_watch_public_ip_is_global "$family" "$destination"
}

claude_watch_quality_samples_metrics() {
    local samples="$1" token value replies='' item
    local sent=0 reply_count=0 timeouts=0 errors=0 cancelled=0
    [[ -n "$samples" ]] || return 1
    while IFS= read -r item; do
        case "$item" in
            reply:*)
                value=${item#reply:}
                [[ "$value" =~ ^[0-9]+(\.[0-9]{1,3})?$ ]] || return 1
                awk -v value="$value" 'BEGIN { exit !(value > 0 && value <= 600000) }' || return 1
                sent=$((sent + 1)); reply_count=$((reply_count + 1)); replies="${replies}${value}\n"
                ;;
            timeout) sent=$((sent + 1)); timeouts=$((timeouts + 1)) ;;
            error) errors=$((errors + 1)) ;;
            cancelled) cancelled=$((cancelled + 1)) ;;
            *) return 1 ;;
        esac
    done <<EOF
$(printf '%s' "$samples" | tr ',' '\n')
EOF
    # Local execution errors and cancelled samples are deliberately excluded
    # from sent/loss.  Loss is unanswered transmitted ICMP probes only.
    if (( reply_count == 0 )); then
        printf '%s|%s|%s|%s|%s|-|-|%s' "$sent" "$reply_count" "$timeouts" "$errors" "$cancelled" \
            "$(awk -v lost="$timeouts" -v total="$sent" 'BEGIN { if (total) printf "%.2f", 100 * lost / total; else print "-" }')"
        return 0
    fi
    # Median and mean absolute difference are calculated only across
    # successive successful replies in the uninterrupted sample sequence.
    printf '%b' "$replies" | awk -v sent="$sent" -v timeouts="$timeouts" -v errors="$errors" -v cancelled="$cancelled" '
        { value[++n] = $1 }
        END {
            for (i = 1; i <= n; i++) for (j = i + 1; j <= n; j++) if (value[j] < value[i]) { t=value[i]; value[i]=value[j]; value[j]=t }
            if (n % 2) median = value[(n + 1) / 2]; else median = (value[n / 2] + value[n / 2 + 1]) / 2
            # Original reply order is unnecessary for the median but required
            # for variation, so read it again through the preserved stream.
            printf "%d|%d|%d|%d|%d|%.2f|", sent, n, timeouts, errors, cancelled, median
        }
    ' | {
        IFS='|' read -r sent_out replies_out timeouts_out errors_out cancelled_out median_out
        # Reconstruct ordered replies from the input; timeouts/errors/cancels
        # break a sequence, so they do not create a cross-gap delta.
        local previous='' difference_sum=0 difference_count=0 sample
        while IFS= read -r sample; do
            case "$sample" in
                reply:*)
                    value=${sample#reply:}
                    if [[ -n "$previous" ]]; then
                        difference_sum=$(awk -v sum="$difference_sum" -v current="$value" -v previous="$previous" 'BEGIN { difference = current - previous; if (difference < 0) difference = -difference; printf "%.3f", sum + difference }')
                        difference_count=$((difference_count + 1))
                    fi
                    previous=$value
                    ;;
                *) previous='' ;;
            esac
        done <<EOF
$(printf '%s' "$samples" | tr ',' '\n')
EOF
        if (( difference_count > 0 )); then
            jitter=$(awk -v sum="$difference_sum" -v count="$difference_count" 'BEGIN { printf "%.2f", sum / count }')
        else
            jitter='-'
        fi
        loss=$(awk -v lost="$timeouts_out" -v total="$sent_out" 'BEGIN { if (total) printf "%.2f", 100 * lost / total; else print "-" }')
        printf '%s|%s|%s|%s|%s|%s|%s|%s' "$sent_out" "$replies_out" "$timeouts_out" "$errors_out" "$cancelled_out" "$median_out" "$jitter" "$loss"
    }
}

claude_watch_quality_classify() {
    local sent="$1" replies="$2" median="$3" jitter="$4" loss="$5" minimum="$6"
    local good_rtt="${7:-100}" good_jitter="${8:-40}" good_loss="${9:-5}" fair_rtt="${10:-200}" fair_jitter="${11:-80}" fair_loss="${12:-20}"
    for value in "$sent" "$replies" "$minimum"; do claude_watch_network_nonnegative_integer "$value" || return 1; done
    for value in "$good_rtt" "$good_jitter" "$good_loss" "$fair_rtt" "$fair_jitter" "$fair_loss"; do claude_watch_network_nonnegative_integer "$value" || return 1; done
    (( good_rtt <= fair_rtt && good_jitter <= fair_jitter && good_loss <= fair_loss )) || return 1
    # RTT and delay variation need at least two successive successful replies.
    (( sent >= minimum && replies >= 2 )) || { printf 'UNKNOWN'; return 0; }
    [[ "$median" != '-' && "$jitter" != '-' && "$loss" != '-' ]] || { printf 'UNKNOWN'; return 0; }
    awk -v median="$median" -v jitter="$jitter" -v loss="$loss" -v good_rtt="$good_rtt" -v good_jitter="$good_jitter" -v good_loss="$good_loss" -v fair_rtt="$fair_rtt" -v fair_jitter="$fair_jitter" -v fair_loss="$fair_loss" 'BEGIN {
        if (median <= good_rtt && jitter <= good_jitter && loss <= good_loss) print "GOOD";
        else if (median <= fair_rtt && jitter <= fair_jitter && loss <= fair_loss) print "FAIR";
        else print "POOR";
    }'
}

claude_watch_quality_stability() {
    local classification="$1" replies="$2" sent="$3"
    [[ "$classification" == GOOD || "$classification" == FAIR || "$classification" == POOR || "$classification" == UNKNOWN ]] || return 1
    if [[ "$classification" == UNKNOWN || "$sent" == 0 ]]; then printf 'UNKNOWN'
    elif [[ "$classification" == GOOD && "$replies" == "$sent" ]]; then printf 'STABLE'
    elif [[ "$classification" == POOR ]]; then printf 'UNSTABLE'
    else printf 'VARIABLE'; fi
}

# State is displayed|pending-candidate|pending-count. A transition between
# known classes requires two consecutive rolling windows; insufficient data is
# immediately UNKNOWN and never reuses an earlier healthy-looking value.
claude_watch_quality_hysteresis_next() {
    local displayed="$1" pending="$2" count="$3" candidate="$4"
    [[ "$displayed" == GOOD || "$displayed" == FAIR || "$displayed" == POOR || "$displayed" == UNKNOWN ]] || return 1
    [[ "$pending" == GOOD || "$pending" == FAIR || "$pending" == POOR || "$pending" == UNKNOWN ]] || return 1
    claude_watch_network_nonnegative_integer "$count" || return 1
    [[ "$candidate" == GOOD || "$candidate" == FAIR || "$candidate" == POOR || "$candidate" == UNKNOWN ]] || return 1
    if [[ "$candidate" == UNKNOWN ]]; then printf 'UNKNOWN|UNKNOWN|0'
    elif [[ "$displayed" == UNKNOWN || "$displayed" == "$candidate" ]]; then printf '%s|%s|0' "$candidate" "$candidate"
    elif [[ "$pending" == "$candidate" && "$count" -ge 1 ]]; then printf '%s|%s|0' "$candidate" "$candidate"
    else printf '%s|%s|1' "$displayed" "$candidate"; fi
}

claude_watch_quality_observation_create() {
    local family="$1" destination="$2" method="$3" status="$4" classification="$5" stability="$6"
    local sent="$7" replies="$8" timeouts="$9" errors="${10}" cancelled="${11}" median="${12}" jitter="${13}" loss="${14}" last_success="${15}" observed_at="${16}" valid_for="${17}" generation="${18}" reason="${19}"
    claude_watch_quality_destination_is_valid "$family" "$destination" || return 1
    [[ "$method" == icmp-echo ]] || return 1
    [[ "$status" == DISABLED || "$status" == UNAVAILABLE || "$status" == UNKNOWN || "$status" == CURRENT ]] || return 1
    [[ "$classification" == GOOD || "$classification" == FAIR || "$classification" == POOR || "$classification" == UNKNOWN ]] || return 1
    [[ "$stability" == STABLE || "$stability" == VARIABLE || "$stability" == UNSTABLE || "$stability" == UNKNOWN ]] || return 1
    for value in "$sent" "$replies" "$timeouts" "$errors" "$cancelled" "$last_success" "$observed_at" "$valid_for" "$generation"; do claude_watch_network_nonnegative_integer "$value" || return 1; done
    [[ "$median" == '-' || "$median" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]] || return 1
    [[ "$jitter" == '-' || "$jitter" =~ ^[0-9]+(\.[0-9]{1,2})?$ ]] || return 1
    [[ "$loss" == '-' || "$loss" =~ ^(100|[0-9]{1,2})(\.[0-9]{1,2})?$ ]] || return 1
    (( replies + timeouts == sent && replies <= sent )) || return 1
    claude_watch_network_safe_token "$reason" || return 1
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s' \
        "$family" "$destination" "$method" "$status" "$classification" "$stability" "$sent" "$replies" "$timeouts" "$errors" "$cancelled" "$median" "$jitter" "$loss" "$last_success" "$observed_at" "$valid_for" "$generation" "$reason"
}

claude_watch_quality_observation_status() {
    local record="$1" now="$2" generation="$3"
    local family destination method status classification stability sent replies timeouts errors cancelled median jitter loss last_success observed_at valid_for record_generation reason
    IFS='|' read -r family destination method status classification stability sent replies timeouts errors cancelled median jitter loss last_success observed_at valid_for record_generation reason <<EOF
$record
EOF
    claude_watch_quality_observation_create "$family" "$destination" "$method" "$status" "$classification" "$stability" "$sent" "$replies" "$timeouts" "$errors" "$cancelled" "$median" "$jitter" "$loss" "$last_success" "$observed_at" "$valid_for" "$record_generation" "$reason" >/dev/null || { printf 'UNKNOWN'; return 0; }
    claude_watch_network_nonnegative_integer "$now" && claude_watch_network_nonnegative_integer "$generation" || { printf 'UNKNOWN'; return 0; }
    if [[ "$record_generation" != "$generation" || "$now" -lt "$observed_at" || $((now - observed_at)) -gt "$valid_for" ]]; then printf 'STALE'; else printf '%s' "$status"; fi
}

claude_watch_quality_observation_from_samples() {
    local family="$1" destination="$2" samples="$3" now="$4" valid_for="$5" generation="$6" minimum="$7"
    local good_rtt="${8:-100}" good_jitter="${9:-40}" good_loss="${10:-5}" fair_rtt="${11:-200}" fair_jitter="${12:-80}" fair_loss="${13:-20}"
    local metrics sent replies timeouts errors cancelled median jitter loss classification stability last_success
    metrics=$(claude_watch_quality_samples_metrics "$samples") || return 1
    IFS='|' read -r sent replies timeouts errors cancelled median jitter loss <<EOF
$metrics
EOF
    classification=$(claude_watch_quality_classify "$sent" "$replies" "$median" "$jitter" "$loss" "$minimum" "$good_rtt" "$good_jitter" "$good_loss" "$fair_rtt" "$fair_jitter" "$fair_loss") || return 1
    stability=$(claude_watch_quality_stability "$classification" "$replies" "$sent") || return 1
    last_success=0; (( replies > 0 )) && last_success=$now
    claude_watch_quality_observation_create "$family" "$destination" icmp-echo CURRENT "$classification" "$stability" "$sent" "$replies" "$timeouts" "$errors" "$cancelled" "$median" "$jitter" "$loss" "$last_success" "$now" "$valid_for" "$generation" measured
}

# Phase 09 keeps DNS configuration, DNS health, DNS-flow evidence, and
# application-flow evidence separate.  Configuration is useful context but is
# never proof that a resolver was contacted.  The summary intentionally keeps
# only counters: resolver addresses, domains, and names do not leave the
# short-lived command output.
# record: resolver-count|ipv4-count|ipv6-count|scoped-count|search-count|local-stub-count
claude_watch_dns_configuration_summary() {
    awk '
        /^[[:space:]]*resolver #[0-9]+/ { resolvers++ }
        /^[[:space:]]*nameserver\[[0-9]+\][[:space:]]*:/ {
            server=$NF
            if (server ~ /:/) { ipv6++ } else { ipv4++ }
            if (server == "::1" || server ~ /^127\./) { local_stubs++ }
        }
        /^[[:space:]]*if_index[[:space:]]*:/ { scoped++ }
        /^[[:space:]]*search domain\[[0-9]+\][[:space:]]*:/ { searches++ }
        END {
            printf "%d|%d|%d|%d|%d|%d", resolvers + 0, ipv4 + 0, ipv6 + 0, scoped + 0, searches + 0, local_stubs + 0
        }
    '
}

claude_watch_dns_configuration_summary_is_valid() {
    local record="$1" resolvers ipv4 ipv6 scoped searches local_stubs extra value
    IFS='|' read -r resolvers ipv4 ipv6 scoped searches local_stubs extra <<EOF
$record
EOF
    [[ -z "$extra" ]] || return 1
    for value in "$resolvers" "$ipv4" "$ipv6" "$scoped" "$searches" "$local_stubs"; do
        claude_watch_network_nonnegative_integer "$value" || return 1
    done
    (( ipv4 + ipv6 <= resolvers )) || return 1
    (( local_stubs <= resolvers && scoped <= resolvers && searches <= resolvers ))
}

claude_watch_dns_configuration_observation_from_summary() {
    local summary="$1" now="$2" valid_for="$3" generation="$4" resolvers ignored
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$valid_for" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1
    if ! claude_watch_dns_configuration_summary_is_valid "$summary"; then
        claude_watch_network_observation_create dns ERROR scutil-dns dns-configuration-malformed "$now" "$valid_for" "$generation"
        return 0
    fi
    IFS='|' read -r resolvers ignored <<EOF
$summary
EOF
    if [[ "$resolvers" == 0 ]]; then
        claude_watch_network_observation_create dns ABSENT scutil-dns no-configured-resolvers "$now" "$valid_for" "$generation"
    else
        claude_watch_network_observation_create dns CANDIDATE scutil-dns configured-resolvers-observed "$now" "$valid_for" "$generation"
    fi
}

# These classifiers accept only a result from a future documented, authorized
# observation adapter.  They are deliberately pure so fixture tests can prove
# that a configured resolver, route lookup, or a successful lookup cannot be
# upgraded into a clean leak/path verdict.
claude_watch_dns_leak_observation_from_evidence() {
    local evidence="$1" now="$2" valid_for="$3" generation="$4"
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$valid_for" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1
    case "$evidence" in
        unauthorized) claude_watch_network_observation_create dns ERROR phase-09 confirmed-unauthorized-dns-flow "$now" "$valid_for" "$generation" ;;
        approved) claude_watch_network_observation_create dns VERIFIED phase-09 no-unauthorized-dns-observed "$now" "$valid_for" "$generation" ;;
        approved-split) claude_watch_network_observation_create dns VERIFIED phase-09 approved-split-dns-exception "$now" "$valid_for" "$generation" ;;
        unknown) claude_watch_network_observation_create dns UNKNOWN phase-09 dns-flow-attribution-incomplete "$now" "$valid_for" "$generation" ;;
        unavailable) claude_watch_network_observation_create dns UNAVAILABLE phase-09 dns-flow-visibility-unavailable "$now" "$valid_for" "$generation" ;;
        *) return 1 ;;
    esac
}

claude_watch_traffic_path_observation_from_evidence() {
    local evidence="$1" now="$2" valid_for="$3" generation="$4"
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$valid_for" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1
    case "$evidence" in
        unauthorized) claude_watch_network_observation_create traffic ERROR phase-09 confirmed-unauthorized-application-egress "$now" "$valid_for" "$generation" ;;
        tunnel) claude_watch_network_observation_create traffic VERIFIED phase-09 app-flow-on-selected-tunnel "$now" "$valid_for" "$generation" ;;
        delegated|unknown) claude_watch_network_observation_create traffic UNKNOWN phase-09 application-flow-attribution-incomplete "$now" "$valid_for" "$generation" ;;
        unavailable) claude_watch_network_observation_create traffic UNAVAILABLE phase-09 application-flow-visibility-unavailable "$now" "$valid_for" "$generation" ;;
        *) return 1 ;;
    esac
}

# An active verifier must meet the same strict gate as public-IP probing.  The
# current monitor has no such adapter and therefore never dispatches one.
claude_watch_phase09_active_probe_allowed() {
    claude_watch_public_ip_probe_allowed "$@"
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
        UNKNOWN|NOT_IMPLEMENTED|UNAVAILABLE|ENFORCED) printf 'stop-process|legacy-vpn-unknown' ;;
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

# Phase 10 lifecycle records deliberately hold only an event class, never an
# SSID, address, resolver, gateway, interface name, or route.  A lifecycle
# event invalidates the current generation; it is not positive network proof.
# record: generation|last-reason|changed-monotonic-ms|pending-revalidation
claude_watch_lifecycle_reason_is_valid() {
    case "$1" in
        startup|network-event|network-fingerprint-changed|dns-configuration-changed|resume-detected|clock-change-detected|monitor-subscription-failed|periodic-reconciliation) return 0 ;;
        *) return 1 ;;
    esac
}

claude_watch_lifecycle_state_new() {
    printf '0|startup|0|true'
}

claude_watch_lifecycle_state_is_valid() {
    local record="$1" generation reason changed pending
    IFS='|' read -r generation reason changed pending <<EOF
$record
EOF
    claude_watch_network_nonnegative_integer "$generation" &&
        claude_watch_lifecycle_reason_is_valid "$reason" &&
        claude_watch_network_nonnegative_integer "$changed" &&
        [[ "$pending" == true || "$pending" == false ]]
}

claude_watch_lifecycle_generation() {
    claude_watch_lifecycle_state_is_valid "$1" || return 1
    printf '%s' "${1%%|*}"
}

claude_watch_lifecycle_reason() {
    claude_watch_lifecycle_state_is_valid "$1" || return 1
    printf '%s\n' "$1" | awk -F '|' '{ print $2 }'
}

# Duplicate events inside debounce_ms are coalesced.  A different event class
# always advances the generation, so an address/route/DNS change cannot be
# hidden behind a noisy availability notification.
claude_watch_lifecycle_invalidate() {
    local record="$1" reason="$2" now="$3" debounce_ms="$4"
    local generation previous_reason changed pending
    IFS='|' read -r generation previous_reason changed pending <<EOF
$record
EOF
    claude_watch_lifecycle_state_is_valid "$record" || return 1
    claude_watch_lifecycle_reason_is_valid "$reason" || return 1
    claude_watch_network_nonnegative_integer "$now" || return 1
    claude_watch_network_nonnegative_integer "$debounce_ms" || return 1
    (( now >= changed )) || return 1
    if [[ "$reason" == "$previous_reason" ]] && (( now - changed < debounce_ms )); then
        printf '%s' "$record"
        return 0
    fi
    printf '%s|%s|%s|true' "$((generation + 1))" "$reason" "$now"
}

claude_watch_lifecycle_revalidation_complete() {
    local record="$1"
    local generation reason changed pending
    IFS='|' read -r generation reason changed pending <<EOF
$record
EOF
    claude_watch_lifecycle_state_is_valid "$record" || return 1
    printf '%s|%s|%s|false' "$generation" "$reason" "$changed"
}

# Phase 07 policy preparation is deliberately pure. It accepts only complete,
# fresh evidence and serializes the minimal input a future native adapter would
# need. It does not install, verify, or remove any network policy.
# record: prepared|revision|nonce|tunnel-id|ipv4-ipv6|tcp-udp|generation
claude_watch_enforcement_nonce_is_valid() {
    [[ "$1" =~ ^[A-Fa-f0-9]{32}$ ]]
}

claude_watch_enforcement_tunnel_id_is_valid() {
    [[ "$1" =~ ^(utun|tun|tap|ppp|ipsec)[A-Za-z0-9_.-]*$ ]]
}

claude_watch_enforcement_policy_is_valid() {
    local record="$1"
    local state revision nonce tunnel coverage protocols generation

    IFS='|' read -r state revision nonce tunnel coverage protocols generation <<EOF
$record
EOF
    [[ "$state" == prepared ]] || return 1
    [[ "$revision" =~ ^[1-9][0-9]*$ ]] || return 1
    claude_watch_enforcement_nonce_is_valid "$nonce" || return 1
    claude_watch_enforcement_tunnel_id_is_valid "$tunnel" || return 1
    [[ "$coverage" == ipv4-ipv6 && "$protocols" == tcp-udp ]] || return 1
    claude_watch_network_nonnegative_integer "$generation"
}

# Prints either a prepared policy or a conservative rejection code. The caller
# must supply independently verified evidence; this function never upgrades a
# route, process, or adapter observation into enforcement.
claude_watch_enforcement_policy_prepare() {
    local revision="$1"
    local nonce="$2"
    local identity_status="$3"
    local tunnel_id="$4"
    local routing_status="$5"
    local ipv4_status="$6"
    local ipv6_status="$7"
    local protocol_coverage="$8"
    local delegated_flow_status="$9"
    local observation_generation="${10}"
    local expected_generation="${11}"

    if [[ ! "$revision" =~ ^[1-9][0-9]*$ ]] ||
       ! claude_watch_enforcement_nonce_is_valid "$nonce" ||
       ! claude_watch_network_nonnegative_integer "$observation_generation" ||
       ! claude_watch_network_nonnegative_integer "$expected_generation"; then
        printf 'rejected|INVALID_POLICY_INPUT'
    elif [[ "$observation_generation" != "$expected_generation" ]]; then
        printf 'rejected|STALE_GENERATION'
    elif [[ "$identity_status" != VERIFIED ]]; then
        printf 'rejected|IDENTITY_AMBIGUOUS'
    elif ! claude_watch_enforcement_tunnel_id_is_valid "$tunnel_id" || [[ "$routing_status" != VERIFIED ]]; then
        printf 'rejected|TUNNEL_UNKNOWN'
    elif [[ "$ipv4_status" != VERIFIED || "$ipv6_status" != VERIFIED ]]; then
        printf 'rejected|IP_FAMILY_COVERAGE_INCOMPLETE'
    elif [[ "$protocol_coverage" != tcp-udp ]]; then
        printf 'rejected|PROTOCOL_COVERAGE_INCOMPLETE'
    elif [[ "$delegated_flow_status" != none && "$delegated_flow_status" != VERIFIED ]]; then
        printf 'rejected|DELEGATED_FLOW_UNATTRIBUTED'
    else
        printf 'prepared|%s|%s|%s|ipv4-ipv6|tcp-udp|%s' \
            "$revision" "$nonce" "$tunnel_id" "$observation_generation"
    fi
}

# Deterministic model of adapter lifecycle. It is test-only scaffolding; a
# native adapter may emit install-verified only after its real policy-object
# enumeration succeeds. The Bash monitor never invokes this transition.
claude_watch_enforcement_transition() {
    local state="$1"
    local event="$2"

    case "$state:$event" in
        UNAVAILABLE:capability-ready) printf READY ;;
        READY:install-requested) printf INSTALLING ;;
        INSTALLING:install-verified) printf ENFORCED ;;
        INSTALLING:install-partial) printf PARTIAL ;;
        ENFORCED:evidence-stale|ENFORCED:tunnel-replaced|ENFORCED:adapter-crashed) printf DEGRADED ;;
        DEGRADED:withdraw-requested|PARTIAL:withdraw-requested|ERROR:withdraw-requested) printf INSTALLING ;;
        INSTALLING:withdraw-verified) printf WITHDRAWN ;;
        *) return 1 ;;
    esac
}

# Phase 16 keeps an executable reference model for the adapter protocol in
# this unprivileged Bash library. It is not IPC, does not authenticate a
# caller, and is never called by either monitor.
# record: state|revision|policy-nonce|generation|request-nonce|deadline-ms
claude_watch_enforcement_protocol_version_is_valid() {
    [[ "$1" == cw-enforcement-v1 ]]
}

claude_watch_enforcement_model_caller_binding_is_valid() {
    # This token stands in for the future native audit-token/code-signing
    # check. It is intentionally not an authentication mechanism in Bash.
    [[ "$1" == authenticated-host ]]
}

claude_watch_enforcement_model_request_window_is_valid() {
    local now="$1" deadline="$2"

    claude_watch_network_nonnegative_integer "$now" &&
        claude_watch_network_nonnegative_integer "$deadline" &&
        (( deadline > now && deadline - now <= 30000 ))
}

claude_watch_enforcement_model_state_is_valid() {
    local record="$1"
    local state revision policy_nonce generation request_nonce deadline extra

    IFS='|' read -r state revision policy_nonce generation request_nonce deadline extra <<EOF
$record
EOF
    [[ -z "$extra" ]] || return 1
    case "$state" in
        UNAVAILABLE|READY|INSTALLING|ENFORCED|DEGRADED|PARTIAL|WITHDRAWN|ERROR) ;;
        *) return 1 ;;
    esac
    claude_watch_network_nonnegative_integer "$revision" || return 1
    claude_watch_network_nonnegative_integer "$generation" || return 1
    claude_watch_network_nonnegative_integer "$deadline" || return 1
    if [[ "$revision" == 0 ]]; then
        [[ "$policy_nonce" == - && "$request_nonce" == - && "$generation" == 0 && "$deadline" == 0 ]]
        return
    fi
    claude_watch_enforcement_nonce_is_valid "$policy_nonce" &&
        claude_watch_enforcement_nonce_is_valid "$request_nonce"
}

claude_watch_enforcement_model_new() {
    printf 'UNAVAILABLE|0|-|0|-|0'
}

# Discovery is a pure protocol fixture. It never observes the host, entitlement,
# extension, or signing state.
claude_watch_enforcement_model_discover() {
    local protocol_version="$1" caller_binding="$2" capability="$3"

    claude_watch_enforcement_protocol_version_is_valid "$protocol_version" || { printf 'UNAVAILABLE|UNSUPPORTED_PROTOCOL_VERSION'; return; }
    claude_watch_enforcement_model_caller_binding_is_valid "$caller_binding" || { printf 'UNAVAILABLE|UNTRUSTED_CLIENT'; return; }
    case "$capability" in
        ready) printf 'READY|cw-enforcement-v1' ;;
        missing-entitlement|not-installed|unsupported) printf 'UNAVAILABLE|%s' "$capability" ;;
        *) printf 'UNAVAILABLE|INVALID_CAPABILITY_EVIDENCE' ;;
    esac
}

# The returned READY record is an in-memory test model, never a capability
# observation or an authorization to pass traffic.
claude_watch_enforcement_model_prepare() {
    local record="$1" protocol_version="$2" caller_binding="$3" policy="$4"
    local request_nonce="$5" now="$6" deadline="$7"
    local state revision policy_nonce generation active_request_nonce active_deadline
    local policy_state policy_revision new_policy_nonce tunnel coverage protocols policy_generation

    claude_watch_enforcement_model_state_is_valid "$record" || { printf 'rejected|INVALID_MODEL_STATE'; return; }
    claude_watch_enforcement_protocol_version_is_valid "$protocol_version" || { printf 'rejected|UNSUPPORTED_PROTOCOL_VERSION'; return; }
    claude_watch_enforcement_model_caller_binding_is_valid "$caller_binding" || { printf 'rejected|UNTRUSTED_CLIENT'; return; }
    claude_watch_enforcement_policy_is_valid "$policy" || { printf 'rejected|MALFORMED_POLICY'; return; }
    claude_watch_enforcement_nonce_is_valid "$request_nonce" || { printf 'rejected|INVALID_REQUEST_NONCE'; return; }
    claude_watch_enforcement_model_request_window_is_valid "$now" "$deadline" || { printf 'rejected|INVALID_OR_EXPIRED_DEADLINE'; return; }

    IFS='|' read -r state revision policy_nonce generation active_request_nonce active_deadline <<EOF
$record
EOF
    IFS='|' read -r policy_state policy_revision new_policy_nonce tunnel coverage protocols policy_generation <<EOF
$policy
EOF
    [[ "$state" != INSTALLING && "$state" != ENFORCED ]] || { printf 'rejected|CONFLICTING_REQUEST'; return; }
    [[ "$request_nonce" != "$new_policy_nonce" ]] || { printf 'rejected|NONCE_REUSE'; return; }
    (( policy_revision > revision )) || { printf 'rejected|STALE_REVISION'; return; }
    (( policy_generation >= generation )) || { printf 'rejected|STALE_GENERATION'; return; }
    [[ "$new_policy_nonce" != "$policy_nonce" && "$request_nonce" != "$active_request_nonce" ]] || { printf 'rejected|REPLAYED_NONCE'; return; }

    printf 'READY|%s|%s|%s|%s|%s' "$policy_revision" "$new_policy_nonce" "$policy_generation" "$request_nonce" "$deadline"
}

# Installation and verification have separate transitions. The coverage
# argument models the adapter's own exact-owned-policy enumeration.
claude_watch_enforcement_model_install() {
    local record="$1" expected_revision="$2" expected_policy_nonce="$3"
    local caller_binding="$4" request_nonce="$5" now="$6" coverage="$7"
    local state revision policy_nonce generation active_request_nonce deadline

    claude_watch_enforcement_model_state_is_valid "$record" || { printf 'rejected|INVALID_MODEL_STATE'; return; }
    claude_watch_enforcement_model_caller_binding_is_valid "$caller_binding" || { printf 'rejected|UNTRUSTED_CLIENT'; return; }
    claude_watch_network_nonnegative_integer "$now" || { printf 'rejected|INVALID_TIME'; return; }
    IFS='|' read -r state revision policy_nonce generation active_request_nonce deadline <<EOF
$record
EOF
    [[ "$state" == READY ]] || { printf 'rejected|INSTALL_NOT_PREPARED'; return; }
    [[ "$expected_revision" == "$revision" && "$expected_policy_nonce" == "$policy_nonce" && "$request_nonce" == "$active_request_nonce" ]] || { printf 'rejected|REQUEST_MISMATCH'; return; }
    (( now <= deadline )) || { printf 'rejected|EXPIRED_REQUEST'; return; }
    case "$coverage" in
        complete) printf 'INSTALLING|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$active_request_nonce" "$deadline" ;;
        partial|foreign-or-unknown) printf 'PARTIAL|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$active_request_nonce" "$deadline" ;;
        *) printf 'rejected|INVALID_OWNERSHIP_EVIDENCE' ;;
    esac
}

claude_watch_enforcement_model_verify() {
    local record="$1" expected_revision="$2" expected_policy_nonce="$3"
    local caller_binding="$4" request_nonce="$5" now="$6" coverage="$7"
    local state revision policy_nonce generation active_request_nonce deadline

    claude_watch_enforcement_model_state_is_valid "$record" || { printf 'rejected|INVALID_MODEL_STATE'; return; }
    claude_watch_enforcement_model_caller_binding_is_valid "$caller_binding" || { printf 'rejected|UNTRUSTED_CLIENT'; return; }
    claude_watch_network_nonnegative_integer "$now" || { printf 'rejected|INVALID_TIME'; return; }
    IFS='|' read -r state revision policy_nonce generation active_request_nonce deadline <<EOF
$record
EOF
    [[ "$state" == INSTALLING ]] || { printf 'rejected|VERIFY_NOT_INSTALLING'; return; }
    [[ "$expected_revision" == "$revision" && "$expected_policy_nonce" == "$policy_nonce" && "$request_nonce" == "$active_request_nonce" ]] || { printf 'rejected|REQUEST_MISMATCH'; return; }
    (( now <= deadline )) || { printf 'rejected|EXPIRED_REQUEST'; return; }
    case "$coverage" in
        complete) printf 'ENFORCED|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$active_request_nonce" "$deadline" ;;
        partial|foreign-or-unknown) printf 'PARTIAL|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$active_request_nonce" "$deadline" ;;
        *) printf 'rejected|INVALID_OWNERSHIP_EVIDENCE' ;;
    esac
}

# Withdrawal is exact-ownership only. A failed or ambiguous enumeration is
# observable as ERROR and deliberately leaves recovery to a reviewed native path.
claude_watch_enforcement_model_withdraw() {
    local record="$1" expected_revision="$2" expected_policy_nonce="$3" caller_binding="$4" ownership="$5"
    local state revision policy_nonce generation request_nonce deadline

    claude_watch_enforcement_model_state_is_valid "$record" || { printf 'rejected|INVALID_MODEL_STATE'; return; }
    claude_watch_enforcement_model_caller_binding_is_valid "$caller_binding" || { printf 'rejected|UNTRUSTED_CLIENT'; return; }
    IFS='|' read -r state revision policy_nonce generation request_nonce deadline <<EOF
$record
EOF
    case "$state" in
        INSTALLING|ENFORCED|DEGRADED|PARTIAL|ERROR) ;;
        *) printf 'rejected|WITHDRAW_NOT_ALLOWED'; return ;;
    esac
    [[ "$expected_revision" == "$revision" && "$expected_policy_nonce" == "$policy_nonce" ]] || { printf 'rejected|OWNERSHIP_MISMATCH'; return; }
    case "$ownership" in
        exact-owned-none) printf 'WITHDRAWN|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$request_nonce" "$deadline" ;;
        owned-remain|foreign-or-unknown) printf 'ERROR|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$request_nonce" "$deadline" ;;
        *) printf 'rejected|INVALID_OWNERSHIP_EVIDENCE' ;;
    esac
}

claude_watch_enforcement_model_invalidate() {
    local record="$1" reason="$2"
    local state revision policy_nonce generation request_nonce deadline

    claude_watch_enforcement_model_state_is_valid "$record" || return 1
    case "$reason" in
        tunnel-lost|tunnel-replaced|adapter-crashed|monitor-exited|sleep-wake|consent-revoked) ;;
        *) return 1 ;;
    esac
    IFS='|' read -r state revision policy_nonce generation request_nonce deadline <<EOF
$record
EOF
    case "$state" in
        READY|INSTALLING|ENFORCED) printf 'DEGRADED|%s|%s|%s|%s|%s' "$revision" "$policy_nonce" "$generation" "$request_nonce" "$deadline" ;;
        *) printf '%s' "$record" ;;
    esac
}

# Receipts deliberately carry only state, revision, a nonce prefix, and a
# fixed reason code. They model redacted local logging without retaining a raw
# request, source identity, tunnel name, address, or full nonce.
claude_watch_enforcement_model_redacted_receipt() {
    local record="$1" reason="$2"
    local state revision policy_nonce generation request_nonce deadline

    claude_watch_enforcement_model_state_is_valid "$record" || return 1
    [[ "$reason" =~ ^[A-Z0-9_-]{1,48}$ ]] || return 1
    IFS='|' read -r state revision policy_nonce generation request_nonce deadline <<EOF
$record
EOF
    if [[ "$policy_nonce" == - ]]; then
        printf 'cw-enforcement-v1|%s|%s|-|%s' "$state" "$revision" "$reason"
    else
        printf 'cw-enforcement-v1|%s|%s|%s|%s' "$state" "$revision" "${policy_nonce:0:12}" "$reason"
    fi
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

# Connectivity diagnostics deliberately keep transport facts separate from the
# VPN/routing policy. Arguments are counts from independently configured
# probes: IP/TCP, system DNS, and HTTPS/TLS respectively.  A single failed
# destination is never enough to claim an internet outage.
# Output is six safe tokens:
# internet-status|internet-reason|dns-status|dns-reason|quality-status|quality-reason
claude_watch_connectivity_classify() {
    local routing_status="$1"
    local vpn_status="$2"
    local ip_success="$3"
    local ip_attempted="$4"
    local dns_success="$5"
    local dns_attempted="$6"
    local https_success="$7"
    local https_attempted="$8"
    local https_failure="$9"

    claude_watch_network_status_is_valid "$routing_status" || return 1
    claude_watch_network_status_is_valid "$vpn_status" || return 1
    local value
    for value in "$ip_success" "$ip_attempted" "$dns_success" "$dns_attempted" "$https_success" "$https_attempted"; do
        claude_watch_network_nonnegative_integer "$value" || return 1
    done
    [[ "$https_failure" =~ ^(none|endpoint|tls|proxy|timeout|unavailable|malformed)$ ]] || return 1
    (( ip_success <= ip_attempted && dns_success <= dns_attempted && https_success <= https_attempted )) || return 1

    if [[ "$routing_status" != VERIFIED ]]; then
        if [[ "$vpn_status" == ABSENT ]]; then
            printf 'UNKNOWN|vpn-disconnected|UNKNOWN|diagnostic-skipped-route-unverified|UNKNOWN|vpn-disconnected'
        else
            printf 'UNKNOWN|diagnostic-skipped-route-unverified|UNKNOWN|diagnostic-skipped-route-unverified|UNKNOWN|route-unverified'
        fi
        return 0
    fi

    if [[ "$https_failure" == proxy ]]; then
        printf 'UNKNOWN|proxy-configured|UNKNOWN|diagnostic-not-run-through-proxy|ERROR|proxy-interference-suspected'
        return 0
    fi

    if (( ip_attempted == 0 )); then
        printf 'UNKNOWN|ip-probe-unavailable|UNKNOWN|dns-not-attempted|UNKNOWN|diagnostic-tools-unavailable'
        return 0
    fi
    if (( ip_success == 0 && ip_attempted >= 2 && dns_success == 0 && dns_attempted >= 2 )); then
        printf 'ABSENT|corroborated-ip-and-dns-failure|ERROR|system-dns-failed|ERROR|internet-unavailable'
        return 0
    fi
    if (( ip_success == 0 )); then
        printf 'UNKNOWN|insufficient-ip-failure-evidence|UNKNOWN|dns-inconclusive|UNKNOWN|ip-reachability-inconclusive'
        return 0
    fi
    if (( dns_attempted >= 2 && dns_success == 0 )); then
        printf 'VERIFIED|ip-reachable|ERROR|system-dns-failed|ERROR|dns-failure'
        return 0
    fi
    if (( dns_success == 0 )); then
        printf 'CANDIDATE|ip-reachable-dns-inconclusive|UNKNOWN|dns-inconclusive|UNKNOWN|partial-connectivity'
        return 0
    fi
    if (( https_attempted == 0 )); then
        printf 'CANDIDATE|ip-and-dns-reachable|VERIFIED|system-dns-resolved|UNKNOWN|https-not-attempted'
        return 0
    fi
    if (( https_success == https_attempted )); then
        printf 'VERIFIED|https-validated|VERIFIED|system-dns-resolved|VERIFIED|connectivity-healthy'
        return 0
    fi
    if (( https_success > 0 )); then
        printf 'CANDIDATE|partial-connectivity|VERIFIED|system-dns-resolved|CANDIDATE|partial-connectivity'
        return 0
    fi
    case "$https_failure" in
        tls) printf 'CANDIDATE|ip-and-dns-reachable|VERIFIED|system-dns-resolved|ERROR|tls-validation-failed' ;;
        proxy) printf 'CANDIDATE|ip-and-dns-reachable|VERIFIED|system-dns-resolved|ERROR|proxy-interference-suspected' ;;
        timeout) printf 'CANDIDATE|ip-and-dns-reachable|VERIFIED|system-dns-resolved|CANDIDATE|https-timeout' ;;
        *) printf 'CANDIDATE|ip-and-dns-reachable|VERIFIED|system-dns-resolved|CANDIDATE|endpoint-specific-failure' ;;
    esac
}

claude_watch_connectivity_observations_from_classification() {
    local classification="$1"
    local observed_at="$2"
    local valid_for="$3"
    local generation="$4"
    local internet_status internet_reason dns_status dns_reason quality_status quality_reason

    IFS='|' read -r internet_status internet_reason dns_status dns_reason quality_status quality_reason <<EOF
$classification
EOF
    claude_watch_network_observation_create internet "$internet_status" phase-05 "$internet_reason" "$observed_at" "$valid_for" "$generation" || return 1
    printf '\n'
    claude_watch_network_observation_create dns "$dns_status" phase-05 "$dns_reason" "$observed_at" "$valid_for" "$generation" || return 1
    printf '\n'
    claude_watch_network_observation_create quality "$quality_status" phase-05 "$quality_reason" "$observed_at" "$valid_for" "$generation"
}
