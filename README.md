# Claude Watch

[فارسی](README.fa.md)

Claude Watch is an interactive terminal monitor for supported Claude Desktop
processes on macOS and Windows. It collects conservative local VPN/route
evidence, applies the project's existing time-zone policy, and uses a bounded,
revalidated stop path only for supported, verified local process identities.

> This is not a network kill switch. It does not install firewall rules, bind
> application traffic to a VPN, prove DNS or application traffic paths, prevent
> traffic during monitor gaps, or establish a leak-free connection. Read
> [SECURITY.md](SECURITY.md) before relying on it for privacy or security.

## Purpose and supported use

The monitor is intended to keep a narrowly identified local Claude Desktop
process closed unless its existing policy has fresh route-correlated VPN
evidence and, when enabled, the expected time-zone state. It is not a VPN
client, traffic-enforcement product, background service, telemetry agent, or
automatic updater.

On macOS, the supported target is the locally verified
`/Applications/Claude.app` bundle with bundle identifier
`com.anthropic.claudefordesktop`, a valid Apple-rooted signature, and the
observed Anthropic Team ID `Q6L2SF6YDW`. Only its main executable and the four
observed Electron helpers with the verified desktop parent are eligible. On
Windows, the supported target is only `Claude.exe` at the exact root executable
path of a `Claude_pzs8sxrjxfjjc` AppX/MSIX package returned by
`Get-AppxPackage`.

Names, arguments, shells, Node.js, Claude Code/CLI, generic runtimes, custom or
moved bundles, orphan helpers, unreadable metadata, and unverified identities
are not targets. This deliberate narrowness reduces accidental termination; it
does not eliminate polling or PID-reuse races.

## Current capability status

| Capability | Status | Meaning |
| --- | --- | --- |
| Process identification and bounded stop | IMPLEMENTED | Fresh identity checks precede termination; fixtures cover the path. |
| VPN/routing observation | IMPLEMENTED | A selected tunnel needs address and default-route correlation. Profile/interface names alone are candidates. |
| Connectivity diagnostic | IMPLEMENTED, limited | macOS-only, route-gated, bounded diagnostic; it does not authorize Claude or prove protection. |
| Lifecycle invalidation | IMPLEMENTED, limited | Network/sleep hints invalidate old observations; they are not trusted network signals. |
| DNS configuration summary | IMPLEMENTED, limited | Count-only configuration observation; it is not DNS-flow evidence. |
| Network enforcement | UNAVAILABLE | No product-owned Network Extension or WFP adapter exists. |
| DNS-leak and application-flow verification | UNAVAILABLE | No validated live flow-visibility adapter exists. |
| Public-IP and quality monitoring | DISABLED / UNAVAILABLE | Deterministic models exist, but active workers remain gated by unavailable enforcement. |
| Stable release | BLOCKED | See [Release](docs/RELEASE.md). |

`VERIFIED` route evidence means only that local route/interface observations
met the implemented checks for that generation. It does not prove the VPN
server, public IP, DNS behavior, application traffic, absence of more-specific
routes, or network enforcement.

## Platform, runtime, and VPN evidence

The implementation targets macOS with the included Bash 3.2-compatible source
and Windows 10/11 with Windows PowerShell 5.1. The only recorded local
platform evidence is macOS 27.2.1 on Apple silicon (`arm64`) with Bash 3.2.57,
for safe deterministic checks. Intel macOS and Windows execution are `NOT RUN`;
Windows validation is outside the current authorized scope. No live
compatibility claim is made for OpenVPN, WireGuard, IKEv2, Tailscale, proxy,
IPv4-only, IPv6-only, or multi-tunnel configurations. See
[Compatibility](docs/COMPATIBILITY.md) and [Testing](docs/TESTING.md).

## Installation and initial configuration

