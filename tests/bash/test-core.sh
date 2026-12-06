#!/bin/bash
set -u

TEST_DIR=$(cd "$(dirname "$0")" && pwd -P)
ROOT_DIR=$(cd "$TEST_DIR/../.." && pwd -P)
. "$ROOT_DIR/lib/claude-watch-core.sh"
CLAUDE_WATCH_LIBRARY=true
. "$ROOT_DIR/claude-watch.sh"

failures=0

assert_equals() {
    local expected="$1"
    local actual="$2"
    local label="$3"
    if [[ "$expected" != "$actual" ]]; then
        printf 'FAIL: %s (expected %s, got %s)\n' "$label" "$expected" "$actual" >&2
        failures=$((failures + 1))
    fi
}

assert_fails() {
    local label="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        printf 'FAIL: %s unexpectedly succeeded\n' "$label" >&2
        failures=$((failures + 1))
    fi
}

assert_equals 'Work VPN' "$(claude_watch_parse_connected_services < "$TEST_DIR/../fixtures/macos/scutil-nc-connected.txt")" 'connected-service fixture'
assert_equals 'utun2, utun4' "$(claude_watch_parse_nwi_tunnels < "$TEST_DIR/../fixtures/macos/scutil-nwi-tunnels.txt")" 'active-tunnel fixture'
assert_equals 'utun3' "$(claude_watch_parse_routed_tunnels < "$TEST_DIR/../fixtures/macos/netstat-routes.txt")" 'routed-tunnel fixture'
assert_equals '' "$(printf 'unavailable command output\n' | claude_watch_parse_connected_services)" 'unavailable service output'
assert_equals '' "$(printf 'malformed output\n' | claude_watch_parse_nwi_tunnels)" 'malformed interface output'
assert_equals '' "$(printf 'malformed output\n' | claude_watch_parse_routed_tunnels)" 'malformed route output'
assert_equals $'12\n34' "$(claude_watch_normalize_pids < "$TEST_DIR/../fixtures/macos/pgrep-output.txt")" 'process-enumeration fixture normalization'

assert_equals 'America/New_York' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran connected false false)" 'connected target'
assert_equals 'Asia/Tehran' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran connected true false)" 'Iran hold target'
assert_equals 'America/New_York' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran connected true true)" 'running releases Iran hold'
assert_equals 'Asia/Tehran' "$(claude_watch_target_timezone_for_state America/New_York Asia/Tehran disconnected false true)" 'disconnected target'
assert_fails 'unknown VPN state' claude_watch_target_timezone_for_state America/New_York Asia/Tehran unknown false false
assert_equals 'prompt' "$(claude_watch_timezone_action_for_authorization false)" 'unauthorized action'
assert_equals 'change' "$(claude_watch_timezone_action_for_authorization true)" 'authorized action'
assert_fails 'unknown authorization state' claude_watch_timezone_action_for_authorization unknown

# Process metadata remains literal when accumulated for later identity checks.
# This is defense in depth: valid production callers use only these private
# accumulator variables, and no record text is interpreted as shell syntax.
CLAUDE_WATCH_UNKNOWN_PROCESSES=''
phase13_append_marker=unchanged
phase13_literal_record='unsafe"; phase13_append_marker=changed; #'
claude_watch_append_record CLAUDE_WATCH_UNKNOWN_PROCESSES "$phase13_literal_record"
assert_equals unchanged "$phase13_append_marker" 'process record text is never executed'
assert_equals "$phase13_literal_record" "$CLAUDE_WATCH_UNKNOWN_PROCESSES" 'process record is retained literally'
assert_fails 'process accumulator rejects an unexpected variable' \
    claude_watch_append_record phase13_append_marker safe

vpn_observation=$(claude_watch_network_observation_create vpn CANDIDATE fixture legacy-service-connected 100 50 7)
assert_equals 'CANDIDATE' "$(claude_watch_network_effective_status "$vpn_observation" 150 7)" 'fresh candidate observation'
assert_equals 'STALE' "$(claude_watch_network_effective_status "$vpn_observation" 151 7)" 'expired observation becomes stale'
assert_equals 'STALE' "$(claude_watch_network_effective_status "$vpn_observation" 120 8)" 'obsolete generation becomes stale'
assert_equals 'STALE' "$(claude_watch_network_effective_status "$vpn_observation" 99 7)" 'backwards fallback clock becomes stale'
assert_equals 'stop-process|vpn-candidate-unverified' "$(claude_watch_network_policy_evaluate "$vpn_observation" 120 7)" 'candidate policy is fail-closed'
vpn_verified_observation=$(claude_watch_network_observation_create vpn VERIFIED fixture route-interface-correlated 100 50 7)
assert_equals 'allow-process|verified-vpn' "$(claude_watch_network_policy_evaluate "$vpn_verified_observation" 120 7)" 'verified policy allows existing process behavior'
vpn_error_observation=$(claude_watch_network_observation_create vpn ERROR fixture legacy-command-failed 100 50 7)
assert_equals 'stop-process|legacy-vpn-error' "$(claude_watch_network_policy_evaluate "$vpn_error_observation" 120 7)" 'failed legacy collection is fail-closed'
for phase13_vpn_status in UNKNOWN CANDIDATE VERIFIED ABSENT ERROR STALE NOT_IMPLEMENTED UNAVAILABLE ENFORCED; do
    phase13_vpn_observation=$(claude_watch_network_observation_create vpn "$phase13_vpn_status" fixture phase13-invariant 100 50 7)
    if [[ "$phase13_vpn_status" == VERIFIED ]]; then
        assert_equals 'allow-process|verified-vpn' \
            "$(claude_watch_network_policy_evaluate "$phase13_vpn_observation" 120 7)" \
            "Phase 13 fail-closed VPN policy invariant: $phase13_vpn_status"
    else
        assert_equals stop-process \
            "$(claude_watch_network_policy_evaluate "$phase13_vpn_observation" 120 7 | awk -F '|' '{ print $1 }')" \
            "Phase 13 fail-closed VPN policy invariant: $phase13_vpn_status"
    fi
