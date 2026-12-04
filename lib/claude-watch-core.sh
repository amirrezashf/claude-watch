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

# Public-IP observations deliberately use a separate contract. A public
# address is sensitive local state, so it is held in memory only and is never
# folded into VPN, routing, connectivity, or process-policy evidence.
# record: family|status|current|previous|observed-monotonic-ms|valid-for-ms|source|generation|reason-code
claude_watch_public_ip_family_is_valid() { [[ "$1" == ipv4 || "$1" == ipv6 ]]; }
claude_watch_public_ip_status_is_valid() { case "$1" in DISABLED|UNAVAILABLE|BASELINE|CURRENT|CHANGED|STALE|ERROR|INCONSISTENT) return 0 ;; *) return 1 ;; esac; }
claude_watch_public_ipv4_is_global() {
    local address="$1" a b c d value
    IFS='.' read -r a b c d <<EOF
$address
EOF
    [[ -n "$a" && -n "$b" && -n "$c" && -n "$d" ]] || return 1
    for value in "$a" "$b" "$c" "$d"; do [[ "$value" =~ ^(0|[1-9][0-9]{0,2})$ ]] || return 1; (( value <= 255 )) || return 1; done
    (( a != 0 && a != 10 && a != 127 && a < 224 )) || return 1
    (( !(a == 100 && b >= 64 && b <= 127) )) || return 1; (( !(a == 169 && b == 254) )) || return 1; (( !(a == 172 && b >= 16 && b <= 31) )) || return 1
    (( !(a == 192 && b == 0) )) || return 1; (( !(a == 192 && b == 31 && c == 196) )) || return 1; (( !(a == 192 && b == 52 && c == 193) )) || return 1; (( !(a == 192 && b == 88 && c == 99) )) || return 1; (( !(a == 192 && b == 168) )) || return 1; (( !(a == 192 && b == 175 && c == 48) )) || return 1; (( !(a == 198 && (b == 18 || b == 19)) )) || return 1; (( !(a == 198 && b == 51 && c == 100) )) || return 1; (( !(a == 203 && b == 0 && c == 113) )) || return 1
}
claude_watch_public_ipv6_is_global() {
    local address="$1"; [[ "$address" != *%* ]] || return 1
    perl -MSocket=AF_INET6,inet_pton -e 'my $p=inet_pton(AF_INET6,shift) or exit 1; my @b=unpack("C16",$p); my $z=!(scalar grep {$_ != 0} @b); my $l=!(scalar grep {$_ != 0} @b[0..14]) && $b[15] == 1; my $m=!(scalar grep {$_ != 0} @b[0..9]) && $b[10] == 255 && $b[11] == 255; exit 1 if $z || $l || $m; exit 1 if ($b[0]&0xfe)==0xfc; exit 1 if $b[0]==0xfe && ($b[1]&0xc0)==0x80; exit 1 if $b[0]==0xff; exit 1 if $b[0]==0x20 && $b[1]==0x01 && $b[2]==0x0d && $b[3]==0xb8; exit 1 unless ($b[0]&0xe0)==0x20;' "$address"
}
claude_watch_public_ip_is_global() { case "$1" in ipv4) claude_watch_public_ipv4_is_global "$2" ;; ipv6) claude_watch_public_ipv6_is_global "$2" ;; *) return 1 ;; esac; }
claude_watch_public_ip_endpoint_list_is_valid() {
    local endpoints="$1" endpoint host count=0
    [[ -n "$endpoints" && "$endpoints" =~ ^[A-Za-z0-9.:,/_~?=%-]+$ ]] || return 1
    while IFS= read -r endpoint; do
        [[ -n "$endpoint" && "$endpoint" =~ ^https://[A-Za-z0-9][A-Za-z0-9.-]*([/][A-Za-z0-9._~?=%/-]*)?$ ]] || return 1
        host=${endpoint#https://}; host=${host%%/*}
        [[ "$host" != localhost && "$host" != *.local && "$host" != *..* && "$host" != .* && "$host" != *. && "$host" =~ [A-Za-z] ]] || return 1
        count=$((count + 1)); (( count <= 3 )) || return 1
    done <<EOF
$(printf '%s' "$endpoints" | tr ',' '\n')
EOF
    (( count > 0 ))
}
claude_watch_public_ip_observation_field() { [[ "$2" =~ ^[1-9]$ ]] || return 1; printf '%s\n' "$1" | awk -F '|' -v field="$2" 'NF == 9 { print $field }'; }
claude_watch_public_ip_observation_create() {
    local family="$1" status="$2" current="$3" previous="$4" observed_at="$5" valid_for="$6" source="$7" generation="$8" reason="$9"
    claude_watch_public_ip_family_is_valid "$family" && claude_watch_public_ip_status_is_valid "$status" && { [[ -z "$current" ]] || claude_watch_public_ip_is_global "$family" "$current"; } && { [[ -z "$previous" ]] || claude_watch_public_ip_is_global "$family" "$previous"; } && claude_watch_network_nonnegative_integer "$observed_at" && claude_watch_network_nonnegative_integer "$valid_for" && claude_watch_network_safe_token "$source" && claude_watch_network_nonnegative_integer "$generation" && claude_watch_network_safe_token "$reason" || return 1
    case "$status" in BASELINE|CURRENT|CHANGED) [[ -n "$current" ]] || return 1 ;; esac
    printf '%s|%s|%s|%s|%s|%s|%s|%s|%s' "$family" "$status" "$current" "$previous" "$observed_at" "$valid_for" "$source" "$generation" "$reason"
}
claude_watch_public_ip_observation_is_valid() { local f s c p o v src g r; IFS='|' read -r f s c p o v src g r <<EOF
$1
EOF
 [[ -n "$r" ]] && claude_watch_public_ip_observation_create "$f" "$s" "$c" "$p" "$o" "$v" "$src" "$g" "$r" >/dev/null; }
claude_watch_public_ip_observation_status() { local o v g; claude_watch_public_ip_observation_is_valid "$1" || { printf ERROR; return; }; o=$(claude_watch_public_ip_observation_field "$1" 5); v=$(claude_watch_public_ip_observation_field "$1" 6); g=$(claude_watch_public_ip_observation_field "$1" 8); if [[ "$g" != "$3" || "$2" -lt "$o" || $(( $2 - o )) -gt "$v" ]]; then printf STALE; else claude_watch_public_ip_observation_field "$1" 2; fi; }
claude_watch_public_ip_observation_apply_success() { local r="$1" a="$2" src="$3" now="$4" valid="$5" gen="$6" f c p; claude_watch_public_ip_observation_is_valid "$r" || return 1; f=$(claude_watch_public_ip_observation_field "$r" 1); claude_watch_public_ip_is_global "$f" "$a" || return 1; c=$(claude_watch_public_ip_observation_field "$r" 3); p=$(claude_watch_public_ip_observation_field "$r" 4); if [[ -z "$c" ]]; then claude_watch_public_ip_observation_create "$f" BASELINE "$a" '' "$now" "$valid" "$src" "$gen" initial-observation; elif [[ "$c" == "$a" ]]; then claude_watch_public_ip_observation_create "$f" CURRENT "$a" "$p" "$now" "$valid" "$src" "$gen" unchanged-observation; else claude_watch_public_ip_observation_create "$f" CHANGED "$a" "$c" "$now" "$valid" "$src" "$gen" address-changed; fi; }
claude_watch_public_ip_normalize_response() { local f="$1" response="$2" address; (( ${#response} <= 128 )) || return 1; address=${response%$'\r'}; [[ -n "$address" && "$address" != *$'\r'* && "$address" != *$'\n'* && "$address" != *' '* && "$address" != *$'\t'* ]] || return 1; claude_watch_public_ip_is_global "$f" "$address" || return 1; printf '%s' "$address"; }
claude_watch_public_ip_select_consensus() { local f="$1" cs="$2" src a selected='' count=0; while IFS='|' read -r src a; do [[ -n "$src" && -n "$a" ]] || continue; claude_watch_network_safe_token "$src" || continue; a=$(claude_watch_public_ip_normalize_response "$f" "$a") || continue; if [[ -z "$selected" ]]; then selected="$a"; elif [[ "$selected" != "$a" ]]; then return 2; fi; count=$((count+1)); done <<EOF
$cs
EOF
 (( count > 0 )) || return 1; printf '%s' "$selected"; }
claude_watch_public_ip_observation_mark_unavailable() { local r="$1" s="$2" reason="$3" now="$4" valid="$5" gen="$6" f c p src; [[ "$s" == DISABLED || "$s" == UNAVAILABLE || "$s" == STALE || "$s" == ERROR || "$s" == INCONSISTENT ]] || return 1; claude_watch_public_ip_observation_is_valid "$r" || return 1; f=$(claude_watch_public_ip_observation_field "$r" 1); c=$(claude_watch_public_ip_observation_field "$r" 3); p=$(claude_watch_public_ip_observation_field "$r" 4); src=$(claude_watch_public_ip_observation_field "$r" 7); claude_watch_public_ip_observation_create "$f" "$s" "$c" "$p" "$now" "$valid" "$src" "$gen" "$reason"; }
claude_watch_public_ip_observation_apply_candidates() { local r="$1" cs="$2" src="$3" now="$4" valid="$5" gen="$6" selected result; selected=$(claude_watch_public_ip_select_consensus "$(claude_watch_public_ip_observation_field "$r" 1)" "$cs"); result=$?; case "$result" in 0) claude_watch_public_ip_observation_apply_success "$r" "$selected" "$src" "$now" "$valid" "$gen" ;; 1) claude_watch_public_ip_observation_mark_unavailable "$r" ERROR all-endpoints-failed "$now" "$valid" "$gen" ;; 2) claude_watch_public_ip_observation_mark_unavailable "$r" INCONSISTENT endpoint-disagreement "$now" "$valid" "$gen" ;; *) return 1 ;; esac; }
claude_watch_public_ip_probe_allowed() { [[ "$(claude_watch_network_effective_status "$1" "$4" "$5")" == VERIFIED ]] && [[ "$(claude_watch_network_effective_status "$2" "$4" "$5")" == VERIFIED ]] && [[ "$(claude_watch_network_effective_status "$3" "$4" "$5")" == ENFORCED ]]; }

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
