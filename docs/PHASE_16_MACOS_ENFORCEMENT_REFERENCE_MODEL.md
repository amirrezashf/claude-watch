# Phase 16 — macOS enforcement reference model

## Status

**PARTIAL.** This phase advances only the deterministic, unprivileged adapter
contract that can be implemented without Xcode, a signed entitlement, or a
privileged installation. It does not reopen native delivery, change the
runtime monitor, request consent, install a System Extension, or make a
traffic-protection claim.

## Implemented source and test coverage

`lib/claude-watch-core.sh` now has a Bash 3.2-compatible, pure reference
model for the future native adapter. Its inputs are synthetic records only;
the monitor never calls it. The model requires:

- exactly `cw-enforcement-v1` request schema;
- a complete previously prepared policy, monotonic revision/generation, two
  distinct 128-bit nonces, a synthetic authenticated-caller binding, and a
  bounded (at most 30 seconds), unexpired monotonic deadline;
- exact request matching through prepare, install, and verify;
- complete, exact-owned enumeration before the model may emit `ENFORCED`;
- restrictive `PARTIAL`, `DEGRADED`, or `ERROR` results for partial/foreign
  ownership, tunnel replacement, request mismatch, stale/expired requests,
  and ambiguous cleanup; and
- `WITHDRAWN` only for an exact matching revision/nonce with an explicit
  `exact-owned-none` enumeration result; and
- a receipt shape limited to a state, revision, nonce prefix, and fixed reason
  code.

`tests/bash/test-core.sh` covers these transitions without IPC, processes,
network traffic, privilege, persistent state, or host policy changes.

## Explicitly not implemented

- authenticated local IPC or audit-token/code-signing client verification;
- a host app, Network Extension/System Extension, entitlement, signing,
  notarization, consent activation, or privileged helper;
- actual discovery, policy installation, enumeration, verification, withdrawal,
  logging, recovery, or rollback against macOS; and
- the Phase 15 traffic, existing-flow, crash/recovery, sleep/wake, tunnel-path,
  privacy, and removal evidence.

Accordingly, `ENFORCED` in this record is only a deterministic model state.
The monitor's runtime status remains `UNAVAILABLE`; Phase 17 traffic claims
remain blocked.

## Remaining gates

The external approval, capability/signing, isolated-lab, security, privacy,
and traffic-acceptance gates in
[Phase 15](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md) remain mandatory
before native implementation or laboratory installation. The exclusion of
Xcode and Windows does not waive those macOS gates.
