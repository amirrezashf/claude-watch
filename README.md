# Claude Watch

Claude Watch is an interactive terminal monitor for macOS and Windows. Every two seconds it identifies only supported Claude Desktop processes, obtains heuristic VPN evidence, and applies the project's existing time-zone policy. When the monitor considers its conditions unsafe, it attempts to stop confirmed local targets.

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

Every platform now represents VPN, internet, DNS, routing, protection, and connection-quality observations with an explicit status, source, reason code, observation time, freshness window, and generation. Statuses distinguish `CANDIDATE`, `VERIFIED`, `ABSENT`, `ERROR`, `UNKNOWN`, `STALE`, `NOT_IMPLEMENTED`, `UNAVAILABLE`, and adapter-only `ENFORCED`. Phase 04 implements VPN/routing observations; Phase 07 represents protection-adapter absence as `UNAVAILABLE`, never as protected; remaining deferred observations are never reported as healthy.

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

Phase 08 adds separate, in-memory IPv4/IPv6 observation contracts: the current and previous successful address, monotonic success time, freshness, endpoint source, network generation, and a status (`BASELINE`, `CURRENT`, `CHANGED`, `STALE`, `INCONSISTENT`, `ERROR`, `DISABLED`, or `UNAVAILABLE`). The first result is not a change; conflicting endpoint results are `INCONSISTENT`, and a transient failure retains the last-known address only as not-current/stale data. Public IP state never authorizes traffic, changes the process policy, proves VPN or application routing, proves a leak, or terminates a process.

Active probing is deliberately disabled by default (`CLAUDE_WATCH_PUBLIC_IP_MONITORING=disabled`) and remains unavailable even if set to `enabled`: this repository has no validated native enforcement adapter. It therefore starts no DNS or HTTP probe and cannot bypass a VPN or proxy policy. A future probe may dispatch only after fresh verified VPN and routing observations **and** a real `ENFORCED` adapter result; route inspection alone is insufficient. This is a Phase 08 **PARTIAL** implementation, not active public-IP monitoring.

### DNS and application traffic verification (Phase 09)

Phase 09 keeps four concepts separate: DNS configuration, DNS health from the
Phase 05 diagnostic, DNS-flow leak evidence, and per-application traffic-path
evidence. On macOS, the monitor reads `scutil --dns` and immediately reduces
it to in-memory counters for resolvers, IPv4/IPv6 families, scoped resolvers,
search domains, and local stubs. It does not display or persist resolver
addresses or domain names. This configuration observation is not DNS traffic
evidence: local stubs, split DNS, caches, delegated resolution, DoH, and DoT
can make configuration differ from the traffic a resolver or application uses.

There is no product-owned, validated DNS-flow or application-flow attribution
adapter in this release. Both live verification capabilities therefore report
`UNAVAILABLE`; they do not claim a clean DNS result or application traversal.
The deterministic models can represent confirmed unauthorized DNS/application
egress, an approved split-DNS exception, an observed selected-tunnel flow, and
ambiguous/delegated observations, but the monitor never fabricates those
results. No capture, TLS interception/decryption, active DNS name, remote
request, proxy bypass, privileged component, firewall rule, or persistent flow
log is introduced. See [Phase 09](docs/PHASE_09_DNS_AND_TRAFFIC_VERIFICATION.md).

The validated, rate-bounded configuration surface is `CLAUDE_WATCH_PUBLIC_IP_INTERVAL_MS` (minimum 30000; default 300000), `CLAUDE_WATCH_PUBLIC_IP_TIMEOUT_MS` (default 3000), `CLAUDE_WATCH_PUBLIC_IP_RETRY_LIMIT` (0–3 on macOS, default 1), `CLAUDE_WATCH_PUBLIC_IPV4_ENDPOINTS`, and `CLAUDE_WATCH_PUBLIC_IPV6_ENDPOINTS` (one to three HTTPS host URLs each). Defaults are ipify's text endpoints `https://api.ipify.org` and `https://api6.ipify.org`; the latter fails when IPv6 is unavailable. Endpoints are configurable only as safe HTTPS host URLs; local hosts, unsafe schemes, credentials, and redirects are not accepted. No public address is persisted or logged by this phase. Any future active worker must keep certificate verification, disable redirects, respect HTTP 429/`Retry-After`, cap response size, and use explicit family selection.

### Network lifecycle management (Phase 10)

