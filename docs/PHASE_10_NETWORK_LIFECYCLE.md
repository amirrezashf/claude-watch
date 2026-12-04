# Phase 10 — Network lifecycle management

## Status: PARTIAL

The monitor now invalidates stale network evidence across lifecycle changes and
revalidates it under a new generation. It does not add a firewall, native
enforcement adapter, traffic capture, privilege, or network configuration
change. Therefore it cannot claim uninterrupted traffic protection during a
transition; Phase 07 protection remains `UNAVAILABLE` on both platforms.

## Lifecycle contract

Each lifecycle state is `generation|reason|changed-monotonic-ms|pending`.
Reasons are normalized and contain no SSID, BSSID, local address, gateway,
resolver, route, or interface identifier. A new non-coalesced event advances
the generation, cancels the bounded diagnostic schedule, terminates its active
macOS worker if present, and replaces VPN, routing, connectivity, DNS,
traffic, and public-IP observations with zero-freshness `UNKNOWN`/`STALE`
state. Results and policy decisions for an earlier generation are rejected by
the existing freshness and scheduler contracts.

The monitor then recollects route, tunnel, DNS-configuration, identity, and
protection availability evidence under the new generation before the existing
process policy may allow a supported Claude process. A successful recollection
is route evidence only: it never upgrades `protection` to `ENFORCED`, starts a
public-IP request, or proves DNS/application traffic traversal.

Duplicate events with the same reason within
`CLAUDE_WATCH_NETWORK_EVENT_DEBOUNCE_MS` (default `250`) are coalesced. A
different event class always advances the generation. The status screen shows
only the normalized latest reason and generation.

## Event sources and reconciliation

| Platform | Event hint | Reconciliation and failure handling |
| --- | --- | --- |
| macOS / Bash 3.2 | A small unprivileged observer is compiled locally from `native/macos/claude-watch-lifecycle-monitor.c` with the system `clang`. It uses `SystemConfiguration` Dynamic Store callbacks for global/interface IPv4/IPv6/DNS changes and the IOKit `IORegisterForSystemPower` callback for sleep/wake. It emits only `network-event` or `resume-event`. | The observer writes its fixed token to a private event file; the Bash monitor coalesces it and advances generation (`resume-event` becomes `resume-detected`). If build, subscription, or worker health fails, it reports `monitor-subscription-failed` once and bounded reconciliation continues. The normal refresh recollects route/tunnel and count-only DNS configuration. Its configured maximum interval is `CLAUDE_WATCH_NETWORK_RECONCILIATION_MS` (default `5000`); terminal refresh must be equal or shorter. A wall-clock gap greater than three refresh periods remains a fallback `resume-detected`; a backwards wall-clock value produces `clock-change-detected`. |
| Windows PowerShell 5.1 | `NetworkChange.NetworkAddressChanged`, `NetworkAvailabilityChanged`, and `SystemEvents.PowerModeChanged` are registered into the current PowerShell event queue. `Resume` is normalized as `resume-detected`. | The same bounded refresh re-reads `Get-NetIPInterface`, `Get-NetIPAddress`, `Get-NetRoute`, and count-only DNS configuration. Registration failures are explicit and do not disable reconciliation. Subscribers are unregistered in `finally`. System event delivery can be unavailable in contexts without a usable message pump, so it is never a security control. |

The snapshot/fingerprint includes only observation status/reason and DNS
configuration counters. It detects route/tunnel/interface/DNS changes that do
not emit a usable event. Interface labels and SSIDs are not treated as network
trust or hotspot identity.

## Configuration

| Variable | Default | Bound |
| --- | --- | --- |
| `CLAUDE_WATCH_NETWORK_RECONCILIATION_MS` | `5000` | 1000–300000; must not be shorter than the terminal refresh |
| `CLAUDE_WATCH_NETWORK_EVENT_DEBOUNCE_MS` | `250` | 0 through the reconciliation bound; applies to normalized fingerprint/resume/clock lifecycle events on macOS and event queue entries on Windows |
| `CLAUDE_WATCH_MACOS_EVENT_MONITOR` | `auto` | `auto` compiles/starts the unprivileged observer after each synchronous process-policy decision when needed; `disabled` uses reconciliation only |

