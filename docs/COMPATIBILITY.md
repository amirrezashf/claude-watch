# Compatibility and evidence matrix

Compatibility is evidence-based. `PASS` below means only the listed validation
scope passed; it does not imply traffic protection, a kill switch, leak
resistance, distribution readiness, or support outside that scope.

| Platform / configuration | Status | Evidence and limitation |
| --- | --- | --- |
| macOS 27.2.1, Apple silicon (`arm64`), `/bin/bash` 3.2.57 | PARTIALLY VALIDATED | Phase 13 safe deterministic checks and the published Compatibility workflow passed. No enforcement adapter, traffic lab, 24-hour soak, install/update/removal proof, performance baseline, or signed/notarized artifact exists. |
| macOS Intel | NOT RUN | No execution evidence. |
| Windows 10 / Windows PowerShell 5.1 | NOT RUN | Fixture implementation exists, but Windows execution is outside the authorized scope. |
| Windows 11 / Windows PowerShell 5.1 | NOT RUN | Same limitation. |
| PowerShell 7 | NOT RUN | Not the target runtime and no validation exists. |
| OpenVPN, WireGuard, IKEv2, Tailscale, multiple tunnels, captive/proxy, IPv4-only, IPv6-only, dual stack | NOT RUN for live protection | No product-owned enforcement adapter or controlled traffic evidence. |

The macOS route observer can accept an explicitly selected or uniquely
correlated tunnel only with required address and default-route evidence. That
is local route-selection evidence, not a validated VPN-provider compatibility
claim. Where multiple candidates are present, use the documented explicit
selection setting or treat the state as unverified.

The Windows source is maintained for Windows PowerShell 5.1, while CI runs only
portable Bash regression checks on Linux. Linux CI is not macOS or Windows
platform validation. See [Testing](TESTING.md) and the Phase 13 report for the
full evidence boundary.
