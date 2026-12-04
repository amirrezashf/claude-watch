# Claude Watch

Claude Watch is an interactive terminal monitor for macOS and Windows. Every two seconds it identifies only supported Claude Desktop processes, obtains heuristic VPN evidence, and applies the project's existing time-zone policy. When the monitor considers its conditions unsafe, it attempts to stop confirmed local targets.

## Attribution

Original project: [omidkorat/claude-watch](https://github.com/omidkorat/claude-watch).

> This is **not** a network-level kill switch. It does not install firewall rules, bind network traffic to a VPN, prove that traffic uses a VPN, or prevent traffic during monitor gaps. See [SECURITY.md](SECURITY.md) before relying on it for privacy or security.

## Current behavior

- macOS entry point: `./claude-watch.sh [--no-timezone]`; deterministic check: `--self-test`.
- Windows entry point: `powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 [-NoTimeZone]`; deterministic check: `-SelfTest`.
- `k` requests a verified stop for confirmed targets; `t` requests the New York target state; `i` requests the Iran hold state when no confirmed process is running; `x`, `q`, or Ctrl-C exits.
- By default, the target is New York only while a fresh legacy VPN candidate signal is present and Iran otherwise. Choosing to skip a time-zone change disables only time-zone handling for that monitor session; it does not disable the VPN-based termination behavior.

On macOS, the current supported identity is the locally verified `/Applications/Claude.app` bundle: bundle identifier `com.anthropic.claudefordesktop`, a valid Apple-rooted signature, and Anthropic's observed Team ID `Q6L2SF6YDW`. The monitor accepts only its main executable and the four observed Electron helper executables (`Claude Helper`, `Renderer`, `GPU`, and `Plugin`) whose direct parent is the verified desktop process. It uses `ps` executable metadata, not command-line arguments.

On Windows, the supported identity is intentionally narrower: only `Claude.exe` at the exact root executable path of an installed `Claude_pzs8sxrjxfjjc` AppX/MSIX package returned by `Get-AppxPackage`. It must also have a creation timestamp and readable executable path. Windows helpers, older/non-AppX distributions, Claude Code/CLI, Node.js, shells, and inaccessible processes remain unsupported and are never termination targets. Windows fixture coverage is maintained but is `NOT RUN` in the currently authorized scope.

An executable merely named `Claude`, a path or argument containing `claude`, Claude Code/CLI, Node.js, shells, generic runtimes, a moved/custom bundle, an orphan helper, unreadable metadata, or an unverified signature is not a supported target. Plausible but unverified desktop-shaped processes are deliberately excluded and are never stopped automatically or manually.

Manual and policy-triggered stops share one bounded path. On macOS, each candidate is re-enumerated immediately before `TERM`, allowed one second to exit, and revalidated before `KILL`. On Windows, the main window is asked to close, a bounded 500 ms grace period is allowed, and forced termination occurs only after a fresh PID, creation-time, and executable-path match. Results report stopped, already exited, skipped because identity changed or was uncertain, failed, and remaining targets. This reduces PID-reuse risk but cannot eliminate the check-to-use race inherent in polling shell tools.

## Network-state behavior

Every platform now represents VPN, internet, DNS, routing, protection, and connection-quality observations with an explicit status, source, reason code, observation time, freshness window, and generation. Statuses distinguish `CANDIDATE`, `VERIFIED`, `ABSENT`, `ERROR`, `UNKNOWN`, `STALE`, `NOT_IMPLEMENTED`, and `UNAVAILABLE`. Phase 04 implements VPN/routing observations; Phase 07 represents protection-adapter absence as `UNAVAILABLE`, never as protected; remaining deferred observations are never reported as healthy.

Phase 04 treats profiles and adapter/interface names only as `CANDIDATE` evidence. It emits `VERIFIED` only after a single selected tunnel has an operational assigned address and its stable interface identifier correlates with effective IPv4 and IPv6 default-route evidence. IPv4 accepts either `0.0.0.0/0` or OpenVPN-style `0.0.0.0/1` plus `128.0.0.0/1`; IPv6 requires `::/0` unless the user explicitly sets `CLAUDE_WATCH_IPV6_POLICY=disabled`. Ambiguous tunnels, a physical-route fallback, unavailable/malformed evidence, or incomplete IPv6 coverage do not authorize Claude. `CLAUDE_WATCH_VPN_INTERFACE` (macOS) and `CLAUDE_WATCH_VPN_INTERFACE_INDEX` (Windows) select one candidate explicitly when several are present.

Route verification is limited evidence about local route selection. It neither proves internet reachability, VPN-server transport, DNS behavior, public IP, application traffic traversal, absence of more-specific exceptions, leak resistance, nor a kill switch. It makes no route, DNS, VPN, firewall, or network-setting changes.

Phase 07 makes the absence of an enforcement adapter explicit in the terminal:
`NETWORK ENFORCEMENT: UNAVAILABLE` is not protection. macOS remains blocked
pending a product-owned, signed, entitled Network Extension and isolated
traffic proof. Windows WFP remains a conditional design candidate only and
cannot proceed without an authorized Windows validation environment. PF, VPN
names/extensions owned by other products, and firewall scripts are not
presented as a kill switch. See [ADR-006](docs/ADR-006-network-enforcement.md)
and the [Phase 07 record](docs/PHASE_07_NETWORK_ENFORCEMENT.md).

The native macOS delivery path is cancelled for the current project scope.
Accordingly, no System Extension, entitlement request, signing work, live
policy, packet capture, or traffic-enforcement claim is planned or performed.

The macOS core has deterministic policy preparation for a future adapter: it
rejects incomplete identity, tunnel, IPv4/IPv6, TCP/UDP, delegation, nonce,
revision, and generation evidence. This is not an adapter and does not install
or verify a network policy. `bash ./tools/check-macos-enforcement-readiness.sh`
checks local prerequisites without modifying the host.

Phase 05 adds a macOS-only, bounded, single-flight connectivity worker. It starts only after fresh route verification, checks the selected route before DNS and before every pinned HTTPS destination, and discards a result if routing changes. It uses the system resolver, short TCP/443 reachability checks, and two small HTTPS GETs with normal certificate verification; it never sends credentials or application traffic. A configured proxy causes a truthful `proxy-interference-suspected` result rather than a proxy bypass. The defaults contact `clients3.google.com/generate_204` and `www.cloudflare.com/cdn-cgi/trace` at most once per 30 seconds; configure the interval, total/per-probe budgets, or the strict `host|path|expected-status` list with `CLAUDE_WATCH_DIAGNOSTIC_INTERVAL_MS`, `CLAUDE_WATCH_DIAGNOSTIC_TIMEOUT_MS`, `CLAUDE_WATCH_DIAGNOSTIC_PROBE_TIMEOUT_MS`, and `CLAUDE_WATCH_HTTPS_PROBES`.

Diagnostics report `INTERNET_UNAVAILABLE` only after at least two IP/TCP and two system-DNS failures. DNS-only, TLS, proxy, endpoint-specific, partial, and ambiguous failures remain distinct and never change the existing route/process policy. A successful diagnostic does not prove protection, DNS-leak absence, public IP, application traffic routing, or a kill switch. Details are in [Architecture](docs/ARCHITECTURE.md).

### Public IP monitoring (Phase 08)

Phase 08 adds separate in-memory IPv4/IPv6 observation state: current and previous successful address, monotonic success time, freshness, source, network generation, and `BASELINE`, `CURRENT`, `CHANGED`, `STALE`, `INCONSISTENT`, `ERROR`, `DISABLED`, or `UNAVAILABLE` status. The first value is not a change; conflicting endpoints are not reported as a change; cached data is labelled not-current. Public IP state never authorizes traffic, changes the process policy, proves VPN/application routing or a leak, or terminates a process.

Active probing defaults to `CLAUDE_WATCH_PUBLIC_IP_MONITORING=disabled` and remains unavailable even when enabled, because this project has no validated native enforcement adapter. No DNS or HTTP probe is started. A future probe requires fresh verified VPN and routing observations plus a real `ENFORCED` adapter result; route inspection alone is insufficient. The configuration surface is `CLAUDE_WATCH_PUBLIC_IP_INTERVAL_MS` (minimum 30000; default 300000), `CLAUDE_WATCH_PUBLIC_IP_TIMEOUT_MS` (default 3000), `CLAUDE_WATCH_PUBLIC_IP_RETRY_LIMIT` (0–3; default 1), and one-to-three safe HTTPS URLs in each of `CLAUDE_WATCH_PUBLIC_IPV4_ENDPOINTS` and `CLAUDE_WATCH_PUBLIC_IPV6_ENDPOINTS`. Defaults are ipify text endpoints `https://api.ipify.org` and `https://api6.ipify.org`; no address is persisted or logged.

## Requirements and support status

Intended compatibility is macOS with the included Bash 3.2 and Windows 10/11 with Windows PowerShell 5.1. The monitor also needs the platform commands it invokes (`ps`, `scutil`, `netstat`, `systemsetup`, `codesign`, and `/usr/libexec/PlistBuddy` on macOS; supported networking cmdlets and CIM on Windows). Time-zone changes can request administrator credentials/UAC.

The only host validated in Phase 01 was macOS 27.2.1 on Apple silicon (`arm64`) with `/bin/bash` 3.2.57. Windows execution, Intel macOS execution, and GitHub Actions execution are not established by local inspection; see [docs/TESTING.md](docs/TESTING.md).

## Installation and use

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh
./claude-watch.sh
```

To avoid time-zone prompts for the current run:

```bash
./claude-watch.sh --no-timezone
```

On Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1
```

`-ExecutionPolicy Bypass` affects only that PowerShell invocation. Do not run either monitor merely to test it: it can terminate matching processes and may prompt to change the system time zone.

### Finder launcher

`Claude Watch.command` starts the Bash entry point from Finder. Its current implementation can clone or fast-forward pull Git content before running the monitor. It skips pulling when the selected repository is dirty, but it does not pin a trusted revision or verify release signatures. Do not treat it as a trusted updater. Launcher trust, update, and managed-clone hardening are deferred to Phase 12.

## Development

Run deterministic checks without starting the monitor:

```bash
bash -n ./lib/claude-watch-core.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./claude-watch.sh --self-test
```

For Windows commands and CI coverage, see [docs/TESTING.md](docs/TESTING.md). Architecture, safety boundaries, and planned work are in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [SECURITY.md](SECURITY.md), and [docs/ROADMAP.md](docs/ROADMAP.md).

## License

[MIT](LICENSE)
