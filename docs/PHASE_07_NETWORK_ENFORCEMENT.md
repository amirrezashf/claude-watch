# Phase 07 — Application-level kill switch

## Status: CANCELLED for native delivery

No supported platform has a validated, deployable application-level enforcement
adapter. The monitor now records `protection = UNAVAILABLE` explicitly. This
is a truthful availability state, not a policy installation, a firewall result,
or a claim that Claude traffic is blocked.

On 2026-12-03, the project owner cancelled the macOS native-delivery path:
obtaining/using Full Xcode, the Apple entitlement and signing prerequisites,
and construction of the native prototype are out of scope. The current-host
assessment is read-only only; it is not an enforcement, traffic, or leak test.

## Phase 06 decisions retained

| Platform | Decision | Reason |
| --- | --- | --- |
| macOS | BLOCKED | PF does not meet the signed application-identity contract. A content filter would require this product's signed, entitled Network Extension system provider, user-visible deployment, and traffic proof of source identity, tunnel binding, and existing-flow behavior. |
| Windows | BLOCKED | WFP is the only conditional candidate. A native, signed, administrator-installed adapter and an authorized Windows host must prove WFP layer conditions, tunnel-LUID binding, IPv4/IPv6 TCP/UDP coverage, existing-flow handling, failures, coexistence, and recovery. |

The repository does not substitute process termination, route verification,
PF, `netsh`, `New-NetFirewallRule`, third-party VPN extensions, or a global
firewall reset for that missing enforcement.

## Changed behavior and lifecycle

The macOS and Windows monitor state constructors emit a fresh `UNAVAILABLE`
`protection` observation with a platform-specific reason. The terminal renders
that state and says that no application-level kill switch is active. No native
helper, IPC channel, install plan, policy object, persistence, privilege
escalation, or rollback path exists yet; consequently no recovery command is
needed and no project-owned policy can be removed.

The macOS core now also has a pure policy-preparation serializer and an adapter
lifecycle model. They reject stale generations, ambiguous identity, unknown or
physical tunnel identifiers, incomplete IP/protocol coverage, unattributable
delegated flows, and malformed revision/nonces. They execute no privileged
operation and are not wired into the monitor; `ENFORCED` remains impossible in
the running product.

A future adapter may report `ENFORCED` only after `discover`, `prepare`,
transactional `install`, owned-object enumeration/`verify`, and exact-nonce
`withdraw` are implemented and traffic-tested. It must serialize requests,
reject stale generations, preserve unrelated policy, and keep restrictive
coverage during tunnel loss/replacement, partial installation, crash, restart,
and existing connections. These are prerequisites, not implemented claims.

## Validation scope

| Check | macOS | Windows |
| --- | --- | --- |
| Deterministic unavailable-state coverage | Run locally with the Bash suite | Source/fixtures updated; execution excluded by project scope |
| Native adapter, privilege and ownership tests | BLOCKED | BLOCKED |
| IPv4/IPv6 TCP/UDP, existing flows and failure matrix | BLOCKED | BLOCKED |
| Packet capture with positive controls and receiver evidence | BLOCKED | BLOCKED |

Run only in an isolated, authorized environment after the prerequisites are
met. Do not run the interactive monitor as a substitute for traffic testing.
The exact acceptance matrix and recovery constraints are in ADR-006.

## Current macOS preflight (2026-12-03)

The read-only preflight was run locally. It found three implementation
prerequisites missing: a usable full-Xcode `xcodebuild`, a native provider
project, and a production content-filter entitlement manifest. ADR-006 is
present. This confirms preparation remains blocked; it does not inspect an
Apple account, Keychain, Network Extension preferences, firewall, VPN, routes,
or application traffic.

## Historical prerequisites (not planned in current scope)

1. For macOS, approve a product-owned Network Extension design, entitlement,
   signing/notarization, user-approval deployment flow, and isolated test
   environment.
2. For Windows, authorize a supported Windows 10/11 administrator test host
   with BFE healthy and a signed native WFP adapter implementation.
3. Supply owned dual-stack TCP/UDP endpoints, a controlled tunnel, a protected
   test application, and capture access to physical and tunnel interfaces.
4. Review redacted adapter receipts and capture evidence for every case in
   ADR-006 before integrating a platform or reporting it protected.

## Official references

- [Apple Network Extensions entitlement](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.developer.networking.networkextension)
- [Apple TN3134: Network Extension provider deployment](https://developer.apple.com/documentation/technotes/tn3134-network-extension-provider-deployment)
- [Apple system extensions](https://developer.apple.com/system-extensions/)
- [Microsoft: About Windows Filtering Platform](https://learn.microsoft.com/en-us/windows/win32/fwp/about-windows-filtering-platform)
- [Microsoft: Application Layer Enforcement](https://learn.microsoft.com/en-us/windows/win32/fwp/application-layer-enforcement--ale-)
- [Microsoft: ALE stateful filtering](https://learn.microsoft.com/en-us/windows/win32/fwp/ale-stateful-filtering)
