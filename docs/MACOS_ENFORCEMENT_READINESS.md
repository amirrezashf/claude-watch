# macOS enforcement readiness

This is a historical preparation record, not a deployment guide. Native macOS
enforcement delivery was cancelled for the current project scope on 2026-12-03.
Do not action the prerequisites below unless the project owner explicitly
reopens that scope. The repository has no
native provider, entitlement, signing identity, installed system extension, or
enforcement policy.

## Read-only preflight

Run the following from the repository root:

```bash
bash ./tools/check-macos-enforcement-readiness.sh
```

It checks only local repository structure and the availability of `xcodebuild`.
It does not access the Apple Developer account, Keychain, Network Extension
preferences, firewall, VPN, routes, or running applications. Its result can
only be `BLOCKED` or `PREPARED`; it never proves enforcement.

The current expected result is `BLOCKED`: this host has Command Line Tools but
not full Xcode, and the repository contains neither a native provider project
nor a production entitlement file. The example plist under `native/macos/` is
documentation only. Copying or signing it before Apple enables the entitlement
does not grant that capability.

## Required sequence before implementation

1. Obtain product approval for a macOS content filter and request/enable the
   Network Extension capability for the product's Apple Developer identity.
2. Install full Xcode, create a signed app and a separate content-filter system
   extension target, and give both the required bundle identifiers, Team ID,
   provisioning profiles, entitlements, and notarization configuration.
3. Implement the adapter operations in ADR-006: read-only discovery, strict
   policy preparation, installation without an allow-all transition,
   owned-object verification, and nonce-scoped withdrawal.
4. In an authorized isolated environment, test the complete traffic matrix:
   source identity, selected tunnel binding, IPv4/IPv6 TCP/UDP, DNS/proxy
   attribution, existing flows, tunnel loss/replacement, crash, sleep/wake,
   reboot, partial installation, recovery, and coexistence with unrelated
   applications.
5. Retain redacted receipts and captures with positive controls. Only then may
   the native adapter return `ENFORCED` and be connected to the monitor.

## Explicit non-actions

Do not substitute PF, a global firewall rule, a third-party VPN extension,
route observation, or process termination for the content filter. Do not
install a system extension, request a privileged credential, or change network
settings as part of preflight.
