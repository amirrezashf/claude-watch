# Architecture

## Current structure

```
terminal/Finder input
        │
        ├── claude-watch.sh ── platform commands ── macOS state
        │       └── lib/claude-watch-core.sh ── pure parsing, state targets, PID validation
        │
        └── claude-watch.ps1 ── platform cmdlets ── Windows state
                └── pure selectors and injectable providers
```

The two entry points own rendering, polling, input, command invocation, time-zone changes, and termination. Pure parsing and decision helpers are intentionally small and testable with fixture input. The PowerShell providers allow tests to replace CIM, networking, process, stop, and sleep operations. No shared runtime dependency or cross-platform abstraction is introduced.

## Existing control flow

1. Poll process names, VPN evidence, and the current time zone.
2. Select a target time zone from the existing VPN/hold state.
3. If a process is present while the current policy is unsafe, attempt termination.
4. Render status and wait up to two seconds for a key.

This flow is polling-based. It has no event-driven network invalidation, firewall enforcement, live internet probe, telemetry, persistent state, or background service.

## Boundaries and deferred design

The monitor's VPN result is a string/boolean heuristic today. It must not become the policy, diagnostics, and rendering interface for later work. Phase 03 owns a structured network-state boundary; Phase 04 owns evidence-based route/VPN validation; Phase 07 owns actual application-level enforcement. Phase 01 does not alter either platform's safety policy.

The Finder launcher is outside the monitor trust boundary: it may retrieve Git content before `exec`ing the script. Its update, clone, and deletion paths are not exercised by Phase 01 tests and are reserved for Phase 12 hardening.
