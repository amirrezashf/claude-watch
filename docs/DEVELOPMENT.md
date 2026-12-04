# Development

## Baseline and compatibility contract

Keep `/bin/bash` syntax compatible with Bash 3.2: no associative arrays, `mapfile`, `coproc`, or newer shell features. Keep PowerShell syntax and APIs compatible with Windows PowerShell 5.1; do not require PowerShell 7. The baseline source snapshot is fork `70b75fce94bd1f3523403db020820510e54b597e` and upstream `c2e587e4d61a62b835640058f15cb2b1d7b5707f`, audited on 2026-12-03.

The local Phase 02 host is macOS 27.2.1, arm64, and `/bin/bash` 3.2.57. Its `/Applications/Claude.app` was observed with bundle identifier `com.anthropic.claudefordesktop`, valid Apple-rooted signature, and Team ID `Q6L2SF6YDW`; a separately located ad-hoc-signed Claude-shaped bundle was deliberately excluded. This is test evidence, not a promise of compatibility with every macOS release or CPU. Windows 10/11 and Windows PowerShell 5.1 are intended targets but are not locally executed in the current authorized scope.

## Safe local checks

```bash
bash -n ./lib/claude-watch-core.sh
bash -n ./lib/claude-watch-launcher.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./tests/bash/test-launcher.sh
bash ./claude-watch.sh --self-test
```

Phase 04 retains the positive-integer timing overrides and adds `CLAUDE_WATCH_VPN_INTERFACE` on macOS or `CLAUDE_WATCH_VPN_INTERFACE_INDEX` on Windows for an explicit selection when several tunnel candidates exist. `CLAUDE_WATCH_IPV6_POLICY` is `required` by default; only the explicit `disabled` value permits a verified route observation without IPv6 default-route evidence. These settings affect evidence selection only; no override changes routes, DNS, VPN, firewall, or enforcement.

Windows fixture commands are retained for a future, explicitly authorized Windows validation scope. Do not run them under the current project scope:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest
```

Do not run the monitor, Finder launcher, or an elevated time-zone command as a development check. Fixture tests replace process enumeration, VPN checks, termination, and retry sleeps; they must remain non-destructive.

## Phase 12 launcher boundary

The Finder launcher is a macOS-only wrapper. Normal launch is offline and may
only execute the canonical, user-owned checkout beside the launcher; it does not
discover alternative directories or repair permissions. Its explicit update
mode is intentionally excluded from tests because even a fast-forward mutates a
real checkout. See the [installation guidance](../README.md#updates-rollback-and-uninstallation),
[Phase 12 record](PHASE_12_INTEGRATION_AND_RELEASE.md), and
[release-candidate record](RELEASE_CANDIDATE.md) before validating it in a
disposable clone.

## Phase 10 boundary

Lifecycle events only invalidate observations. Keep event handlers small: they may enqueue a normalized reason but must not probe, alter routes/DNS/VPN, change firewall/enforcement policy, terminate a process, or decide that a network is trusted. The bounded refresh reconciliation remains required for lost events, startup after resume, and subscription failures. Preserve the generation check on every asynchronous diagnostic result and clean up every owned watcher/subscriber on exit. Do not persist or render SSIDs, BSSIDs, addresses, gateway/resolver values, or raw event payloads.

The macOS observer at `native/macos/claude-watch-lifecycle-monitor.c` uses only
`SystemConfiguration` and `CoreFoundation`; it is compiled into a `0700`
temporary directory at monitor runtime and must emit only `network-event`.
Keep it unprivileged and free of identifiers, probes, configuration writes, or
network policy. Run its macOS-only non-destructive check separately:

```bash
bash ./tests/bash/test-phase10-lifecycle-monitor.sh
```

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

`CLAUDE_WATCH_PUBLIC_IP_MONITORING` defaults to `disabled`. It may be set to
`enabled` only to make the terminal report the capability gate; it does not
cause a request while `protection` is `UNAVAILABLE`. The independent IPv4 and
IPv6 endpoint lists accept one to three safe HTTPS host URLs and default to
`https://api.ipify.org` and `https://api6.ipify.org`. The cadence is separate
from the fast safety loop: `CLAUDE_WATCH_PUBLIC_IP_INTERVAL_MS` is at least
30000 (default 300000), timeout is bounded by that interval, and retry is
bounded. Do not add a direct `curl`, `Invoke-WebRequest`, proxy bypass,
redirect follow, DNS bypass, or route-only exception before a native adapter
can make the `ENFORCED` result truthful.