done
assert_fails 'invalid network status rejected' claude_watch_network_observation_create vpn CONNECTED fixture invalid 0 1 1
assert_fails 'malformed network observation rejected' claude_watch_network_observation_is_valid 'vpn|CANDIDATE|fixture'
protection_observation=$(claude_watch_network_observation_create protection UNAVAILABLE phase-07 macos-network-extension-unavailable 100 50 7)
assert_equals 'UNAVAILABLE' "$(claude_watch_network_effective_status "$protection_observation" 120 7)" 'unavailable enforcement is explicit and fresh'

# Phase 10 lifecycle fixtures are pure state transitions. They never watch a
# real Dynamic Store key, change a route, or start a diagnostics worker.
lifecycle_state=$(claude_watch_lifecycle_state_new)
assert_equals '0' "$(claude_watch_lifecycle_generation "$lifecycle_state")" 'lifecycle starts at generation zero'
assert_equals 'startup' "$(claude_watch_lifecycle_reason "$lifecycle_state")" 'lifecycle starts with startup reason'
lifecycle_state=$(claude_watch_lifecycle_invalidate "$lifecycle_state" network-event 100 250)
assert_equals '1' "$(claude_watch_lifecycle_generation "$lifecycle_state")" 'network event advances generation'
assert_equals 'true' "$(printf '%s\n' "$lifecycle_state" | awk -F '|' '{ print $4 }')" 'network event requires revalidation'
assert_equals "$lifecycle_state" "$(claude_watch_lifecycle_invalidate "$lifecycle_state" network-event 200 250)" 'duplicate event storm is coalesced'
lifecycle_state=$(claude_watch_lifecycle_invalidate "$lifecycle_state" resume-detected 200 250)
assert_equals '2' "$(claude_watch_lifecycle_generation "$lifecycle_state")" 'resume advances generation despite event debounce'
lifecycle_state=$(claude_watch_lifecycle_revalidation_complete "$lifecycle_state")
assert_equals 'false' "$(printf '%s\n' "$lifecycle_state" | awk -F '|' '{ print $4 }')" 'revalidation completion is explicit'
assert_fails 'invalid lifecycle reason rejected' claude_watch_lifecycle_invalidate "$lifecycle_state" trusted-wifi 300 250
assert_fails 'backwards lifecycle time rejected' claude_watch_lifecycle_invalidate "$lifecycle_state" network-event 199 250

# Phase 08 pure public-IP state never contacts an endpoint.  These fixtures
# prove address-family validation, baseline/change deduplication, disagreement,
# stale cache labelling, and the mandatory enforcement gate.
assert_equals 'true' "$(claude_watch_public_ip_is_global ipv4 8.8.8.8 && printf true || printf false)" 'public IPv4 accepted'
assert_equals 'true' "$(claude_watch_public_ip_is_global ipv6 2606:4700:4700::1111 && printf true || printf false)" 'public IPv6 accepted'
assert_fails 'private IPv4 rejected' claude_watch_public_ip_is_global ipv4 10.0.0.1
assert_fails 'IPv4 documentation address rejected' claude_watch_public_ip_is_global ipv4 203.0.113.8
assert_fails 'IPv6 loopback rejected' claude_watch_public_ip_is_global ipv6 ::1
assert_fails 'IPv6 documentation address rejected' claude_watch_public_ip_is_global ipv6 2001:db8::1
assert_fails 'family mismatch rejected' claude_watch_public_ip_is_global ipv4 2606:4700:4700::1111
assert_equals '8.8.8.8' "$(claude_watch_public_ip_normalize_response ipv4 $'8.8.8.8\r')" 'CRLF text response normalized'
assert_fails 'oversized public-IP response rejected' claude_watch_public_ip_normalize_response ipv4 "$(awk 'BEGIN { for (i = 0; i < 129; i++) printf "x" }')"
assert_equals 'true' "$(claude_watch_public_ip_endpoint_list_is_valid 'https://api.ipify.org,https://example.com/ip' && printf true || printf false)" 'HTTPS endpoint list accepted'
assert_fails 'unsafe endpoint scheme rejected' claude_watch_public_ip_endpoint_list_is_valid 'http://127.0.0.1'
assert_fails 'local endpoint rejected' claude_watch_public_ip_endpoint_list_is_valid 'https://localhost'
assert_fails 'IP-literal endpoint rejected' claude_watch_public_ip_endpoint_list_is_valid 'https://127.0.0.1'
public_ipv4=$(claude_watch_public_ip_observation_create ipv4 DISABLED '' '' 0 0 phase-08 0 monitoring-disabled)
public_ipv4=$(claude_watch_public_ip_observation_apply_success "$public_ipv4" 8.8.8.8 ipify 100 50 7)
assert_equals 'BASELINE' "$(claude_watch_public_ip_observation_field "$public_ipv4" 2)" 'first public IPv4 is a baseline'
public_ipv4=$(claude_watch_public_ip_observation_apply_success "$public_ipv4" 8.8.8.8 ipify 120 50 7)
assert_equals 'CURRENT' "$(claude_watch_public_ip_observation_field "$public_ipv4" 2)" 'unchanged public IPv4 is not a duplicate event'
public_ipv4=$(claude_watch_public_ip_observation_apply_success "$public_ipv4" 1.1.1.1 ipify 140 50 7)
assert_equals 'CHANGED' "$(claude_watch_public_ip_observation_field "$public_ipv4" 2)" 'comparable public IPv4 change is emitted'
assert_equals '8.8.8.8' "$(claude_watch_public_ip_observation_field "$public_ipv4" 4)" 'previous public IPv4 retained on change'
public_ipv4=$(claude_watch_public_ip_observation_apply_candidates "$public_ipv4" $'ipify|1.1.1.1\nother|8.8.8.8' phase-08 160 50 7)
assert_equals 'INCONSISTENT' "$(claude_watch_public_ip_observation_field "$public_ipv4" 2)" 'endpoint disagreement is not a change'
assert_equals '1.1.1.1' "$(claude_watch_public_ip_observation_field "$public_ipv4" 3)" 'disagreement preserves last-known address'
public_ipv4=$(claude_watch_public_ip_observation_apply_candidates "$public_ipv4" 'ipify|10.0.0.1' phase-08 170 50 7)
assert_equals 'ERROR' "$(claude_watch_public_ip_observation_field "$public_ipv4" 2)" 'invalid endpoint result is explicit failure'
assert_equals 'STALE' "$(claude_watch_public_ip_observation_status "$public_ipv4" 221 7)" 'cached public IP becomes stale'
routing_verified_observation=$(claude_watch_network_observation_create routing VERIFIED fixture route-correlated 100 50 7)
enforced_protection_observation=$(claude_watch_network_observation_create protection ENFORCED fixture adapter-verified 100 50 7)
assert_fails 'unavailable enforcement blocks public-IP probes' claude_watch_public_ip_probe_allowed "$vpn_verified_observation" "$routing_verified_observation" "$protection_observation" 120 7
assert_equals 'true' "$(claude_watch_public_ip_probe_allowed "$vpn_verified_observation" "$routing_verified_observation" "$enforced_protection_observation" 120 7 && printf true || printf false)" 'only verified routing and enforcement permit public-IP probe dispatch'
PUBLIC_IP_MONITORING=enabled
NETWORK_OBSERVATION_FRESH_MS=5000
CLAUDE_WATCH_VPN_OBSERVATION="$vpn_verified_observation"
CLAUDE_WATCH_ROUTING_OBSERVATION="$routing_verified_observation"
CLAUDE_WATCH_PROTECTION_OBSERVATION="$protection_observation"
claude_watch_initialize_public_ip_observations
claude_watch_refresh_public_ip_availability 120 7
assert_equals 'UNAVAILABLE' "$(claude_watch_public_ip_observation_field "$CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION" 2)" 'enabled monitoring remains unavailable without enforcement'
assert_equals 'enforcement-or-route-unverified' "$(claude_watch_public_ip_observation_field "$CLAUDE_WATCH_PUBLIC_IPV4_OBSERVATION" 9)" 'no route-only public-IP probe path exists'
PUBLIC_IP_MONITORING=disabled

