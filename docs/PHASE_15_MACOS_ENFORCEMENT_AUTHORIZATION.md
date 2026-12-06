# Phase 15 — macOS enforcement programme authorization and readiness

## Status and evidence boundary

**Planning status: COMPLETE. Implementation status: BLOCKED. Release status:
NOT READY.** This record turns the cancelled native-delivery path into an
auditable authorization programme only. It adds no executable target,
entitlement, signing identity, System Extension, IPC endpoint, firewall/PF
rule, VPN change, packet capture, or production-Claude session.

The baseline was `ee26071d4778390624f93ce3b1bd66de5bcec01b` on macOS 27.2.1
(26B131), arm64, with `/bin/bash` 3.2.57. On 2026-12-06, the read-only command
below returned the recorded result. It cannot authenticate to Apple, inspect a
Keychain, establish consent, or prove a policy or traffic outcome.

```bash
bash ./tools/check-macos-enforcement-readiness.sh
```

```text
BLOCKED Xcode build tools — Install full Xcode; Command Line Tools cannot build a Network Extension target.
BLOCKED Native provider project — A signed Network Extension target has not been created.
BLOCKED Content-filter entitlement manifest — Create it only after Apple enables the capability for this product.
PASS    Traffic acceptance plan — ADR-006 is present; packet-capture validation remains mandatory.

IMPLEMENTATION PREREQUISITES: BLOCKED (3 missing)
ENFORCEMENT READINESS: BLOCKED — this preflight cannot verify entitlement approval, signing, user approval, installed policy, or traffic blocking.
```

This is evidence of a local repository/host state, not evidence of access to an
Apple Developer account, entitlement approval, signing, notarization, user
approval, installed extension, policy ownership, or blocked traffic.

## Authorization gate matrix

`PASS` means only that the listed artefact was inspected. `BLOCKED` means a
required external decision or capability is absent or has no supplied evidence;
it is not a failure that can be replaced by a mock. `NOT RUN` means no live
operation was authorized. No `FAIL` result was fabricated where the required
external evidence was never presented.

| # | Prerequisite | State | Evidence / required closure |
| --- | --- | --- | --- |
| 1 | Written product approval for a product-owned Network Extension and exact supported protection claim | BLOCKED | No approval record or claim authorization was supplied. Before work, an owner must approve the narrow claim: while a verified adapter is `ENFORCED`, it controls only new, attributable Claude Desktop IPv4/IPv6 TCP/UDP flows according to a verified selected-tunnel policy; it must not claim leak-free, all-traffic, existing-flow, or unrelated-app protection until each is proven. |
| 2 | Full Xcode able to build System Extension / Network Extension targets | BLOCKED | Preflight reports Command Line Tools selected; `xcodebuild` requires full Xcode. Install and select a compatible full Xcode in the isolated lab, then record `xcodebuild -version` and an unsigned, non-installed target build. |
| 3 | Apple Developer approval for the selected Network Extension capability | BLOCKED | No account or capability evidence was inspected. The `*.entitlements.example.plist` is not an entitlement grant. The product owner must obtain the capability and a profile for the precise Developer ID distribution identity. |
| 4 | Reviewed entitlement manifest, identifiers, signing/notarization ownership, and consent deployment design | BLOCKED | There is no native project, production entitlement file, bundle-ID allocation, certificate/profile ownership record, notarization owner, or consent-flow review. The required manifest and deployment receipts must be reviewed before implementation. |
| 5 | Reversible isolated macOS laboratory with owned app, tunnel, endpoints, capture access, and rollback | BLOCKED | No lab authorization, owned fixture application, controlled tunnel, endpoint inventory, capture authorization, or operator rollback receipt exists. The plan below is a design, not a lab attestation. |
| 6 | Threat model, policy ownership, privacy review, and acceptance matrix aligned with ADR-006 | BLOCKED | ADR-006 provides the current threat model, policy namespace contract, and traffic matrix, and Phase 15 maps them to a macOS contract below. Named security/privacy reviewers and approval records are still required before native work. |

All installation, activation, update, capture, and live test actions remain
**NOT RUN**. Missing gates therefore block this phase's implementation path;
they do not authorize a privileged prototype or a workaround.

## Architecture decision

### Conditional candidate; no production selection yet

