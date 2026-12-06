# Phase 18 — active observability and full lifecycle validation

## Status

**BLOCKED.** Phase 18 requires a Phase 17 `PASS` for the relevant macOS
protection scope before any active worker can be enabled. Phase 17 is blocked:
there is no signed and entitled adapter, installed policy receipt, authorized
isolated lab, project-owned fixture/endpoints, or independent physical/tunnel
capture and receiver evidence. The runtime protection observation therefore
remains `UNAVAILABLE`.

No worker was enabled or changed in this phase. No DNS lookup, HTTP request,
public-IP discovery, ICMP echo, packet capture, lifecycle transition, policy
installation, VPN/firewall/route/DNS change, or process-policy change was
performed. Existing disabled and unavailable defaults remain in effect.

## Implementation revision and configuration

Assessment revision: `019745e040febe55a8c3abfd7b2c542e483188a8`.

The inspected configuration keeps public-IP and quality monitoring `disabled`
by default. Setting either variable to `enabled` only exposes its capability
gate; it cannot start traffic while protection is `UNAVAILABLE`. The existing
macOS connectivity diagnostic remains route-gated and bounded, but a successful
diagnostic is not enforcement, flow attribution, or authorization. No setting
is approved to override these gates.

## Capability matrix

| Capability | User value and minimum retained data | Dispatch/evidence contract | Bounds, failure, and rollback | Status |
| --- | --- | --- | --- | --- |
| Phase 05 connectivity diagnostics | Distinguish bounded connectivity symptoms without retaining request bodies, resolver addresses, or raw command output. | Fresh `VERIFIED` VPN and routing for the current generation; controlled endpoint and selected-destination route evidence. Success cannot authorize policy. | Existing interval/overall/per-probe deadlines and single-flight schedule; timeout, proxy, asymmetric/contradictory, or route-change results remain non-authorizing. Cancel on exit/generation change; no network configuration to roll back. | BLOCKED for controlled live validation; existing classifier fixtures only. |
| Phase 08 public IPv4/IPv6 | Detect a baseline/change per family while retaining only current/previous accepted address, endpoint label, freshness, and generation in memory. | Fresh `VERIFIED` VPN/routing plus product-owned `ENFORCED` protection in the same generation; reviewed HTTPS endpoint ownership/trust and capture evidence that dispatch remains on the protected path. | One-to-three endpoints, bounded interval/timeout/retry; disagreement, malformed/non-global value, endpoint error, stale result, or generation change is not a change. Cancel worker and discard obsolete result. | BLOCKED; no approved endpoint ownership/trust review or Phase 17 PASS. |
| Phase 09 DNS and application flow | Prove only an attributed controlled name/flow; retain counters and redacted fixture metadata, not query names, payloads, resolver addresses, or unrelated flow records. | Authorized observer plus simultaneous physical/tunnel capture, source-process attribution, controlled names/flows, and receiver evidence. Resolver configuration alone is never flow proof. | Bounded lab capture limited to owned traffic; missing/ambiguous/delegated/proxy/QUIC attribution is `UNKNOWN`/`UNAVAILABLE`. Stop fixture traffic and withdraw only matching owned policy on conflict. | BLOCKED; no adapter, observer, approved lab, or controlled evidence. |
| Phase 10 lifecycle | Prevent old evidence restoring permission; retain only generation, normalized reason, monotonic change time, and revalidation-pending state. | Dynamic Store and power callbacks must be correlated with controlled Ethernet, Wi-Fi, hotspot, VPN, DNS, route, tunnel-replacement, and sleep/wake transitions. | Debounce and reconciliation remain bounded; every event invalidates observations, cancels work, and rejects obsolete generation output. No callback may grant permission. Stop observer and clean its private temporary files. | BLOCKED for full live matrix; token-delivery and deterministic lifecycle fixtures do not cover the required transitions. |
| Phase 11 connection quality | Provide per-family/destination ICMP quality without retaining packet payloads or changing protection/process policy. | Fresh `VERIFIED` VPN/routing plus same-generation `ENFORCED` protection; selected-path route/capture evidence and explicit ICMP permission/error handling. | Existing interval, batch/per-probe deadline, sample limits, single-flight, cancellation, and bounded in-memory history; errors/cancellations are not loss and stale results are discarded. Cancel worker; no policy/configuration rollback exists. | BLOCKED; no Phase 17 PASS or active ICMP evidence. |

## Required live-lab matrix before enablement

For every candidate worker, a separately authorized bounded lab session must
record: the exact signed adapter version/hash and policy revision/nonce prefix;
the current generation; approved operator scope and rollback authority;
physical and selected-tunnel interfaces; owned dual-stack endpoints/names;
endpoint ownership and trust review; monotonic correlation; positive controls;
resource measurements (worker count, duration, request/probe count, CPU and
memory); redacted capture metadata; receiver result; and cleanup receipt.

The execution matrix must cover route refusal before dispatch, protected-path
dispatch, IPv4/IPv6 behavior, endpoint disagreement/failure, freshness expiry,
generation invalidation, cancellation, timeout, resource ceiling, and recovery
from every listed lifecycle transition. A single missing attribution, capture,
positive control, cleanup receipt, or stale-generation rejection blocks the
relevant capability. Quality and diagnostic outcomes must never alter
`NetworkPolicyDecision`.

## Validation performed

This phase performed repository/documentation inspection only. The project
already has deterministic coverage for the public-IP/quality dispatch gates,
DNS evidence classifiers, lifecycle generation invalidation, and diagnostic
single-flight state. Those fixture results are not live-lab evidence. The
Phase 17 record was the controlling prerequisite check and remains `BLOCKED`.

## Unsupported configurations and next gate

All active-observability configurations are unsupported today. In particular,
a normal workstation, a third-party endpoint, a route-only observation,
resolver configuration, a configuration value of `enabled`, fixture success,
or a Phase 16 reference-model `ENFORCED` state cannot enable a worker.

The next gate is not code work: provide the Phase 17 prerequisites and obtain
a `PASS` for the relevant protected macOS scope. Then review each capability
independently against this record, run the required controlled matrix, add a
deterministic regression for each confirmed defect, and update this status only
with the resulting live evidence.
