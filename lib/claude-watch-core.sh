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