# Phase 11 metrics are pure fixture data. They do not invoke ping, resolve a
# name, alter a route, or start a worker.  Local errors/cancellation must not
# become packet loss, and reply gaps do not create a jitter delta.
assert_equals '4|3|1|1|1|20.00|20.00|25.00' \
    "$(claude_watch_quality_samples_metrics 'reply:10,reply:30,timeout,reply:20,error,cancelled')" 'quality metrics separate replies timeouts errors and cancellation'
assert_equals '2|2|0|0|0|1.00|1.00|0.00' \
    "$(claude_watch_quality_samples_metrics 'reply:0.5,reply:1.5')" 'fractional RTT values preserve precision'
assert_equals '3|0|3|0|0|-|-|100.00' \
    "$(claude_watch_quality_samples_metrics 'timeout,timeout,timeout')" 'total ICMP loss remains explicit without RTT metrics'
quality_good=$(claude_watch_quality_observation_from_samples ipv4 1.1.1.1 'reply:80,reply:100,reply:90,reply:110' 200 50 7 3)
assert_equals 'GOOD' "$(printf '%s\n' "$quality_good" | awk -F '|' '{ print $5 }')" 'median, jitter and zero loss classify as good'
assert_equals 'STABLE' "$(printf '%s\n' "$quality_good" | awk -F '|' '{ print $6 }')" 'all replies and good quality are stable'
quality_total_loss=$(claude_watch_quality_observation_from_samples ipv4 1.1.1.1 'timeout,timeout,timeout' 200 50 7 3)
assert_equals 'UNKNOWN' "$(printf '%s\n' "$quality_total_loss" | awk -F '|' '{ print $5 }')" 'total loss lacks successful RTT evidence and is unknown overall'
assert_equals '100.00' "$(printf '%s\n' "$quality_total_loss" | awk -F '|' '{ print $14 }')" 'total ICMP loss percentage is retained'
assert_equals 'STALE' "$(claude_watch_quality_observation_status "$quality_good" 251 7)" 'expired quality observation is stale'
assert_equals 'STALE' "$(claude_watch_quality_observation_status "$quality_good" 200 8)" 'obsolete quality generation is stale'
assert_equals 'GOOD|GOOD|0' "$(claude_watch_quality_hysteresis_next UNKNOWN UNKNOWN 0 GOOD)" 'first complete quality window is displayed'
assert_equals 'GOOD|POOR|1' "$(claude_watch_quality_hysteresis_next GOOD GOOD 0 POOR)" 'first adverse transition is held by hysteresis'
assert_equals 'POOR|POOR|0' "$(claude_watch_quality_hysteresis_next GOOD POOR 1 POOR)" 'second adverse window completes hysteresis transition'
assert_equals 'UNKNOWN|UNKNOWN|0' "$(claude_watch_quality_hysteresis_next GOOD GOOD 0 UNKNOWN)" 'insufficient evidence never reuses a healthy status'
assert_fails 'malformed quality sample is rejected' claude_watch_quality_samples_metrics 'reply:10,localized-output'
assert_fails 'private quality destination is rejected' claude_watch_quality_destination_is_valid ipv4 10.0.0.1
QUALITY_MONITORING=enabled
QUALITY_IPV4_DESTINATION=1.1.1.1
QUALITY_IPV6_DESTINATION=2606:4700:4700::1111
claude_watch_initialize_quality_observations
claude_watch_refresh_quality_availability 120 7
assert_equals 'UNAVAILABLE' "$(printf '%s\n' "$CLAUDE_WATCH_QUALITY_IPV4_OBSERVATION" | awk -F '|' '{ print $4 }')" 'unavailable enforcement blocks quality probe dispatch'
assert_equals 'enforcement-or-route-unverified' "$(printf '%s\n' "$CLAUDE_WATCH_QUALITY_IPV4_OBSERVATION" | awk -F '|' '{ print $19 }')" 'quality has no route-only ICMP path'
QUALITY_MONITORING=disabled