Phase 10 treats network/power notifications as invalidation hints, never as a trusted-network or protection signal. Windows PowerShell 5.1 registers documented address, availability, and power-mode events. On macOS, an unprivileged observer is compiled locally from repository source with the system `clang`; it observes `SystemConfiguration` Dynamic Store network-state changes and IOKit sleep/wake callbacks, then emits only fixed tokens. A normalized lifecycle change advances the network generation, invalidates VPN/routing/DNS/connectivity/public-IP evidence, cancels obsolete diagnostic work, and requires fresh collection before the existing route-based process policy may allow Claude. Duplicate event storms are coalesced; periodic reconciliation recovers missed events. No SSID, BSSID, address, gateway, resolver, or interface identifier is persisted or rendered.

Event delivery does not provide leak prevention or continuous traffic protection. `NETWORK ENFORCEMENT` remains `UNAVAILABLE`; traffic proof is not available. An authorized macOS Wi-Fi off/on cycle and short sleep/wake cycle validated lifecycle-token delivery only. See [Phase 10 lifecycle management](docs/PHASE_10_NETWORK_LIFECYCLE.md) for configuration, recovery, and separate platform evidence.

### Connection quality monitoring (Phase 11)

Phase 11 adds deterministic, in-memory ICMP-quality models for independently scoped IPv4 and IPv6 destinations: median successful RTT, mean absolute difference of successive successful RTTs in an uninterrupted sequence (labelled jitter), and unanswered transmitted ICMP probes divided by transmitted probes (packet loss). Errors local to a command and cancelled samples are neither replies nor packet loss; incomplete evidence is `UNKNOWN`, never zero. Initial configurable thresholds are `GOOD` <=100 ms RTT, <=40 ms jitter, <=5% loss; `FAIR` <=200 ms, <=80 ms, <=20% loss; the remainder is `POOR`. Two consecutive known windows are required for a class transition; `UNKNOWN` applies immediately.

Active measurement defaults to `CLAUDE_WATCH_QUALITY_MONITORING=disabled` and remains `UNAVAILABLE` if enabled: this product has no verified `ENFORCED` adapter. It sends no ICMP/DNS traffic, starts no quality worker, and retains no sample history in the current release. Quality neither authorizes/denies VPN state nor changes diagnostics, enforcement, DNS/leak results, or process termination. Details, privacy implications, configuration, formulas, and platform evidence are in [the Phase 11 record](docs/PHASE_11_CONNECTION_QUALITY.md).

## Requirements and support status

Intended compatibility is macOS with the included Bash 3.2 and Windows 10/11 with Windows PowerShell 5.1. The monitor also needs the platform commands it invokes (`ps`, `scutil`, `netstat`, `systemsetup`, `codesign`, and `/usr/libexec/PlistBuddy` on macOS; supported networking cmdlets and CIM on Windows). Time-zone changes can request administrator credentials/UAC. Phase 08's deterministic IPv6 validation uses the system Perl `Socket` module already used by the macOS timing path; no dependency was added.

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

`Claude Watch.command` starts the Bash entry point from Finder only when it is
inside a non-symlink, user-owned, non-group/world-writable checkout of the
canonical `https://github.com/amirrezashf/claude-watch.git` remote on `main`.
It rejects detached HEADs, a different or ambiguous origin, untracked entry
points, unsafe file permissions, and symlinked launcher paths. Normal launch is
offline: it never clones, pulls, deletes, replaces, chmods, changes remotes, or
elevates privileges. Local modifications are preserved and shown as a warning.

An update is a separate, explicit operation and never starts the monitor:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

The update needs a clean checkout on `main`; it fetches only `origin/main`,
requires that its exact resulting commit equal the supplied full SHA, accepts
only a fast-forward, takes a repository-local update lock, and records the
previous commit at `refs/claude-watch/last-known-good`. It does not silently
change the remote or execute the downloaded revision. HTTPS, a Git remote, and
a commit SHA alone do not authenticate code. Supply the SHA only after checking
it against a trusted, signed release or independently verified provenance; this
repository currently publishes neither, so the launcher deliberately offers no
automatic update path.

If an explicit update must be inspected or recovered, leave the original
checkout untouched and create a separate review worktree from the saved ref:

```bash
git worktree add ../claude-watch-recovery refs/claude-watch/last-known-good
```

Do not use the Finder launcher from a standalone copied `.command` file. Clone
the canonical repository first. The launcher has no automatic rollback because
moving a Git branch backward would be a destructive operation; recovery is an
operator decision after reviewing the separate worktree.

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