## Phase 09 isolated-lab boundary

Native macOS enforcement remains cancelled and Windows work remains out of
scope. Do not run a capture or active probe on a normal workstation. Before a
separately authorized lab session, run the read-only preflight with explicit,
operator-attested values:

```bash
CLAUDE_WATCH_LAB_AUTHORIZED=yes \
CLAUDE_WATCH_LAB_PHYSICAL_INTERFACE=en9 \
CLAUDE_WATCH_LAB_TUNNEL_INTERFACE=utun9 \
CLAUDE_WATCH_LAB_DNS_DOMAIN=phase09-lab.example.test \
CLAUDE_WATCH_LAB_TRAFFIC_HOST=traffic.phase09-lab.example.test \
bash ./tools/check-phase09-lab-readiness.sh
```

`PREPARED` means only that supplied labels and local prerequisites passed. It
does not attest isolation, endpoint ownership, tunnel routing, source-process
attribution, capture permission, or enforcement. Every live session needs a
new explicit confirmation, a metadata-only capture filter limited to owned
test traffic, bounded duration, cleanup proof, and receiver-side evidence.

## Phase 11 boundary

`CLAUDE_WATCH_QUALITY_MONITORING` defaults to `disabled`. Setting it to
`enabled` currently reports only the enforcement gate; it must not result in
`ping`, `Test-Connection`, DNS resolution, a background worker, or a route-only
exception while `protection` is `UNAVAILABLE`. Validated bounded settings are
the interval (minimum 30000 ms), batch/per-probe deadlines, 3–10 sample budget,
minimum successful-evidence count, two numeric global IPv4/IPv6 destinations,
and ordered GOOD/FAIR RTT, jitter, and loss thresholds. A future worker must
use the existing generation, single-flight, cancellation, and cleanup contract;
quality may not affect the process policy.

## Official references