These controls only manage observation work. They do not relax process policy,
authorization, route requirements, or the missing Phase 07 enforcement
adapter.

## Validation and limitations

| Check | macOS | Windows |
| --- | --- | --- |
| Pure lifecycle state, duplicate/out-of-order event, resume, generation and revalidation fixtures | PASS — `bash ./tests/bash/test-core.sh` | NOT RUN — Windows execution remains outside the authorized scope |
| Native lifecycle observer build/start/normalized-token/cleanup | PASS — `bash ./tests/bash/test-phase10-lifecycle-monitor.sh`; no host network state was changed | N/A |
| Bash syntax and entry-point self-test | PASS locally | N/A |
| PowerShell parser, self-test, and fixture suite | N/A | NOT RUN — no Windows PowerShell 5.1 host is available in the authorized scope |
| Real Wi-Fi transition | PASS — source-loaded observer received `network-event` for authorized `en0` off and on transitions; Wi-Fi and HTTPS connectivity recovered after the test | NOT RUN — no authorized Windows host |
| Real sleep/wake transition | PASS — authorized `pmset sleepnow` produced `resume-detected` from the observer; `pmset -g log` recorded the subsequent wake. This is lifecycle invalidation evidence, not traffic proof. | NOT RUN — no authorized Windows host |
| Real Ethernet/hotspot/VPN/DNS/route transition, packet capture and enforcement coverage | NOT RUN — no isolated authorized traffic lab was supplied | BLOCKED — no authorized Windows host, validated WFP adapter, or isolated traffic lab |

The current macOS validation proves deterministic logic plus observer build,
startup, normalized-token delivery, cleanup, one authorized Wi-Fi off/on
cycle, and one authorized short sleep/wake cycle. It does not validate
Ethernet/hotspot/VPN/DNS/route events, coverage during a monitor gap, or
traffic restriction. Windows event APIs and cleanup are implemented from
documented interfaces but remain unexecuted. Apple documents
`IORegisterForSystemPower` as deprecated; it is retained here only as the
available unprivileged callback path and does not provide shutdown/restart
coverage.

## Rollback

This phase has no persistent system state. Revert the Phase 10 source and
documentation changes, then stop any running monitor with `x`, `q`, or
Ctrl-C. The cleanup path terminates the owned diagnostic worker and lifecycle
observer and removes their private temporary directories. No firewall, route,
DNS, VPN, System Extension, WFP filter, service, or scheduled task exists to
remove.

## Official references

- [Apple `scutil` manual](https://developer.apple.com/library/archive/documentation/System/Conceptual/ManPages_iPhoneOS/man8/scutil.8.html)
- [Apple `IORegisterForSystemPower` / power notifications](https://developer.apple.com/documentation/iokit/1557132-ioderegisterforsystempower)
- [Apple `IOAllowPowerChange`](https://developer.apple.com/documentation/iokit/1557064-ioallowpowerchange)
- [Microsoft `NetworkChange.NetworkAddressChanged`](https://learn.microsoft.com/en-us/dotnet/api/system.net.networkinformation.networkchange.networkaddresschanged?view=netframework-4.8.1)
- [Microsoft `NetworkChange.NetworkAvailabilityChanged`](https://learn.microsoft.com/en-us/dotnet/api/system.net.networkinformation.networkchange.networkavailabilitychanged?view=netframework-4.8.1)
- [Microsoft `SystemEvents.PowerModeChanged`](https://learn.microsoft.com/en-us/dotnet/api/microsoft.win32.systemevents.powermodechanged?view=windowsdesktop-9.0)
- [Microsoft `Register-ObjectEvent`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/register-objectevent?view=powershell-5.1)