# Phase 09 fixtures are pure: a resolver configuration never becomes flow
# evidence, and only an explicitly supplied authorized observer result can
# produce a limited observed-path verdict.
dns_configuration_summary=$(printf '%s\n' \
    'resolver #1' \
    '  search domain[0] : corp.example' \
    '  nameserver[0] : 10.0.0.53' \
    '  if_index : 14 (utun3)' \
    'resolver #2' \
    '  nameserver[0] : 2001:db8:53::53' | claude_watch_dns_configuration_summary)
assert_equals '2|1|1|1|1|0' "$dns_configuration_summary" 'DNS configuration counters preserve no resolver values'
assert_equals 'true' "$(claude_watch_dns_configuration_summary_is_valid "$dns_configuration_summary" && printf true || printf false)" 'DNS configuration summary is valid'
dns_configuration_observation=$(claude_watch_dns_configuration_observation_from_summary "$dns_configuration_summary" 100 50 7)
assert_equals 'CANDIDATE' "$(claude_watch_network_observation_field "$dns_configuration_observation" 2)" 'configured resolvers are not treated as observed traffic'
assert_equals 'ERROR' "$(claude_watch_network_observation_field "$(claude_watch_dns_leak_observation_from_evidence unauthorized 100 50 7)" 2)" 'unauthorized DNS flow is a confirmed violation'
assert_equals 'VERIFIED' "$(claude_watch_network_observation_field "$(claude_watch_dns_leak_observation_from_evidence approved-split 100 50 7)" 2)" 'approved split-DNS exception is not a leak'
assert_equals 'UNAVAILABLE' "$(claude_watch_network_observation_field "$(claude_watch_dns_leak_observation_from_evidence unavailable 100 50 7)" 2)" 'missing DNS-flow visibility is never clean'
assert_equals 'ERROR' "$(claude_watch_network_observation_field "$(claude_watch_traffic_path_observation_from_evidence unauthorized 100 50 7)" 2)" 'unauthorized application egress is a confirmed violation'
assert_equals 'UNKNOWN' "$(claude_watch_network_observation_field "$(claude_watch_traffic_path_observation_from_evidence delegated 100 50 7)" 2)" 'delegated application flow stays unknown'
assert_equals 'UNAVAILABLE' "$(claude_watch_network_observation_field "$(claude_watch_traffic_path_observation_from_evidence unavailable 100 50 7)" 2)" 'missing app-flow visibility is never clean'
assert_fails 'malformed DNS configuration summary rejected' claude_watch_dns_configuration_summary_is_valid '1|2|0|0|0|0'
assert_fails 'route-only evidence cannot dispatch Phase 09 active probes' claude_watch_phase09_active_probe_allowed "$vpn_verified_observation" "$routing_verified_observation" "$protection_observation" 120 7
assert_equals 'true' "$(claude_watch_phase09_active_probe_allowed "$vpn_verified_observation" "$routing_verified_observation" "$enforced_protection_observation" 120 7 && printf true || printf false)" 'only verified routing and enforcement permit Phase 09 active probes'

policy_nonce='0123456789abcdef0123456789abcdef'
prepared_policy=$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" VERIFIED utun3 VERIFIED VERIFIED VERIFIED tcp-udp none 7 7)
assert_equals "prepared|12|$policy_nonce|utun3|ipv4-ipv6|tcp-udp|7" "$prepared_policy" 'complete enforcement policy is serialized deterministically'
assert_equals 'true' "$(claude_watch_enforcement_policy_is_valid "$prepared_policy" && printf true || printf false)" 'prepared enforcement policy is valid'
assert_equals 'rejected|IDENTITY_AMBIGUOUS' "$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" CANDIDATE utun3 VERIFIED VERIFIED VERIFIED tcp-udp none 7 7)" 'ambiguous identity is rejected'
assert_equals 'rejected|TUNNEL_UNKNOWN' "$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" VERIFIED en0 VERIFIED VERIFIED VERIFIED tcp-udp none 7 7)" 'physical interface is rejected'
assert_equals 'rejected|IP_FAMILY_COVERAGE_INCOMPLETE' "$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" VERIFIED utun3 VERIFIED VERIFIED CANDIDATE tcp-udp none 7 7)" 'incomplete IPv6 coverage is rejected'
assert_equals 'rejected|PROTOCOL_COVERAGE_INCOMPLETE' "$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" VERIFIED utun3 VERIFIED VERIFIED VERIFIED tcp none 7 7)" 'incomplete protocol coverage is rejected'
assert_equals 'rejected|DELEGATED_FLOW_UNATTRIBUTED' "$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" VERIFIED utun3 VERIFIED VERIFIED VERIFIED tcp-udp UNKNOWN 7 7)" 'unknown delegated flow is rejected'
assert_equals 'rejected|STALE_GENERATION' "$(claude_watch_enforcement_policy_prepare 12 "$policy_nonce" VERIFIED utun3 VERIFIED VERIFIED VERIFIED tcp-udp none 7 8)" 'stale policy generation is rejected'
assert_equals 'rejected|INVALID_POLICY_INPUT' "$(claude_watch_enforcement_policy_prepare 0 bad VERIFIED utun3 VERIFIED VERIFIED VERIFIED tcp-udp none 7 7)" 'malformed revision and nonce are rejected'
assert_equals 'READY' "$(claude_watch_enforcement_transition UNAVAILABLE capability-ready)" 'adapter lifecycle becomes ready only after capability check'
assert_equals 'INSTALLING' "$(claude_watch_enforcement_transition READY install-requested)" 'adapter lifecycle enters installation'
assert_equals 'ENFORCED' "$(claude_watch_enforcement_transition INSTALLING install-verified)" 'only verified installation reaches enforced model state'
assert_equals 'DEGRADED' "$(claude_watch_enforcement_transition ENFORCED tunnel-replaced)" 'tunnel replacement degrades enforcement model state'
assert_equals 'WITHDRAWN' "$(claude_watch_enforcement_transition INSTALLING withdraw-verified)" 'verified withdrawal reaches withdrawn model state'
assert_fails 'invalid enforcement lifecycle transition is rejected' claude_watch_enforcement_transition READY install-verified