The smallest Apple-supported candidate that exposes per-flow source-app
metadata is a **product-owned macOS content-filter System Extension**, packaged
with its host app and using a `NEFilterDataProvider` with a paired control
provider only if configuration exchange requires it. Apple documents macOS
content filters as System Extensions (macOS 10.15+) and documents
`NEFilterFlow` source-app identifiers/audit tokens. This is a conditional
candidate, not an approved implementation selection.

It is the only candidate retained because the data provider can make a verdict
for an attributed flow. The provider must compare an OS-supplied source-app
signing identity and audit-token-derived process identity against a
short-lived, verified policy snapshot; a bundle identifier alone is not
sufficient. A missing, changed, delegated, malformed, or uncorrelated source
identity is a deny result for that flow.

**Critical unresolved point:** the reviewed Apple API material does not prove
that a content filter can bind a flow to the repository's independently
selected tunnel interface/path or immediately revoke every existing TCP/UDP
flow. No design may infer that relation from the monitor's route observation,
the extension being installed, or a VPN name. Consequently, there is no
production enforcement architecture selected today. The candidate advances
past discovery only if an isolated, entitled prototype demonstrates a
documented, per-flow, race-bounded tunnel-binding mechanism for the exact
supported OS/VPN configuration and passes the acceptance matrix. If it cannot,
the candidate is rejected; PF, global firewall rules, transparent proxying,
and a vendor-owned VPN extension remain invalid substitutes.

### Rejected alternatives

| Alternative | Decision | Reason |
| --- | --- | --- |
| PF / anchor rules | Rejected | It cannot bind policy to the verified signed application/process identity and would require privileged global policy. |
| macOS Application Firewall or generic firewall rules | Rejected | They do not meet the exact process identity plus selected-tunnel contract. |
| Transparent proxy, app proxy, or packet tunnel owned by this product | Rejected for this goal | They alter/own routing or proxy behaviour rather than proving a selected existing VPN tunnel, and introduce wider user-visible network ownership. |
| Vendor VPN extension | Rejected as an independent control | It is not product-owned and cannot supply a portable, auditable policy namespace. |
| Content-filter System Extension | Conditional candidate | It has source-app-flow metadata, but tunnel binding and existing-flow behavior remain unproven and are release blockers. |

## Implementation contract

This contract is deliberately more restrictive than the current monitor. The
Bash monitor stays unprivileged and keeps reporting `protection = UNAVAILABLE`
until a separately installed adapter completes all verification and traffic
acceptance tests. The monitor cannot activate an extension or widen its policy.

### Components and trust boundary

1. **Host app (unprivileged control plane):** obtains only the existing
   Phase 02 identity and Phase 04 tunnel evidence, constructs a complete
   policy request, displays status, and asks the adapter to
   prepare/install/verify/withdraw. It has no authority to allow a flow or
   mutate other network policy.
2. **Adapter / content-filter System Extension (enforcement plane):** accepts
   authenticated local IPC from the same signed host application, serializes
   requests, checks revision and nonce, maintains only its own configuration,
   and makes per-flow allow/deny verdicts. It must never export flow content.
3. **Control provider (only when needed):** conveys a minimal immutable policy
   snapshot or redacted status between host and data provider. It is not a
   telemetry channel and must not make a network request while applying policy.
4. **System-owned consent and extension activation:** performs user-visible
   consent. The host must not suppress, imitate, or bypass macOS consent UI.

The production package requires a host-app bundle ID and a distinct System
Extension bundle ID under one documented Team ID, a reviewed production
entitlements manifest for each target, Developer ID signing, hardened-runtime
settings where required, notarization/stapling ownership, and versioned update
receipts. Exact values are intentionally not invented before the owner allocates
them.

### Request and IPC invariants

The future local IPC channel must be authenticated by code-signing/audit-token
validation and restricted to the expected host identity. It must use a private
endpoint, restrictive filesystem permissions, bounded message sizes/timeouts,
and reject replay. Each request contains:

- protocol and adapter versions;
- monotonic `policyRevision`, random cryptographic installation `nonce`, and
  current lifecycle `generation`;
- expiry based on a monotonic deadline, never a wall-clock-only assertion;
- Phase 02 expected signing identifier, designated-requirement/hash values as
  approved, and exact supported desktop/helper scope;
- Phase 04 selected tunnel evidence for IPv4 and IPv6, including a stable
  system identifier only if the prototype proves it is observable at the flow
  decision point;
- explicit `tcp` and `udp` IPv4/IPv6 coverage and an explicit deny for every
  unsupported or unattributable flow;
- a policy hash, redacted caller identity, and request reason.

