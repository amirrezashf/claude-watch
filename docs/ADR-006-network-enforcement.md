# ADR-006: Network-enforcement feasibility

- **Status:** Accepted for Phase 06 planning; no enforcement is implemented
- **Date:** 2026-12-03
- **Decision owners:** Claude Watch maintainers

## Context and scope

Claude Watch currently observes process and route evidence and may stop a
confirmed local process. That polling action is not a network control. This
record decides what would be required for a later, application-level network
enforcement feature; it neither installs a rule nor changes a route, VPN,
firewall, service, entitlement, or persistent setting.

The protected scope is the locally verified Claude Desktop application only:

- macOS: the signed `/Applications/Claude.app` desktop executable and the four
  direct, verified Electron helpers already accepted by Phase 02;
- Windows: the exact `Claude.exe` from the registered
  `Claude_pzs8sxrjxfjjc` AppX/MSIX package. Helpers and other distributions
  remain unsupported until a platform enforcement mechanism can identify them
  with equivalent strength.

Claude Code/CLI, Node.js, shells, generic runtimes, unrelated applications,
and unverified/moved applications are outside the protected scope. Process
termination is not an enforcement fallback.

## Threat model and security contract

The Phase 07 goal is narrow: while enforcement reports `ENFORCED`, new
protected-application IPv4 and IPv6 TCP and UDP flows must be denied unless
they are attributable to the approved application identity and the selected,
verified tunnel path. The enforcement component, rather than the two-second
monitor poll, must make that decision.

The contract deliberately does **not** claim protection against a compromised
administrator/kernel, a malicious or replaced VPN provider, an OS filtering
engine outage, traffic attributable to an unsupported helper or delegated
system process, pre-installation traffic, boot/recovery gaps, or traffic from
other applications. DNS leak validation, public-IP validation, and proof of
actual application traffic are later phases.

Policy input must contain all of the following and reject the whole policy if
one is absent, stale, ambiguous, or changes while installation is in progress:

1. A monotonic policy revision and random installation nonce.
2. The Phase 02 application identity evidence appropriate to the platform.
3. A fresh Phase 04 selected tunnel identifier and IPv4/IPv6 route evidence.
4. Explicit `tcp` and `udp` IPv4/IPv6 coverage; unsupported protocols are
   denied, not implicitly allowed.
5. A separately verified description of any delegated flow attribution. A
   flow whose source application/process identity cannot be tied to the
   protected application is denied from the protected policy rather than
   guessed at.

There is no exception for Claude traffic on a physical interface. A VPN
client's own transport is a different identity and is not modified by this
application-specific policy. If a candidate design needs to allow a VPN
transport dependency, it must identify that dependency, its owner, and its
destination/transport constraints explicitly; Phase 07 must reject the design
when it would require a broad physical-interface exception.

`observed route = verified` and `enforcement = verified` are separate states.
Only a platform adapter that has enumerated its exact owned objects after a
successful install may return `ENFORCED`; presence of a configuration record,
a route, an extension registration, or a polling-loop result is insufficient.

## Platform feasibility matrix