# Phase 16 reference-model fixtures validate a versioned request envelope,
# strict nonce/revision/generation handling, exact ownership, and restrictive
# lifecycle changes. They do not create IPC, authenticate a client, install a
# system extension, or change the monitor's UNAVAILABLE runtime state.
request_nonce='fedcba9876543210fedcba9876543210'
model_state=$(claude_watch_enforcement_model_new)
assert_equals 'UNAVAILABLE|0|-|0|-|0' "$model_state" 'enforcement reference model starts unavailable'
assert_equals 'UNAVAILABLE|UNTRUSTED_CLIENT' "$(claude_watch_enforcement_model_discover cw-enforcement-v1 untrusted ready)" 'discovery rejects an untrusted synthetic caller'
assert_equals 'UNAVAILABLE|missing-entitlement' "$(claude_watch_enforcement_model_discover cw-enforcement-v1 authenticated-host missing-entitlement)" 'discovery preserves unavailable entitlement state'
assert_equals 'READY|cw-enforcement-v1' "$(claude_watch_enforcement_model_discover cw-enforcement-v1 authenticated-host ready)" 'discovery fixture advertises only the supported schema'
model_state=$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v1 authenticated-host "$prepared_policy" "$request_nonce" 100 200)
assert_equals "READY|12|$policy_nonce|7|$request_nonce|200" "$model_state" 'versioned request prepares an exact policy revision'
assert_equals 'rejected|UNTRUSTED_CLIENT' "$(claude_watch_enforcement_model_prepare "$(claude_watch_enforcement_model_new)" cw-enforcement-v1 untrusted "$prepared_policy" "$request_nonce" 100 200)" 'prepare rejects an untrusted synthetic caller'
assert_equals 'rejected|NONCE_REUSE' "$(claude_watch_enforcement_model_prepare "$(claude_watch_enforcement_model_new)" cw-enforcement-v1 authenticated-host "$prepared_policy" "$policy_nonce" 100 200)" 'request and policy nonces must be distinct'
assert_equals 'rejected|STALE_REVISION' "$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v1 authenticated-host "$prepared_policy" '11111111111111111111111111111111' 100 200)" 'repeated policy revision is rejected'
assert_equals 'rejected|UNSUPPORTED_PROTOCOL_VERSION' "$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v2 authenticated-host "$prepared_policy" '11111111111111111111111111111111' 100 200)" 'unknown protocol version is rejected'
assert_equals 'rejected|INVALID_OR_EXPIRED_DEADLINE' "$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v1 authenticated-host "$prepared_policy" '11111111111111111111111111111111' 200 200)" 'expired request is rejected'
assert_equals 'rejected|INVALID_OR_EXPIRED_DEADLINE' "$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v1 authenticated-host "$prepared_policy" '11111111111111111111111111111111' 100 30101)" 'unbounded request window is rejected'
next_policy='prepared|13|11111111111111111111111111111111|utun3|ipv4-ipv6|tcp-udp|7'
assert_equals 'rejected|REPLAYED_NONCE' "$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v1 authenticated-host "$next_policy" "$request_nonce" 100 200)" 'replayed request nonce is rejected'
stale_generation_policy='prepared|13|11111111111111111111111111111111|utun3|ipv4-ipv6|tcp-udp|6'
assert_equals 'rejected|STALE_GENERATION' "$(claude_watch_enforcement_model_prepare "$model_state" cw-enforcement-v1 authenticated-host "$stale_generation_policy" '22222222222222222222222222222222' 100 200)" 'older lifecycle generation is rejected'
assert_equals 'rejected|UNTRUSTED_CLIENT' "$(claude_watch_enforcement_model_install "$model_state" 12 "$policy_nonce" untrusted "$request_nonce" 120 complete)" 'install rejects an untrusted synthetic caller'
model_state=$(claude_watch_enforcement_model_install "$model_state" 12 "$policy_nonce" authenticated-host "$request_nonce" 120 complete)
assert_equals "INSTALLING|12|$policy_nonce|7|$request_nonce|200" "$model_state" 'complete owned install remains unverified'
assert_equals 'rejected|INSTALL_NOT_PREPARED' "$(claude_watch_enforcement_model_install "$model_state" 12 "$policy_nonce" authenticated-host "$request_nonce" 121 complete)" 'second install cannot bypass serialized state'
assert_equals 'rejected|REQUEST_MISMATCH' "$(claude_watch_enforcement_model_verify "$model_state" 12 "$policy_nonce" authenticated-host '11111111111111111111111111111111' 130 complete)" 'replayed or substituted verify nonce is rejected'
model_state=$(claude_watch_enforcement_model_verify "$model_state" 12 "$policy_nonce" authenticated-host "$request_nonce" 130 complete)
assert_equals "ENFORCED|12|$policy_nonce|7|$request_nonce|200" "$model_state" 'model requires exact complete ownership before enforced state'
model_state=$(claude_watch_enforcement_model_invalidate "$model_state" tunnel-replaced)
assert_equals "DEGRADED|12|$policy_nonce|7|$request_nonce|200" "$model_state" 'tunnel replacement makes the reference model restrictive'
for model_failure_reason in tunnel-lost adapter-crashed monitor-exited sleep-wake consent-revoked; do
    assert_equals DEGRADED "$(claude_watch_enforcement_model_invalidate "ENFORCED|12|$policy_nonce|7|$request_nonce|200" "$model_failure_reason" | awk -F '|' '{ print $1 }')" "failure model stays restrictive: $model_failure_reason"