The adapter maintains a monotonic revision ledger and one active nonce. It
rejects stale generations, expired evidence, duplicate/replayed nonces,
revision skips, conflicting concurrent updates, malformed fields, and a
request that would widen the active policy. It returns a typed restrictive
state (`UNAVAILABLE`, `READY`, `INSTALLING`, `DEGRADED`, `PARTIAL`,
`ERROR`, or `WITHDRAWN`) with a redacted reason. Only
`verify(revision, nonce)` may return `ENFORCED`, and only after the adapter
has enumerated its own active configuration, confirmed the same revision/nonce
and full coverage, and the platform acceptance evidence supports the claim.
Configuration success, extension registration, a route observation, or an IPC
acknowledgment is never `ENFORCED`.

### Flow, path, and failure semantics

For every new flow, the provider must default to **deny** unless all of these
are true at decision time: the extension is active; the policy is current and
verified; the source app/process identity matches the approved policy; the
protocol/family is covered; and the prototype-proven tunnel binding matches the
selected tunnel. Unknown source metadata, system/delegated ownership,
unsupported protocol, DNS/proxy attribution uncertainty, stale policy,
tunnel loss/replacement, provider restart, disabled/removed consent, failed
IPC, or policy corruption all preserve denial for new protected flows and make
status restrictive/truthful.

DNS, encrypted DNS, proxy delegation, QUIC, and system-mediated flows are not
assumed to be attributable or leak-free. QUIC uses UDP and requires a distinct
acceptance result; it must not inherit TCP success. If a proxy/system process
creates a flow and the source-app attribution cannot be proved, the adapter
must deny that protected-policy flow rather than guess. The programme makes no
claim about unrelated applications, VPN-client transport, pre-installation or
boot gaps, compromised administrators/kernels, or an OS filtering-engine
outage.

On tunnel loss/replacement or lifecycle generation change, the adapter first
withdraws the old tunnel authorization or otherwise demonstrably denies new
protected flows, then reports `DEGRADED`; it never waits for the two-second
monitor loop. Existing TCP and UDP behavior is an unresolved hard gate: the
candidate cannot claim strict fail-closed enforcement until capture and
receiver evidence establish the documented result after policy withdrawal,
tunnel loss, crash/restart, sleep/wake, and reboot. If the OS cannot provide
that behavior, the candidate is rejected for the stated claim.

### Lifecycle, cleanup, and recovery

`discover → prepare → install → verify → withdraw` is serial and idempotent.
Before an update, the adapter validates the replacement fully and must not
create an allow-all interval. Every installed configuration carries the
adapter's immutable ownership key, revision, nonce, and redacted receipt ID.
Withdrawal, uninstall, rollback, and emergency recovery enumerate and remove
only the matching owned configuration; they must never flush PF, reset a
firewall, remove another extension, change a VPN, or touch foreign policy.

Crash/restart recovery starts restrictive, reads no stale allow state as
authoritative, verifies ownership/configuration, and requires a fresh policy
request before `ENFORCED`. A failed cleanup remains `CLEANUP_FAILED`/`ERROR`
with a local recovery receipt, not an automatic destructive repair. Removal
uses the system-supported extension deactivation path and leaves a redacted
operator result. Rollback to a prior signed/notarized package is permitted only
after explicit review; downgrade protection must be assessed separately.

### Consent, privacy, logs, and incident response

Before activation, the host must show the exact scope, restrictive outcomes,
data boundary, removal path, support contact, and the fact that no leak-free
claim is made. The macOS consent prompt remains authoritative. Denied,
cancelled, revoked, or unmanaged consent keeps enforcement `UNAVAILABLE` or
`DEGRADED`; the product must not repeatedly prompt or silently alter network
settings.

The data provider must not persist or export payloads, destination names,
addresses, credentials, raw audit tokens, DNS answers, packet contents, or
unrelated app metadata. Logs are local, bounded and rotated; they contain only
timestamp, adapter version, revision/nonce hash prefix, state/reason code,
owned-object receipt ID, and aggregate counter where needed for recovery. Any
diagnostic collection requires a separately approved, bounded incident runbook
and redaction review. A privacy review must approve the disclosure, retention,
access, and deletion policy before the extension is built.

## Isolated laboratory and rollback plan

