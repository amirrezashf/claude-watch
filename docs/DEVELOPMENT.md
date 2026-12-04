# Development

## Baseline and compatibility contract

Keep `/bin/bash` syntax compatible with Bash 3.2: no associative arrays, `mapfile`, `coproc`, or newer shell features. Keep PowerShell syntax and APIs compatible with Windows PowerShell 5.1; do not require PowerShell 7. The baseline source snapshot is fork `70b75fce94bd1f3523403db020820510e54b597e` and upstream `c2e587e4d61a62b835640058f15cb2b1d7b5707f`, audited on 2026-12-03.

The local Phase 02 host is macOS 27.2.1, arm64, and `/bin/bash` 3.2.57. Its `/Applications/Claude.app` was observed with bundle identifier `com.anthropic.claudefordesktop`, valid Apple-rooted signature, and Team ID `Q6L2SF6YDW`; a separately located ad-hoc-signed Claude-shaped bundle was deliberately excluded. This is test evidence, not a promise of compatibility with every macOS release or CPU. Windows 10/11 and Windows PowerShell 5.1 are intended targets but are not locally executed in the current authorized scope.

## Safe local checks

```bash
bash -n ./lib/claude-watch-core.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./claude-watch.sh --self-test
```

Phase 04 retains the positive-integer timing overrides and adds `CLAUDE_WATCH_VPN_INTERFACE` on macOS or `CLAUDE_WATCH_VPN_INTERFACE_INDEX` on Windows for an explicit selection when several tunnel candidates exist. `CLAUDE_WATCH_IPV6_POLICY` is `required` by default; only the explicit `disabled` value permits a verified route observation without IPv6 default-route evidence. These settings affect evidence selection only; no override changes routes, DNS, VPN, firewall, or enforcement.

Windows fixture commands are retained for a future, explicitly authorized Windows validation scope. Do not run them under the current project scope:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest
```

Do not run the monitor, Finder launcher, or an elevated time-zone command as a development check. Fixture tests replace process enumeration, VPN checks, termination, and retry sleeps; they must remain non-destructive.

## Phase 06 boundary

Phase 06 adds no native helper, privilege request, firewall rule, route,
extension, or persistent service. Do not turn documentation examples into shell
commands. Any Phase 07 prototype must be isolated, explicitly authorized, and
use the `discover`/`prepare`/`install`/`verify`/`withdraw` contract in
[ADR-006](ADR-006-network-enforcement.md). It may not flush PF, reset Windows
Firewall, mutate a third-party VPN, or treat the monitor polling loop as an
enforcement control.

Phase 07 adds only deterministic representation of adapter absence. Do not
replace `UNAVAILABLE` with a command-success, route, process-stop, or
configuration-based `ENFORCED` result. A native adapter requires a separate
security review, signing/deployment prerequisites, an isolated authorized
environment, and the traffic evidence listed in ADR-006 before it may be
connected to either monitor.

The read-only macOS preflight is `bash ./tools/check-macos-enforcement-readiness.sh`.
Its checks and limitations are documented in
[macOS enforcement readiness](MACOS_ENFORCEMENT_READINESS.md). It must not be
used as evidence that an entitlement, installed extension, or traffic policy
exists.

## Phase 08 boundary

`CLAUDE_WATCH_PUBLIC_IP_MONITORING` defaults to `disabled`. Enabling it only reports the capability gate; it cannot cause a request while `protection` is `UNAVAILABLE`. IPv4/IPv6 endpoint lists accept one to three safe HTTPS host URLs and default to `https://api.ipify.org` and `https://api6.ipify.org`. Do not add a direct `curl`, `Invoke-WebRequest`, proxy bypass, redirect follow, DNS bypass, or route-only exception before a native adapter can truthfully report `ENFORCED`.

## Official references