done
model_state=$(claude_watch_enforcement_model_withdraw "$model_state" 12 "$policy_nonce" authenticated-host foreign-or-unknown)
assert_equals "ERROR|12|$policy_nonce|7|$request_nonce|200" "$model_state" 'ambiguous cleanup cannot claim withdrawal'
model_state=$(claude_watch_enforcement_model_withdraw "$model_state" 12 "$policy_nonce" authenticated-host exact-owned-none)
assert_equals "WITHDRAWN|12|$policy_nonce|7|$request_nonce|200" "$model_state" 'exact owned cleanup is the only withdrawal success'
partial_model=$(claude_watch_enforcement_model_prepare "$(claude_watch_enforcement_model_new)" cw-enforcement-v1 authenticated-host "$prepared_policy" "$request_nonce" 100 200)
partial_model=$(claude_watch_enforcement_model_install "$partial_model" 12 "$policy_nonce" authenticated-host "$request_nonce" 120 partial)
assert_equals "PARTIAL|12|$policy_nonce|7|$request_nonce|200" "$partial_model" 'partial install never reaches enforced state'
assert_equals 'cw-enforcement-v1|WITHDRAWN|12|0123456789ab|CLEANUP_OK' "$(claude_watch_enforcement_model_redacted_receipt "$model_state" CLEANUP_OK)" 'receipt redacts the policy nonce'

route_fixture=$'Destination Gateway Flags Netif\ndefault 10.0.0.1 UGSc utun3\n0/1 10.0.0.1 UGSc utun3\n128/1 10.0.0.1 UGSc utun3'
route_records=$(printf '%s\n' "$route_fixture" | claude_watch_parse_route_interfaces)
assert_equals 'default' "$(claude_watch_route_coverage_for_interface "$route_records" ipv4 utun3)" 'IPv4 default route is correlated to tunnel'
assert_equals 'physical-fallback' "$(claude_watch_route_coverage_for_interface "$route_records" ipv4 en0)" 'physical default route is not tunnel coverage'
split_records=$(claude_watch_parse_route_interfaces < "$TEST_DIR/../fixtures/macos/netstat-routes.txt")
assert_equals 'split-default' "$(claude_watch_route_coverage_for_interface "$split_records" ipv4 utun3)" 'OpenVPN split defaults cover IPv4'
assert_equals 'missing' "$(claude_watch_route_coverage_for_interface "$split_records" ipv6 utun3)" 'IPv6 needs an independent default route'
ipv6_records=$(claude_watch_parse_route_interfaces < "$TEST_DIR/../fixtures/macos/netstat-ipv6-tunnel-default.txt")
assert_equals 'default' "$(claude_watch_route_coverage_for_interface "$ipv6_records" ipv6 utun3)" 'IPv6 default route is independently correlated'
physical_records=$(claude_watch_parse_route_interfaces < "$TEST_DIR/../fixtures/macos/netstat-physical-default.txt")
assert_equals 'physical-fallback' "$(claude_watch_route_coverage_for_interface "$physical_records" ipv4 utun3)" 'more-preferred physical default defeats partial tunnel routes'
assert_equals 'utun3' "$(claude_watch_select_vpn_interface $'utun3\nutun3' '')" 'single candidate selects stable interface'
assert_fails 'multiple tunnel candidates are ambiguous without explicit selection' claude_watch_select_vpn_interface $'utun2\nutun3' ''
assert_equals 'utun2' "$(claude_watch_select_vpn_interface $'utun2\nutun3' utun2)" 'explicit tunnel selection resolves ambiguity'
assert_fails 'explicit interface must be a candidate' claude_watch_select_vpn_interface 'utun2' utun3

schedule=$(claude_watch_diagnostic_schedule_new)
schedule=$(claude_watch_diagnostic_schedule_start "$schedule" 100 7 50)
assert_equals 'running|100|7|100' "$schedule" 'diagnostic schedule starts once'
assert_fails 'single-flight schedule rejects duplicate start' claude_watch_diagnostic_schedule_start "$schedule" 101 7 50
assert_fails 'late diagnostic completion rejected' claude_watch_diagnostic_schedule_complete "$schedule" 151 7 50
assert_fails 'obsolete diagnostic completion rejected' claude_watch_diagnostic_schedule_complete "$schedule" 120 8 50
schedule=$(claude_watch_diagnostic_schedule_complete "$schedule" 120 7 50)
assert_equals 'idle|100|-1|-1' "$schedule" 'current diagnostic completion accepted'
assert_equals 'idle|100|-1|-1' "$(claude_watch_diagnostic_schedule_cancel "$schedule")" 'diagnostic cancellation is idempotent'

# Phase 05 classification is pure: fixtures supply evidence counts, never
# public endpoints. ICMP is intentionally not used as outage evidence.
assert_equals 'VERIFIED|https-validated|VERIFIED|system-dns-resolved|VERIFIED|connectivity-healthy' \
    "$(claude_watch_connectivity_classify VERIFIED VERIFIED 2 2 2 2 2 2 none)" 'healthy independent connectivity evidence'
assert_equals 'UNKNOWN|vpn-disconnected|UNKNOWN|diagnostic-skipped-route-unverified|UNKNOWN|vpn-disconnected' \
    "$(claude_watch_connectivity_classify ABSENT ABSENT 0 0 0 0 0 0 none)" 'disconnected VPN skips active probes'
assert_equals 'ABSENT|corroborated-ip-and-dns-failure|ERROR|system-dns-failed|ERROR|internet-unavailable' \
    "$(claude_watch_connectivity_classify VERIFIED VERIFIED 0 2 0 2 0 0 timeout)" 'corroborated outage only'
assert_equals 'VERIFIED|ip-reachable|ERROR|system-dns-failed|ERROR|dns-failure' \
    "$(claude_watch_connectivity_classify VERIFIED VERIFIED 2 2 0 2 0 0 timeout)" 'DNS-only failure remains distinct'
assert_equals 'CANDIDATE|ip-and-dns-reachable|VERIFIED|system-dns-resolved|ERROR|tls-validation-failed' \
    "$(claude_watch_connectivity_classify VERIFIED VERIFIED 2 2 2 2 0 2 tls)" 'TLS failure is not a VPN disconnect'