- [Apple: change date and time on Mac](https://support.apple.com/guide/mac-help/change-the-date-and-time-mchlp2996/mac) — user-facing time-zone behavior; privileged command behavior still needs platform testing.
- [Apple `ps` manual](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man1/ps.1.html) — `lstart` records command start time; command/argument output is not a trustworthy identity source.
- [Microsoft: Win32_Process](https://learn.microsoft.com/windows/win32/cimwin32prov/win32-process) and [Stop-Process](https://learn.microsoft.com/powershell/module/microsoft.powershell.management/stop-process?view=powershell-5.1) — Windows exposes `ExecutablePath` and `CreationDate`, while termination can require permissions and is asynchronous.
- [Microsoft: Get-VpnConnection](https://learn.microsoft.com/en-us/powershell/module/vpnclient/get-vpnconnection?view=windowsserver2025-ps) and [Get-NetAdapter](https://learn.microsoft.com/en-us/powershell/module/netadapter/get-netadapter?view=windowsserver2025-ps) — cmdlet availability/output are platform-dependent and can fail.
- [Microsoft: Get-NetRoute](https://learn.microsoft.com/powershell/module/nettcpip/get-netroute?view=windowsserver2019-ps) and [Get-NetIPInterface](https://learn.microsoft.com/powershell/module/nettcpip/get-netipinterface?view=windowsserver2019-ps) — Windows route preference includes route and interface metrics; IPv4 and IPv6 interfaces are distinct.
- [GNU Bash `SECONDS`](https://www.gnu.org/software/bash/manual/html_node/Bash-Variables.html) — Bash 3.2 fallback timing is system-clock-derived; a backwards observation is rejected as stale. macOS prefers the locally available `Time::HiRes` monotonic clock when present.
- [Microsoft `Stopwatch`](https://learn.microsoft.com/en-us/dotnet/api/system.diagnostics.stopwatch.gettimestamp) — Windows uses elapsed stopwatch time for observation freshness and terminal refresh deadlines rather than `Get-Date` wall-clock deadlines.
- [Microsoft `Stop-Job`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/stop-job?view=powershell-5.1) and [Remove-Job](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/remove-job?view=powershell-5.1) — future Windows diagnostic workers must be stopped and removed. Phase 03 starts no jobs; its scheduler is only a tested state contract.
- [RFC 3393](https://www.rfc-editor.org/rfc/rfc3393.html) — delay variation terminology; Phase 11 documents its bounded RTT-based approximation rather than claiming a one-way measurement.
- [Microsoft `Test-Connection`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/test-connection?view=powershell-5.1) — future Windows ICMP work must use supported PowerShell 5.1 count, timeout, and family controls and structured result data, not localized console output.
- [ipify API](https://www.ipify.org/) — the documented text defaults are `api.ipify.org` for IPv4 and `api6.ipify.org` for IPv6; the IPv6 endpoint fails when IPv6 is unavailable. Its API documentation says no visitor information is logged, but an endpoint still necessarily observes a connecting IP, so no active request is made in this phase.
- [curl options](https://curl.se/docs/manpage.html) — `-4`/`-6`, HTTPS protocol restriction, bounded transfers, TLS validation, and zero redirects are required future-worker controls; the current Phase 08 model invokes none of them.
- [IANA IPv4 special-purpose registry](https://www.iana.org/assignments/iana-ipv4-special-registry/iana-ipv4-special-registry.xhtml) and [IPv6 registry](https://www.iana.org/assignments/iana-ipv6-special-registry/iana-ipv6-special-registry.xhtml) — Phase 08 rejects local, documentation, multicast, reserved, and other non-global classes rather than treating address syntax alone as public evidence.
- [HTTP `Retry-After`](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Retry-After) — a future active worker must back off from 429/503 responses; no current worker parses this header because no public requests are dispatched.
- [Apple Network Extension entitlement](https://developer.apple.com/documentation/BundleResources/Entitlements/com.apple.developer.networking.networkextension), [TN3134 deployment guidance](https://developer.apple.com/documentation/technotes/tn3134-network-extension-provider-deployment), and [`NEFilterFlow`](https://developer.apple.com/documentation/networkextension/nefilterflow) — a macOS content filter is a system extension from macOS 10.15 and needs product-owned entitlement, signing/provisioning, and deployment validation.
- [Microsoft WFP overview](https://learn.microsoft.com/en-us/windows/win32/fwp/windows-filtering-platform-start-page), [per-layer conditions](https://learn.microsoft.com/en-us/windows/win32/fwp/filtering-conditions-available-at-each-filtering-layer), [ALE stateful filtering](https://learn.microsoft.com/en-us/windows/win32/fwp/ale-stateful-filtering), and [transactions](https://learn.microsoft.com/en-us/windows/win32/fwp/transaction-management) — WFP is the only Windows candidate, not a claim that the required policy has been implemented or validated.
- [Git: git-merge-base](https://git-scm.com/docs/git-merge-base) — fork/upstream ancestry comparison.
- [GitHub Actions: automatic token authentication](https://docs.github.com/actions/security-for-github-actions/security-guides/automatic-token-authentication) — workflow permissions are explicitly limited to read-only contents.

These references do not guarantee support for this program's particular VPN providers, macOS version, hardware, or runner image.

---

<div dir="rtl">

## فارسی

### قواعد مهندسی

مسیر Bash باید با Bash 3.2 سازگار بماند و مسیر PowerShell به Windows PowerShell 5.1 وابسته باشد؛ ویژگی‌های جدیدتر مانند associative array، `mapfile`، `coproc` یا PowerShell 7 dependency اضافه نکنید. observation و policy را deterministic و side effectها را در wrapperهای کوچک و قابل mock نگه دارید. پیش از تغییر process، network، route، time zone یا lifecycle، fixture/mocks لازم را ایجاد کنید.

### مرزهای ایمنی و validation

تست‌ها نباید فرایند واقعی را terminate کنند، time zone/network را عوض کنند، launcher را اجرا کنند یا VPN زنده بخواهند. هویت، VPN/route و protection باید از evidence با status/freshness/generation معتبر ساخته شوند؛ command success، profile name یا route تنها نباید به `ENFORCED` یا claim حفاظت تبدیل شود. telemetry، service privileged، firewall/network rule، update خودکار و remote-code execution به approval و review جداگانه نیاز دارد.

پیش از ارسال تغییر، دستورهای [Testing](TESTING.md)، `bash ./tools/check-documentation.sh`، `git diff --check` و بازبینی secret/unrelated artifact را انجام دهید. با هر رفتار کاربرمحور، هر دو بخش README و راهنمای فعال مرتبط را همگام کنید. Windows validation در scope فعلی اجرا نمی‌شود و CI Windows اضافه نمی‌گردد.

</div>
