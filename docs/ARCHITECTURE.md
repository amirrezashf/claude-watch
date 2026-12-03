# Architecture

## Current structure

```
terminal/Finder input
        │
        ├── claude-watch.sh ── process identity/termination + platform commands ── macOS state
        │       └── lib/claude-watch-core.sh ── pure parsing, state targets, process-record helpers
        │
        └── claude-watch.ps1 ── identity/termination + platform cmdlets ── Windows state
                └── AppX package-root selector and injectable providers
```

The two entry points own platform command invocation, terminal input, time-zone changes, and termination. Both now reduce platform command output into the same structured network-observation contract before a pure policy evaluator decides whether to use the existing local process-stop path. Bash keeps the contract in `lib/claude-watch-core.sh`; PowerShell exposes equivalent objects and functions in `claude-watch.ps1`. Terminal rendering receives observations and policy output, not raw command success.

## Existing control flow

1. Poll macOS process metadata, collect a fast legacy-VPN observation, and read the current time zone.
2. Admit only individually verified desktop targets; retain plausible but unverifiable identities as non-actionable unknowns.
3. Select a target time zone from the existing VPN/hold state.
4. If a confirmed target is present while the current policy is unsafe, run the bounded, revalidated termination sequence.
5. Render status and wait up to two seconds for a key.

This flow is polling-based. It has no event-driven network invalidation, firewall enforcement, live internet/DNS/public-IP probe, telemetry, persistent state, background service, or live diagnostic worker.

## Network-state contract (Phase 03)

Each observation has seven fields: `kind`, `status`, `source`, `reason-code`, monotonic observation time, validity window, and network generation. Command output and exception text are diagnostic data and are not placed in terminal messages or treated as evidence.

`kind` is one of `vpn`, `internet`, `dns`, `routing`, `protection`, or `quality`. `status` is one of `UNKNOWN`, `CANDIDATE`, `VERIFIED`, `ABSENT`, `ERROR`, `STALE`, or `NOT_IMPLEMENTED`.

- `CANDIDATE` is a positive profile/interface/adapter signal but is never authorization. Phase 04 emits `VERIFIED` only for route/interface/address-correlated evidence.
- `ABSENT` means every attempted source completed and produced no candidate. `ERROR` means required evidence failed; `UNKNOWN` means it was ambiguous, inaccessible, or insufficient. An invalid, expired, future-dated, or generation-mismatched record reduces to `STALE`.
- `routing` is implemented in Phase 04. `internet`, `dns`, `protection`, and `quality` remain `NOT_IMPLEMENTED` with their owning future phase; none are initialized as healthy.

The policy evaluator is deterministic: only a fresh `VERIFIED` VPN observation returns `AllowProcess`; `CANDIDATE`, `ABSENT`, `ERROR`, `UNKNOWN`, `STALE`, and `NOT_IMPLEMENTED` return `StopProcess`. `StopProcess` invokes the existing identity-guarded Claude termination path only. It neither changes routes nor blocks network traffic.

The time-zone transition keeps the existing confirmation/grace behavior, but it consumes only fresh verified route evidence. A candidate is never rendered as a verified VPN, protected network, or network-level block.

## Scheduling and time

Fast legacy VPN collection is synchronous and remains on the safety path. Phase 03 adds a single-flight diagnostic-scheduler state machine for later slow diagnostics: it has explicit interval, timeout, generation, completion, and cancellation rules. No diagnostic worker is started in this phase, so there are no child processes or jobs to clean up; both entry points still cancel scheduler state on normal exit, interruption, and failure.

Windows uses `System.Diagnostics.Stopwatch` elapsed milliseconds for refresh deadlines and observation time. macOS Bash prefers `Time::HiRes` `CLOCK_MONOTONIC` when the system Perl capability is available; its Bash 3.2 fallback is `SECONDS`. Since Bash documents `SECONDS` as system-clock derived, a backwards fallback value becomes `STALE` rather than being accepted. Tests inject numeric times and cover that transition.

## Process safety boundary (Phase 02)

The macOS collector reads `pid`, `ppid`, exact start time, and executable path from `ps`; it never treats process arguments as identity. A confirmed target must be in the verified official `/Applications/Claude.app` bundle. Helper binaries are accepted only from the explicit Electron helper paths and only when their direct parent is the independently confirmed desktop executable. The collector does not recursively trust or terminate descendants.

Termination snapshots the approved records, rechecks each record before each signal, requests `TERM`, then uses `KILL` only after the grace period for the same still-confirmed record. A changed start time, executable, signature state, parent relation, inaccessible record, or PID reuse makes that target non-actionable. There remains a small race between the final shell check and the kernel signal delivery; no claim of process-level or network-level enforcement is made.

On Windows, `Get-AppxPackage` supplies the approved AppX/MSIX install root rather than a guessed directory. A candidate must be the exact root `Claude.exe` for package family `Claude_pzs8sxrjxfjjc`, with readable executable path and creation time. The main window is asked to close before a bounded force attempt; each attempt re-enumerates the approved process and compares PID, creation time, and path. Helpers and generic runtimes are intentionally not targeted until supported identity evidence exists.

## Boundaries and deferred design

Phase 04 replaces the legacy positive decision with evidence-based route validation. macOS combines `scutil --nwi` candidate interfaces, `ifconfig` operational/address state, `netstat -rn` IPv4/IPv6 tables, and read-only `route -n get` destination samples. Windows combines `Get-NetAdapter`, `Get-NetIPInterface`, `Get-NetIPAddress`, and `Get-NetRoute`, correlating `InterfaceIndex` and selecting an unambiguous lowest route-plus-interface metric. Connected profiles and adapter names never verify a route. IPv4 accepts a default or paired OpenVPN split-default routes; IPv6 needs its own default unless explicitly disabled. Route verification does not establish internet health, application traffic traversal, leak absence, or enforcement. Phase 05 owns connectivity diagnostics; Phase 07 owns actual application-level enforcement.

The Finder launcher is outside the monitor trust boundary: it may retrieve Git content before `exec`ing the script. Its update, clone, and deletion paths are not exercised by Phase 01 tests and are reserved for Phase 12 hardening.