assert_equals 'CANDIDATE|partial-connectivity|VERIFIED|system-dns-resolved|CANDIDATE|partial-connectivity' \
    "$(claude_watch_connectivity_classify VERIFIED VERIFIED 2 2 2 2 1 2 endpoint)" 'endpoint-specific partial connectivity'
assert_equals 'UNKNOWN|proxy-configured|UNKNOWN|diagnostic-not-run-through-proxy|ERROR|proxy-interference-suspected' \
    "$(claude_watch_connectivity_classify VERIFIED VERIFIED 0 0 0 0 0 0 proxy)" 'proxy configuration never bypassed'
assert_fails 'invalid connectivity classification counts' claude_watch_connectivity_classify VERIFIED VERIFIED 3 2 2 2 2 2 none

NETWORK_OBSERVATION_FRESH_MS=5000
scutil() {
    case "$1:${2:-}" in
        --nc:list) printf 'Connected services in the current set:\n* (Connected) \"Fixture VPN\"\n' ;;
        --nwi:) printf 'Network interfaces: en0, utun3\n' ;;
        --dns:) printf 'resolver #1\n  nameserver[0] : 10.0.0.53\n  if_index : 14 (utun3)\n' ;;
    esac
}
netstat() {
    case "$3" in
        inet) printf 'Destination Gateway Flags Netif\ndefault 10.0.0.1 UGSc utun3\n' ;;
        inet6) printf 'Destination Gateway Flags Netif\ndefault fe80::1 UGSc utun3\n' ;;
    esac
}
ifconfig() { printf 'utun3: flags=8051<UP,POINTOPOINT,RUNNING>\n\tinet 10.0.0.2 --> 10.0.0.1 netmask 0xffffffff\n'; }
route() { printf '   interface: utun3\n'; }
claude_watch_collect_vpn_observation 200 9
assert_equals 'VERIFIED' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 2)" 'profile and route-correlated tunnel become verified'
assert_equals 'routing' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 3)" 'verified source is retained'
assert_equals 'VERIFIED' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_ROUTING_OBSERVATION" 2)" 'routing observation is verified independently'
scutil() {
    case "$1:${2:-}" in
        --nc:list) printf 'Connected services in the current set:\n* (Connected) \"Fixture VPN\"\n' ;;
        --nwi:) printf 'Network interfaces: en0\n' ;;
    esac
}
netstat() { printf 'Destination Gateway Flags Netif\ndefault 192.168.1.1 UGSc en0\n'; }
claude_watch_collect_vpn_observation 200 9
assert_equals 'CANDIDATE' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 2)" 'connected profile without tunnel route remains a candidate'
assert_equals 'UNKNOWN' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_ROUTING_OBSERVATION" 2)" 'profile-only route evidence is unknown'
scutil() {
    case "$1:${2:-}" in
        --nc:list) printf 'Connected services in the current set:\n* (Connected) \"Fixture VPN\"\n' ;;
        --nwi:) printf 'Network interfaces: en0, utun2, utun3\n' ;;
    esac
}
claude_watch_collect_vpn_observation 200 9
assert_equals 'UNKNOWN' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 2)" 'multiple candidates are not guessed'
scutil() { return 1; }
netstat() { return 1; }
claude_watch_collect_vpn_observation 200 9
assert_equals 'ERROR' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_VPN_OBSERVATION" 2)" 'command failures are not silently treated as disconnected'
claude_watch_collect_network_state 200 9
assert_equals 'UNAVAILABLE' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_PROTECTION_OBSERVATION" 2)" 'state collection reports unavailable enforcement without invoking an adapter'
assert_equals 'ERROR' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_DNS_CONFIGURATION_OBSERVATION" 2)" 'DNS configuration collection failure is explicit and distinct from health'
assert_equals 'UNAVAILABLE' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_DNS_LEAK_OBSERVATION" 2)" 'live DNS leak verification stays unavailable without flow observer'
assert_equals 'UNAVAILABLE' "$(claude_watch_network_observation_field "$CLAUDE_WATCH_TRAFFIC_OBSERVATION" 2)" 'live application path verification stays unavailable without flow observer'

signals=''
kill() {
    signals="${signals}${1#-}:$2 "
}
claude_watch_signal_pids TERM $'42\ninvalid\n43'
assert_equals 'TERM:42 TERM:43 ' "$signals" 'mock termination dispatch'

assert_equals 'desktop' "$(claude_watch_macos_path_role '/Applications/Claude.app/Contents/MacOS/Claude')" 'desktop executable shape'
assert_equals 'helper' "$(claude_watch_macos_path_role '/Applications/Claude.app/Contents/Frameworks/Claude Helper (Renderer).app/Contents/MacOS/Claude Helper (Renderer)')" 'helper executable shape'
assert_equals 'none' "$(claude_watch_macos_path_role '/usr/local/bin/node')" 'generic interpreter rejected'
assert_equals '/Applications/Claude.app' "$(claude_watch_macos_bundle_from_executable '/Applications/Claude.app/Contents/MacOS/Claude')" 'desktop bundle extraction'