The lab is a prerequisite, not a production pilot. It must be a disposable or
reversible macOS host controlled by the project, with no production Claude
sessions or unrelated sensitive applications. Before each session, record the
host OS/build/architecture, Xcode/toolchain, package/signing identities,
adapter version/hash, lab owner, approved window, explicit test scope, and
baseline inventory of the project's own extension/configuration state.

The lab must provide a project-owned signed fixture app that reproduces the
supported source-identity shape, a non-protected control app, a controlled
tunnel with a planned replacement/failure operation, owned dual-stack TCP and
UDP/QUIC endpoints, an owned DNS/proxy scenario where applicable, and capture
access on physical and selected tunnel interfaces. Captures must use narrowly
scoped filters for test identities/endpoints, a fixed short duration, and a
positive control per family/interface/tool before any absence claim. Receiver
logs and capture timestamps must be correlated to revision/nonce without
recording unnecessary payload or unrelated traffic.

The operator stops immediately on failed consent, unexpected unrelated-app
impact, missing capture visibility, identity ambiguity, tunnel mismatch,
policy partial state, extension crash, or evidence outside the approved scope.
Rollback is: stop fixture traffic; withdraw the exact active nonce; enumerate
the owned configuration and extension state; deactivate/remove only the
project-owned extension through the approved system path; restore the known
lab snapshot or controlled tunnel; prove that foreign configuration inventory
is unchanged; and retain the redacted before/after receipt. An incomplete
rollback is an incident, not a reason to retry broader cleanup.

## Acceptance and evidence matrix

No row can be inferred from a successful build or fixture test. Each requires
the operator's authorization, positive controls, adapter receipt, and redacted
capture/receiver evidence in the isolated lab.

| Area | Required cases | Required result |
| --- | --- | --- |
| Identity | Official fixture app, helpers if supported, wrong signature/bundle, missing/changed audit token, delegated/system process | Only exact approved identity is considered; all ambiguity denies or remains uninstalled. |
| Path and families | Selected tunnel and physical fallback; IPv4/IPv6; TCP/UDP/QUIC; tunnel loss and replacement | Protected new flows use only the proven binding; no physical fallback; every unsupported/unproven case denies. |
| Existing flows | Established TCP and UDP/QUIC, policy withdrawal, loss/replacement | Capture and receiver prove the strict documented outcome; any surviving unauthorized flow rejects the claim. |
| Lifecycle | Install/update, extension/provider crash/restart, monitor crash, sleep/wake, reboot, consent revoke | Restrictive state is truthful; no unsafe widening; recovery requires fresh verified policy. |
| Failure and ownership | Entitlement/privilege denial, IPC replay, stale revision/nonce, partial install, malformed policy, conflicting policy, cleanup failure | No foreign-policy change; only owned objects are enumerated/removed; state is restrictive. |
| Privacy and UX | Consent shown/denied/revoked, logs, removal, incident path | User-visible scope is accurate; logs are redacted/bounded; removal/recovery paths work. |

## Required approvals before any native code

1. Product owner: exact claim, user population, support/removal commitment, and
   decision to accept restrictive failure behavior.
2. Apple Developer account owner: capability, identifiers, profiles,
   certificates, signing and notarization ownership.
3. Security reviewer: threat model, IPC/authentication, ownership namespace,
   failure semantics, recovery, and acceptance-matrix sign-off.
4. Privacy reviewer: consent language, collection boundary, log retention and
   incident diagnostics sign-off.
5. Lab owner: isolation, fixture identities/endpoints, capture authorization,
   approved test window, and rollback authority.

Until all five are recorded and the gate matrix changes with evidence, the
correct runtime state remains `UNAVAILABLE` and the project remains unsuitable
for a stable release.

## References

- [ADR-006 network-enforcement feasibility](ADR-006-network-enforcement.md)
- [Phase 07 network enforcement boundary](PHASE_07_NETWORK_ENFORCEMENT.md)
- [macOS enforcement readiness preflight](MACOS_ENFORCEMENT_READINESS.md)
- [Apple: Content filter providers](https://developer.apple.com/documentation/NetworkExtension/content-filter-providers)
- [Apple: TN3134 Network Extension provider deployment](https://developer.apple.com/documentation/Technotes/tn3134-network-extension-provider-deployment)
- [Apple: Network Extensions entitlement](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.developer.networking.networkextension)
- [Apple: `NEFilterFlow.sourceAppAuditToken`](https://developer.apple.com/documentation/networkextension/nefilterflow/sourceappaudittoken)
- [Apple: System Extensions](https://developer.apple.com/documentation/systemextensions/)