| Platform | Candidate | Identity and path capability | Existing-flow / lifecycle position | Decision |
| --- | --- | --- | --- | --- |
| macOS | Packet Filter (`pf`) | PF rules can constrain interfaces and address/protocol fields, but its documented `user`/`group` matching is not a signed application/process identity and does not meet the supported Claude identity contract. | Stateful rules and anchors do not close the identity gap; `pfctl` also needs privilege. | **Rejected.** Never use PF as a per-app kill switch here. |
| macOS | Network Extension content filter | `NEFilterFlow` exposes source-app identifiers and audit tokens, so it is the only documented Apple candidate with app-flow attribution. Apple deploys a macOS content filter as a system extension from macOS 10.15. | Its deployment needs this product's own Network Extension entitlement, signed provider, user-approved installation, and a tested answer for tunnel-path binding and existing flows. The API documentation inspected here does not establish the required end-to-end tunnel-path and immediate existing-flow guarantee. | **BLOCKED.** Reassess only after entitlement/deployment approval and an isolated macOS prototype validates every contract clause. |
| macOS | VPN-native enforcement | A vendor's packet-tunnel/app-proxy implementation may enforce its own policy. Claude Watch cannot own, configure, inspect, or rely on another vendor's extension. | Installed third-party extensions are not transferable capabilities; provider changes and vendor policies are outside this project's control. | **Rejected as an independent mechanism.** A documented vendor integration may later be evaluated, but it is not Phase 07 evidence. |
| Windows | Windows Defender Firewall rules | Program rules can name an executable, but high-level rule semantics and interface targeting are not a sufficient proof of exact AppX identity plus selected tunnel LUID. Explicit blocks also cannot safely be treated as overridden by later allow rules. | Rule precedence, existing-flow behavior, and coexistence with user/enterprise policies make a broad block-plus-allow design unsafe. | **Rejected.** Do not implement Phase 07 with `netsh`, `New-NetFirewallRule`, or global rule resets. |
| Windows | Windows Filtering Platform (WFP) user-mode native component | WFP supplies application identity (`FWPM_CONDITION_ALE_APP_ID`) and interface/LUID conditions at documented filtering layers. It supports IPv4/IPv6 ALE and lower packet layers and ACID policy transactions. | ALE is stateful: already permitted flows persist unless reauthorized. Exact layer/condition availability, filter arbitration, UDP behavior, BFE restart behavior, and immediate existing-flow revocation must be proved on supported Windows hosts. | **CONDITIONAL.** It is the only Phase 07 Windows candidate, but implementation readiness is **BLOCKED** pending Windows validation. |
| Windows | VPN-native enforcement | Vendor-specific and not owned by this repository. | Cannot provide a portable, independently verifiable policy or rollback. | **Rejected as an independent mechanism.** |

### Evidence and local observations

The Phase 06 host is macOS 27.2.1 on arm64 with `/bin/bash` 3.2.57. Read-only
checks found `/sbin/pfctl`, but `pfctl -s info` returned `/dev/pf: Permission
denied`; no privileged query or change was attempted. The system application
firewall reported disabled. `systemextensionsctl list` reported installed
third-party network extensions; that proves neither access to those extensions
nor protection supplied to Claude Watch. No Windows host was authorized or
available, so all Windows observations are documentation-only.

## Selected architecture for Phase 07

Do not modify the current Bash or PowerShell monitor to directly administer
firewall state. Keep them as unprivileged consumers of an adapter contract.
Each supported platform needs a minimal, separately packaged native enforcement
adapter, owned policy namespace, explicit privilege boundary, and a stable IPC
protocol. No native component is introduced in Phase 06.

The common logical adapter contract is:

| Operation | Inputs | Success output | Required conservative failure |
| --- | --- | --- | --- |
| `discover()` | none; read-only | capability version, OS/build, privilege/entitlement state, conflict summary | `UNAVAILABLE`, never `SUPPORTED` by inference |
| `prepare(policy)` | complete policy input above | opaque install plan and exact owned-object set | `IDENTITY_AMBIGUOUS`, `TUNNEL_UNKNOWN`, `CAPABILITY_MISSING`, or `PRIVILEGE_REQUIRED` |
| `install(plan)` | prepared nonce/revision | `ENFORCED` only after atomic commit and owned-object enumeration | `PARTIAL`, `CONFLICT`, `INSTALL_FAILED`; deny protected traffic or report unsafe according to the platform's proven rollback design |
| `verify(revision)` | expected nonce/revision | `ENFORCED`, object IDs, coverage, and verification timestamp | `VERIFY_FAILED` or `DEGRADED`; never infer effectiveness from stored configuration |
| `withdraw(revision)` | exact owned nonce/revision | `WITHDRAWN` only after all owned objects are gone | `CLEANUP_FAILED`; do not remove foreign policy |
| `emergencyRecover()` | explicit local administrator action | a receipt listing only owned objects removed | `RECOVERY_FAILED`; no global firewall/PF reset |

Status values are `UNAVAILABLE`, `READY`, `INSTALLING`, `ENFORCED`,
`DEGRADED`, `PARTIAL`, `WITHDRAWN`, and `ERROR`. Every status includes platform,
adapter version, policy revision, nonce, observation time, error code, and
whether it is an observation or a verified enforcement result. The current
Phase 03 `protection = NOT_IMPLEMENTED` remains unchanged until this contract
is implemented and traffic-tested.