macos_fixture_state='inventory'
claude_watch_macos_verify_bundle() {
    return 0
}
claude_watch_macos_process_snapshot() {
    case "$macos_fixture_state" in
        inventory)
            printf '%s\n' \
                '101|1|Wed Dec  3 16:00:00 2026|/Applications/Claude.app/Contents/MacOS/Claude' \
                '102|101|Wed Dec  3 16:00:01 2026|/Applications/Claude.app/Contents/Frameworks/Claude Helper.app/Contents/MacOS/Claude Helper' \
                '103|1|Wed Dec  3 16:00:02 2026|/tmp/Claude.app/Contents/MacOS/Claude' \
                '104|1|Wed Dec  3 16:00:03 2026|/usr/local/bin/node' \
                '105|999|Wed Dec  3 16:00:04 2026|/Applications/Claude.app/Contents/Frameworks/Claude Helper (GPU).app/Contents/MacOS/Claude Helper (GPU)'
            ;;
        original)
            printf '%s\n' '201|1|Wed Dec  3 16:10:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
        reused)
            printf '%s\n' '201|1|Wed Dec  3 16:11:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
        stopping)
            printf '%s\n' '201|1|Wed Dec  3 16:10:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
        gone)
            ;;
        respawn)
            printf '%s\n' '202|1|Wed Dec  3 16:12:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
        partial-initial)
            printf '%s\n' \
                '211|1|Wed Dec  3 16:30:00 2026|/Applications/Claude.app/Contents/MacOS/Claude' \
                '212|1|Wed Dec  3 16:31:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
        partial-after-term)
            printf '%s\n' \
                '211|1|Wed Dec  3 16:30:00 2026|/Applications/Claude.app/Contents/MacOS/Claude' \
                '212|1|Wed Dec  3 16:31:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
        partial-remaining)
            printf '%s\n' '212|1|Wed Dec  3 16:31:00 2026|/Applications/Claude.app/Contents/MacOS/Claude'
            ;;
    esac
}

claude_watch_macos_collect_processes
assert_equals $'101\n102' "$(claude_pids)" 'only verified desktop and child helper selected'
assert_equals '2' "$(claude_watch_count_records "$CLAUDE_WATCH_UNKNOWN_PROCESSES")" 'ambiguous desktop and orphan helper are unknown'

macos_fixture_state='original'
claude_watch_macos_pid_exists() {
    if [[ "$macos_fixture_state" == partial-remaining && "$1" == 211 ]]; then
        return 1
    fi
    [[ "$macos_fixture_state" != gone ]]
}
termination_signals=''
kill() {
    termination_signals="${termination_signals}${1#-}:$2 "
    if [[ "$1" == '-TERM' ]]; then
        macos_fixture_state='stopping'
    elif [[ "$1" == '-KILL' ]]; then
        macos_fixture_state='gone'
    fi
}
sleep() {
    :
}
kill_claude
assert_equals 'TERM:201 KILL:201 ' "$termination_signals" 'termination revalidates before forced signal'
assert_equals 'targets=1 stopped=1 already-exited=0 skipped-uncertain=0 failed=0 remaining=0 unknown=0' "$CLAUDE_WATCH_TERMINATION_SUMMARY" 'verified termination result'

macos_fixture_state='original'
termination_signals=''
claude_watch_macos_record_is_current() {
    return 1
}
kill() {
    termination_signals="${termination_signals}${1#-}:$2 "
}
kill_claude || true
assert_equals '' "$termination_signals" 'PID reuse skips termination before first signal'
assert_equals 'targets=1 stopped=0 already-exited=0 skipped-uncertain=1 failed=0 remaining=1 unknown=0' "$CLAUDE_WATCH_TERMINATION_SUMMARY" 'PID reuse result is truthful'

claude_watch_macos_record_is_current() {
    local record="$1"
    case "$macos_fixture_state" in
        original|stopping)
            [[ "$record" == '201|1|Wed Dec  3 16:10:00 2026|/Applications/Claude.app/Contents/MacOS/Claude|desktop' ]]
            ;;
        partial-initial|partial-after-term)
            [[ "$record" == '211|1|Wed Dec  3 16:30:00 2026|/Applications/Claude.app/Contents/MacOS/Claude|desktop' || "$record" == '212|1|Wed Dec  3 16:31:00 2026|/Applications/Claude.app/Contents/MacOS/Claude|desktop' ]]
            ;;
        *) return 1 ;;
    esac
}
claude_watch_macos_pid_exists() {
    if [[ "$macos_fixture_state" == partial-remaining && "$1" == 211 ]]; then
        return 1
    fi
    [[ "$macos_fixture_state" != gone ]]
}

macos_fixture_state='original'
termination_signals=''
kill() {
    termination_signals="${termination_signals}${1#-}:$2 "
    return 1
}
kill_claude || true
assert_equals 'TERM:201 ' "$termination_signals" 'access-denied termination request is attempted once'
assert_equals 'targets=1 stopped=0 already-exited=0 skipped-uncertain=0 failed=1 remaining=1 unknown=0' "$CLAUDE_WATCH_TERMINATION_SUMMARY" 'access-denied result is truthful'

macos_fixture_state='original'
termination_signals=''
kill() {
    termination_signals="${termination_signals}${1#-}:$2 "
    if [[ "$1" == '-TERM' ]]; then
        macos_fixture_state='stopping'
    else
        macos_fixture_state='respawn'
    fi
}
kill_claude || true
assert_equals 'TERM:201 KILL:201 ' "$termination_signals" 'respawn test force signal targets original identity only'
assert_equals 'targets=1 stopped=0 already-exited=0 skipped-uncertain=1 failed=0 remaining=1 unknown=0' "$CLAUDE_WATCH_TERMINATION_SUMMARY" 'respawn is reported as uncertain and remaining'

macos_fixture_state='partial-initial'
termination_signals=''
kill() {
    termination_signals="${termination_signals}${1#-}:$2 "
    case "$1:$2" in
        -TERM:211) macos_fixture_state='partial-after-term' ;;
        -TERM:212) return 1 ;;
        -KILL:211) macos_fixture_state='partial-remaining' ;;
    esac
}
kill_claude || true
assert_equals 'TERM:211 TERM:212 KILL:211 ' "$termination_signals" 'partial failure does not block independent verified target'
assert_equals 'targets=2 stopped=1 already-exited=0 skipped-uncertain=0 failed=1 remaining=1 unknown=0' "$CLAUDE_WATCH_TERMINATION_SUMMARY" 'partial failure result is truthful'

macos_fixture_state='unavailable'
refresh_claude_processes
assert_equals '' "$pids" 'enumeration failure produces no target'
assert_equals '' "$unknown_processes" 'enumeration failure exposes no invented identity'

if [[ "$failures" -ne 0 ]]; then
    exit 1
fi

printf 'Claude Watch Bash core tests passed.\n'
