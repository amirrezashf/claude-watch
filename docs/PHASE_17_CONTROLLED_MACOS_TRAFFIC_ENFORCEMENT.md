# Phase 17 — controlled macOS traffic enforcement and leak evidence

## Status

**BLOCKED.** On 2026-12-06, this repository was inspected at
`fd263c414beb9aa361fc81d9bcc91dad9a051f4f` on macOS 27.2.1 (26B131), arm64,
with `/bin/bash` 3.2.57. No controlled traffic was transmitted, captured, or
received. No System Extension, content-filter adapter, entitlement, signing
identity, policy receipt, project-owned test fixture, controlled tunnel, or
authorized laboratory was supplied or created.

This phase is deliberately not a substitute for the Phase 16 reference model.
That model is deterministic test scaffolding; it does not install a policy,
authenticate an IPC caller, observe a flow, or provide a traffic result.
Consequently, no configuration has a traffic-protection, leak-free, DNS, proxy,
QUIC, existing-flow, or fail-closed enforcement claim.

## Verified preflight evidence

The following read-only commands were run from the repository root. They did
not start the monitor, capture traffic, resolve a name, transmit a packet, or
change networking or policy:

```bash
git rev-parse HEAD
sw_vers
uname -m
/bin/bash --version | head -1
bash ./tools/check-macos-enforcement-readiness.sh
bash ./tools/check-phase09-lab-readiness.sh
```

The enforcement preflight reported three missing implementation prerequisites:
full Xcode, a native provider project, and a production content-filter
entitlement manifest. It also explicitly states that it cannot verify Apple
approval, signing, consent, installed policy, or traffic blocking. The
isolated-lab preflight reported six missing declarations: operator
authorization, physical and tunnel interfaces, their separation, an owned DNS
domain, and an owned traffic destination. `tcpdump` was present, but was not
invoked. These results are prerequisite evidence only, not traffic evidence.

## Mandatory execution matrix

Every mandatory case remains `BLOCKED`; no row is a PASS, and no absence claim
can be inferred. `N/A` below means that no adapter receipt, physical/tunnel
capture, receiver log, or cleanup receipt exists because the case was not
authorized or executed.

| Area and required cases | Adapter / policy evidence | Physical + tunnel capture | Receiver evidence | Cleanup | Verdict |
| --- | --- | --- | --- | --- | --- |
| IPv4 TCP, UDP, and QUIC | N/A | N/A | N/A | N/A | BLOCKED — no installed adapter or owned endpoints |
| IPv6 TCP, UDP, and QUIC | N/A | N/A | N/A | N/A | BLOCKED — no installed adapter or owned endpoints |
| DNS, delegated resolver, proxy, and unsupported paths | N/A | N/A | N/A | N/A | BLOCKED — no attributed flow observer or owned test domain |
| Before verification, verified tunnel, loss, replacement, reconnect, and route changes | N/A | N/A | N/A | N/A | BLOCKED — no adapter, controlled tunnel, or receipt |
| Sleep/wake; monitor, helper, and extension crash/restart | N/A | N/A | N/A | N/A | BLOCKED — no product-owned helper or extension |
| Existing connections before install, during loss, after replacement, and withdrawal | N/A | N/A | N/A | N/A | BLOCKED — existing-flow behavior is unproven |
| Partial install, failed update, stale request/generation, denied consent, and cleanup failure | N/A | N/A | N/A | N/A | BLOCKED — no native installation or consent path |
| Unrelated applications, tunnel transport, and system networking controls | N/A | N/A | N/A | N/A | BLOCKED — no authorized lab baseline or non-interference control |

Positive controls were also not run. Therefore, a missing capture cannot be
interpreted as blocked traffic, and a configuration count cannot be interpreted
as DNS protection.

## Required evidence before execution

An authorized operator must first record all of the following for one bounded
lab session: the approved scope and rollback authority; host OS/build and
architecture; full Xcode version; signed adapter version/hash and bundle/team
identities; installed policy revision, nonce prefix, and receipt; project-owned
fixture and non-protected control identities; selected physical and tunnel
interfaces; owned dual-stack TCP/UDP/QUIC endpoints; owned DNS/proxy scenarios;
monotonic timestamp correlation; positive-control results; and the baseline
inventory of project-owned and foreign configuration.

For each matrix row, retain only the minimum redacted evidence: adapter state,
process/tunnel identity, revision, capture metadata from both interfaces,
owned receiver outcome, expected/actual result, and cleanup receipt. Stop the
run and withdraw only the exact project-owned policy if attribution is
incomplete, unrelated traffic is affected, evidence conflicts, a flow is
unexplained, or cleanup fails. A failed cleanup is an incident and blocks the
relevant claim.

## Rollback boundary

No rollback was needed because no policy was installed. For a future authorized
run, stop fixture traffic; withdraw the exact active revision/nonce; enumerate
and remove only the matching project-owned configuration through the supported
system path; restore the controlled tunnel or lab snapshot; verify foreign
configuration is unchanged; and retain a redacted before/after receipt. Never
flush PF, reset a firewall, remove another extension, or alter a VPN as a
cleanup shortcut.

## Supported-configuration boundary and claim wording

**Supported protected configurations: none.** The only accurate current claim
is: “Claude Watch has no validated macOS traffic-enforcement adapter and makes
no traffic-protection or leak-prevention claim.” The runtime protection status remains `UNAVAILABLE`.

No phase-17 evidence files, packet captures, receiver logs, policy receipts,
or traffic-test artifacts were created. This document and the existing
read-only preflight output are the only evidence locations for this blocked
assessment.

## Dependencies

- [Phase 15 macOS authorization and readiness](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md)
- [Phase 16 adapter reference model](PHASE_16_MACOS_ENFORCEMENT_REFERENCE_MODEL.md)
- [Phase 09 DNS and traffic-verification boundary](PHASE_09_DNS_AND_TRAFFIC_VERIFICATION.md)
- [ADR-006 enforcement feasibility](ADR-006-network-enforcement.md)