Clone the canonical fork; do not run a copied Finder launcher:

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh 'Claude Watch.command'
```

The macOS path uses `ps`, `scutil`, `netstat`, `codesign`, `systemsetup`, and
`/usr/libexec/PlistBuddy`; the optional lifecycle observer uses system `clang`.
The Windows path requires Windows PowerShell 5.1 plus the relevant AppX and
network cmdlets. There is no signed installer, package, notarized app, or
published release artifact.

## Usage and controls

Run the interactive monitor only when you accept that it can stop a supported
local Claude Desktop process and may request time-zone elevation:

```bash
./claude-watch.sh
./claude-watch.sh --no-timezone
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -NoTimeZone
```

`--no-timezone` / `-NoTimeZone` disables time-zone handling only for the
current monitor session; it does not disable VPN-based process policy.
`-ExecutionPolicy Bypass` applies only to that PowerShell invocation.

While running, `k` requests a verified stop, `t` prepares the New York target
state, `i` requests the Iran hold state when no confirmed process is running,
and `x`, `q`, or Ctrl-C exits. The default policy requires fresh verified route
evidence before Claude is allowed; it otherwise holds Tehran (`Asia/Tehran`).
The New York target is `America/New_York` on macOS and the corresponding
Windows time-zone identifier. A time-zone change may require administrator
credentials/UAC and is verified against the observed system state.

## Configuration

Configuration is read from `CLAUDE_WATCH_*` environment variables at startup;
invalid values fail validation. The main defaults are a two-second refresh,
five-second observation freshness, 30-second diagnostic/quality intervals,
public-IP monitoring disabled, quality monitoring disabled, and IPv6 route
evidence required on macOS. `enabled` for public-IP or quality monitoring is
only an accepted setting: the current missing enforcement adapter keeps active
workers unavailable and prevents DNS/HTTP/ICMP probes.

Use an explicit interface selector only to resolve an otherwise ambiguous VPN
candidate. It does not create or protect a tunnel:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

The full defaults, platform distinctions, constraints, endpoints, thresholds,
and safety limits are in [Configuration](docs/CONFIGURATION.md).

## Permissions, privacy, and security boundaries

Read-only process, route, and DNS-configuration observations use normal user
permissions where the operating system permits them. Time-zone changes can
prompt for elevation. The project currently installs no daemon, privileged
helper, system extension, firewall rule, VPN profile, packet capture, persistent
network policy, telemetry, or automatic update mechanism.

The macOS diagnostic can make bounded route-gated requests to its configured
endpoints when its gate permits. Public-IP and quality workers do not start in
the current release. DNS configuration is reduced to in-memory counters; the
monitor does not claim to observe DNS flows or Claude traffic. See
[SECURITY.md](SECURITY.md) and [Architecture](docs/ARCHITECTURE.md).

## Troubleshooting

`NETWORK ENFORCEMENT: UNAVAILABLE` is an expected truthful status, not a
misconfiguration. If VPN routing is not verified, check the intended tunnel,
address, and route evidence; with multiple candidates, explicitly select the
correct interface/index or leave the fail-closed state intact. Do not add PF,
firewall, or third-party VPN rules as an unvalidated workaround.

For configuration, time-zone, and launcher recovery guidance, see
[Troubleshooting](docs/TROUBLESHOOTING.md). Use deterministic checks rather
than launching the monitor merely to test it.

## Updates, rollback, and uninstallation

Normal Finder launch is offline. It never clones, pulls, changes remotes,
deletes files, changes permissions, or executes downloaded code. A separate
pinned update requires a clean `main` checkout and an independently reviewed
full SHA:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

Only a fast-forward to exactly that fetched `origin/main` commit is allowed;
the old revision is retained at `refs/claude-watch/last-known-good`. A SHA and
HTTPS do not authenticate source. Review the saved revision in a separate
worktree before any operator-chosen rollback. Removal is simply exiting the
monitor and, after preserving needed work, deleting that specific source clone.
Detailed procedures are in [Installation](docs/INSTALLATION.md).

## Testing and development

The safe checks are deterministic and must not start the interactive monitor,
terminate real processes, change time zones/networking, require a VPN, or run
the Finder launcher:

```bash
bash -n ./lib/claude-watch-core.sh
bash -n ./lib/claude-watch-launcher.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./tests/bash/test-launcher.sh
bash ./tests/bash/test-enforcement-readiness.sh
bash ./tests/bash/test-phase09-lab-readiness.sh
bash ./tests/bash/test-phase10-lifecycle-monitor.sh
bash ./claude-watch.sh --self-test
bash ./tools/check-documentation.sh
```

The compatibility workflow runs portable Bash syntax, core/launcher fixtures,
self-test, and documentation checks on Linux. It does not replace macOS or
Windows validation. See [Testing](docs/TESTING.md),
[Development](docs/DEVELOPMENT.md), and [Contributing](CONTRIBUTING.md).

## Releases, roadmap, license, and attribution

`0.1.0-rc.1` is a proposal only. Stable publication is blocked by missing
enforcement, controlled traffic evidence, a soak, performance baseline,
installation/recovery evidence, Intel macOS validation, and authorized Windows
validation. Do not create a tag or GitHub Release without explicit approval.
See [Release](docs/RELEASE.md), [release-candidate record](docs/RELEASE_CANDIDATE.md),
and [Roadmap](docs/ROADMAP.md).

Claude Watch is licensed under the [MIT License](LICENSE). This fork preserves
the original project and contributor attribution. Its verified upstream
relationship and current synchronization decision are recorded in
[Upstream synchronization](docs/UPSTREAM_SYNC.md).