- [Apple: change date and time on Mac](https://support.apple.com/guide/mac-help/change-the-date-and-time-mchlp2996/mac) — user-facing time-zone behavior; privileged command behavior still needs platform testing.
- [Apple `ps` manual](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man1/ps.1.html) — `lstart` records command start time; command/argument output is not a trustworthy identity source.
- [Microsoft: Win32_Process](https://learn.microsoft.com/windows/win32/cimwin32prov/win32-process) and [Stop-Process](https://learn.microsoft.com/powershell/module/microsoft.powershell.management/stop-process?view=powershell-5.1) — Windows exposes `ExecutablePath` and `CreationDate`, while termination can require permissions and is asynchronous.
- [Microsoft: Get-VpnConnection](https://learn.microsoft.com/en-us/powershell/module/vpnclient/get-vpnconnection?view=windowsserver2025-ps) and [Get-NetAdapter](https://learn.microsoft.com/en-us/powershell/module/netadapter/get-netadapter?view=windowsserver2025-ps) — cmdlet availability/output are platform-dependent and can fail.
- [Microsoft: Get-NetRoute](https://learn.microsoft.com/powershell/module/nettcpip/get-netroute?view=windowsserver2019-ps) and [Get-NetIPInterface](https://learn.microsoft.com/powershell/module/nettcpip/get-netipinterface?view=windowsserver2019-ps) — Windows route preference includes route and interface metrics; IPv4 and IPv6 interfaces are distinct.
- [GNU Bash `SECONDS`](https://www.gnu.org/software/bash/manual/html_node/Bash-Variables.html) — Bash 3.2 fallback timing is system-clock-derived; a backwards observation is rejected as stale. macOS prefers the locally available `Time::HiRes` monotonic clock when present.
- [Microsoft `Stopwatch`](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.stopwatch.gettimestamp) — Windows uses elapsed stopwatch time for observation freshness and terminal refresh deadlines rather than `Get-Date` wall-clock deadlines.
- [Microsoft `Stop-Job`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/stop-job?view=powershell-5.1) and [Remove-Job](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/remove-job?view=powershell-5.1) — future Windows diagnostic workers must be stopped and removed. Phase 03 starts no jobs; its scheduler is only a tested state contract.
- [ipify API](https://www.ipify.org/) — default text endpoints; `api6.ipify.org` fails when IPv6 is unavailable. No active request is made in this phase.
- [IANA IPv4 registry](https://www.iana.org/assignments/iana-ipv4-special-registry/iana-ipv4-special-registry.xhtml) and [IPv6 registry](https://www.iana.org/assignments/iana-ipv6-special-registry/iana-ipv6-special-registry.xhtml) — Phase 08 rejects local, documentation, multicast, reserved, and non-global address classes.
- [Apple Network Extension entitlement](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.developer.networking.networkextension), [TN3134 deployment guidance](https://developer.apple.com/documentation/technotes/tn3134-network-extension-provider-deployment), and [`NEFilterFlow`](https://developer.apple.com/documentation/networkextension/nefilterflow) — a macOS content filter is a system extension from macOS 10.15 and needs product-owned entitlement, signing/provisioning, and deployment validation.
- [Microsoft WFP overview](https://learn.microsoft.com/en-us/windows/win32/fwp/windows-filtering-platform-start-page), [per-layer conditions](https://learn.microsoft.com/en-us/windows/win32/fwp/filtering-conditions-available-at-each-filtering-layer), [ALE stateful filtering](https://learn.microsoft.com/en-us/windows/win32/fwp/ale-stateful-filtering), and [transactions](https://learn.microsoft.com/en-us/windows/win32/fwp/transaction-management) — WFP is the only Windows candidate, not a claim that the required policy has been implemented or validated.
- [Git: git-merge-base](https://git-scm.com/docs/git-merge-base) — fork/upstream ancestry comparison.
- [GitHub Actions: automatic token authentication](https://docs.github.com/actions/security-for-github-actions/security-guides/automatic-token-authentication) — workflow permissions are explicitly limited to read-only contents.

These references do not guarantee support for this program's particular VPN providers, macOS version, hardware, or runner image.
