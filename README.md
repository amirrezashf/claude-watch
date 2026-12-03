# Claude Watch

Claude Watch is an interactive terminal monitor for macOS and Windows. Every two seconds it lists process names that match the current Claude-name rule, obtains heuristic VPN evidence, and applies the project's existing time-zone policy. When the monitor considers its conditions unsafe, it attempts to terminate matching local processes.

> This is **not** a network-level kill switch. It does not install firewall rules, bind network traffic to a VPN, prove that traffic uses a VPN, or prevent traffic during monitor gaps. See [SECURITY.md](SECURITY.md) before relying on it for privacy or security.

## Current behavior

- macOS entry point: `./claude-watch.sh [--no-timezone]`; deterministic check: `--self-test`.
- Windows entry point: `powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 [-NoTimeZone]`; deterministic check: `-SelfTest`.
- `k` kills matching processes; `t` requests the New York target state; `i` requests the Iran hold state when no matching process is running; `x`, `q`, or Ctrl-C exits.
- By default, the target is New York while the VPN heuristic reports connected and Iran otherwise. Choosing to skip a time-zone change disables only time-zone handling for that monitor session; it does not disable the VPN-based termination behavior.

The current process rule matches process names beginning with `Claude`, followed by the end of the name, a space, or `-`. It does not inspect arbitrary command-line text. This is still a name-based heuristic and can match an unrelated process with a similar name; Phase 02 owns conservative identification and verified termination.

The macOS VPN heuristic checks connected `scutil --nc` services, active `utun` interfaces in `scutil --nwi`, then selected tunnel routes. The Windows heuristic checks connected `Get-VpnConnection` profiles, named active adapters, then `Win32_NetworkAdapter`. Tunnel interfaces and adapter names can be used by non-VPN software, while some VPN configurations may not match; neither result proves routing, reachability, or leak absence. Phase 04 owns VPN/routing verification.

## Requirements and support status

Intended compatibility is macOS with the included Bash 3.2 and Windows 10/11 with Windows PowerShell 5.1. The monitor also needs the platform commands it invokes (`scutil`, `netstat`, `systemsetup`, and `pgrep` on macOS; supported networking cmdlets and CIM on Windows). Time-zone changes can request administrator credentials/UAC.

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