The control process may request a policy but cannot widen it. Only the native
adapter can mutate its owned policy objects. It must serialize concurrent
requests, reject a stale revision/nonce, perform idempotent install/withdraw,
and log redacted object identifiers and result codes locally. It must not carry
traffic telemetry, alter unrelated route/VPN/DNS settings, or terminate the
application.

### Platform-specific boundary

On macOS, a future design must require macOS 10.15 or later and be a signed app
plus an Apple-approved Network Extension system provider using its own
entitlement and user-visible approval flow. Apple documents Developer ID
capability enablement, a new provisioning profile, manual signing, and the
Network Extension entitlement key for direct macOS distribution. The current
host version (27.2.1) exceeds that deployment floor, but no entitlement/profile
or provider exists in this repository.
The provider must verify the source-app identity for every relevant flow and
prove a permitted tunnel binding. It must treat absent metadata, delegated
process uncertainty, extension crash/restart, replacement of the tunnel, and
lost entitlement as deny/unsafe states. Until a prototype proves those claims,
macOS is unsupported.

On Windows, the candidate is a small signed native WFP management component,
not a PowerShell firewall script and not a kernel driver. It must use its own
provider and sublayer keys, identity derived through the documented WFP API,
and filters at every validated IPv4/IPv6 TCP/UDP layer required for the
contract. It must evaluate the selected tunnel LUID at the relevant layer,
install policy in one WFP transaction, enumerate the exact provider-owned
objects for verification, and use only an explicit administrator-approved
installation path. A driver is not justified unless user-mode WFP filters fail
the isolated traffic tests; its signing, HVCI, distribution, and rollback cost
must be assessed before such a change.

## Lifecycle, failures, and recovery

1. **Startup:** the existing monitor remains non-enforcing. A future adapter
   starts as `UNAVAILABLE`/`READY`; it must not report protection before a
   complete verified installation.
2. **VPN loss, replacement, stale route, or unknown identity:** a future
   adapter must withdraw tunnel permission and deny new protected flows before
   it reports the unsafe state. It must not rely on the polling loop to stop
   traffic.
3. **Partial installation or adapter/monitor crash:** the adapter must return
   `PARTIAL`/`DEGRADED`, retain enough ownership data for recovery, and never
   convert uncertainty into an allow decision. The exact crash behavior is a
   Phase 07 platform acceptance test, not an assumed guarantee.
4. **Existing sockets:** no design may claim immediate blocking until packet
   capture verifies it for TCP and UDP. WFP documentation says permitted ALE
   flows are stateful; a policy update/reauthorization strategy therefore needs
   an explicit test. macOS has the same unresolved test obligation.
5. **Atomicity and concurrency:** WFP's documented transaction facility is a
   candidate for all-or-nothing policy changes. macOS must demonstrate its own
   install/update atomicity. A separate lock plus revision/nonce prevents two
   Claude Watch instances from cleaning up each other's policy.
6. **Uninstall/reboot/emergency recovery:** remove only objects carrying the
   adapter's immutable ownership key. Reboot recovery must verify policy state
   before a protected app is declared allowed. Emergency recovery is a
   documented local administrator procedure that enumerates and removes only
   the owned namespace; it never flushes PF, resets Windows Firewall, removes
   other extensions, or restores a previously unsafe allow policy.

Residual races include traffic before enforcement is verified, system events
between route observation and policy update, filter-engine/extension failures,
and any flow whose attribution is unavailable. These risks keep both platforms
from being advertised as protected in Phase 06.

## Phase 07 sequence and acceptance tests

### Implementation sequence

1. Obtain and document platform prerequisites: Apple entitlement/signing/user
   approval for macOS; an isolated supported Windows 10/11 administrator test
   host with BFE healthy for WFP.
2. Implement only `discover()` and deterministic policy serialization first;
   add mocked tests for missing entitlement, insufficient privilege, ambiguous
   identity, unknown route, unsupported protocol, stale revision, and partial
   capability.
3. Implement the platform adapter in an isolated repository/test environment
   with an owned policy namespace and emergency-recovery receipt.
4. Add transactional installation, post-install enumeration, idempotency,
   inter-process locking, and failure injection. Do not connect it to the
   interactive monitor yet.
5. Execute the traffic matrix below, inspect captures and adapter receipts,
   then integrate only the platform that passes every security-critical case.
6. Obtain a separate review and explicit authorization before any production or
   user-machine installation.

### Reproducible traffic matrix

Use an owned test app signed/identified exactly as the target fixture, an owned
dual-stack HTTPS/UDP echo endpoint, a controlled VPN, and captures on both the
physical and tunnel interfaces. Establish capture visibility first by sending
known test traffic from a non-protected control app over each available path;
otherwise an empty trace cannot be called a block.

| Case | Expected acceptance evidence |
| --- | --- |
| Baseline / positive control | Control-app packets appear on the expected capture; the protected app has no policy before installation. |
| VPN verified | Protected IPv4/IPv6 TCP and UDP flows succeed only through the selected tunnel; no protected packet appears on the physical interface. |
| VPN loss and tunnel replacement | New protected flows fail closed; capture shows no physical-interface fallback. Reinstall against the new verified tunnel only. |
| Existing TCP and UDP flow | After policy withdrawal or tunnel loss, capture and application result prove the documented action; if a flow survives, the platform fails the strict contract. |
| Startup, adapter crash, monitor crash, sleep/wake | Each state has a captured result and verified status; monitor death alone must not silently permit traffic. |
| Partial install, denied privilege, missing entitlement, BFE/provider failure | No unrelated policy changes; status is conservative; recovery removes only owned objects. |
| Identity/delegation ambiguity | Protected policy denies or stays uninstalled; no broad executable-name or physical-interface exception appears. |
| Cleanup, reboot, uninstall | Exact owned-object inventory before/after proves preservation of unrelated protections and documented recovery behavior. |

Packet capture is proof of observation, not by itself proof of absence. Run
positive controls for every family/interface/capture tool and retain redacted
receipts, timestamps, policy revision, OS build, and test-app identity.

## Phase 06 decision

Phase 06 is **COMPLETE as a feasibility and design phase**: it supplies a
negative macOS decision, a conditional Windows candidate, an explicit security
contract, and a testable Phase 07 plan. It does not make either platform
enforcement-ready. Phase 07 readiness is **BLOCKED for macOS** by entitlement
and unproven tunnel/flow behavior, and **BLOCKED for Windows** by the absence
of an authorized Windows validation host and the required WFP traffic proof.

## Official references

- [Apple Network Extension entitlement](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.developer.networking.networkextension)
- [Apple TN3134: Network Extension provider deployment](https://developer.apple.com/documentation/technotes/tn3134-network-extension-provider-deployment)
- [Apple `NEFilterFlow` source-app properties](https://developer.apple.com/documentation/networkextension/nefilterflow)
- [Apple system extensions](https://developer.apple.com/system-extensions/)
- [Apple Developer Program License Agreement, Network Extension Framework](https://developer.apple.com/support/downloads/terms/apple-developer-program/Apple-Developer-Program-License-Agreement-English.pdf)
- [Microsoft Windows Filtering Platform overview](https://learn.microsoft.com/en-us/windows/win32/fwp/windows-filtering-platform-start-page)
- [Microsoft WFP filtering conditions available at each layer](https://learn.microsoft.com/en-us/windows/win32/fwp/filtering-conditions-available-at-each-filtering-layer)
- [Microsoft WFP condition identifiers](https://learn.microsoft.com/windows/win32/fwp/filtering-condition-identifiers-)
- [Microsoft WFP ALE stateful filtering](https://learn.microsoft.com/en-us/windows/win32/fwp/ale-stateful-filtering)
- [Microsoft WFP transaction management](https://learn.microsoft.com/en-us/windows/win32/fwp/transaction-management)
- [Microsoft Windows Firewall rules](https://learn.microsoft.com/en-us/windows/security/operating-system-security/network-security/windows-firewall/rules)
