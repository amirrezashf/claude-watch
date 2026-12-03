# Testing

## Safety contract

All tests must be deterministic and non-destructive. They must not start the interactive loop, identify or terminate a real user process, call `sudo`, invoke `systemsetup`/`Set-TimeZone`, change networking, require a VPN, or run the Finder launcher.

## Test commands

| Platform | Command | Scope | Recorded result |
| --- | --- | --- | --- |
| macOS | `bash -n ./lib/claude-watch-core.sh` | Bash syntax | PASS locally |
| macOS | `bash -n ./claude-watch.sh` | Bash entry-point syntax | PASS locally |
| macOS | `bash ./tests/bash/test-core.sh` | Fixture parsing, identity selection, mocked termination, freshness/generation guards, route-interface correlation, Phase 05 healthy/DNS-only/outage/TLS/proxy/partial classifications, explicit Phase 07 enforcement-unavailable state, and fail-closed policy serialization/lifecycle transitions | PASS locally (Phase 07) |
| macOS | `bash ./tests/bash/test-enforcement-readiness.sh` | Read-only Phase 07 prerequisite preflight and its conservative blocked result | PASS locally (Phase 07) |
| macOS | `bash ./claude-watch.sh --self-test` | Deterministic time-zone, verified-routing policy/scheduler, and enforcement-unavailable logic | PASS locally (Phase 07) |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1` | AppX identity, route/interface/metric fixtures, IPv6-incomplete fail-closed behavior, stale/generation/scheduler transitions, provider failures, mocked graceful/forced termination | NOT RUN — explicitly excluded by the current project scope |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest` | AppX identity, time-zone, and structured-state logic | NOT RUN — explicitly excluded by the current project scope |
| GitHub Actions | Compatibility workflow | Portable Bash regression checks | PASS — [run 47115139524](https://github.com/amirrezashf/claude-watch/actions/runs/47115139524) on `ac09c063c728d6132998d5989085affc489f9577` |
| macOS | Phase 06 read-only capability inspection | OS/architecture, installed command paths, PF permission boundary, system-extension inventory, application-firewall state | PASS as observation only — macOS 27.2.1/arm64; no privilege or configuration was changed |
| macOS | Phase 07 live enforcement test | Per-app/tunnel enforcement, existing flows, crash/recovery | NOT RUN — native delivery is cancelled for the current scope; no adapter or isolated test environment exists |
| Windows | Phase 07 capability and traffic validation | WFP/BFE, privileges, filters, IPv4/IPv6 TCP/UDP, existing flows, recovery | BLOCKED — Windows execution is outside the authorized scope and no native WFP adapter has been validated |

The macOS local evidence is macOS 27.2.1/arm64 with Bash 3.2.57. It is not evidence for Intel macOS or Windows. GitHub-hosted CI runs a newer Bash on Linux and does not replace this macOS Bash 3.2 evidence.

## Fixtures and mocks

- `tests/fixtures/macos/` contains captured-format service, interface, and route text. The Bash suite supplies explicit process-metadata fixtures in memory so it never enumerates or targets a real user process.
- `tests/bash/test-core.sh` sources the monitor in library mode, replaces enumeration, bundle verification, process existence, `kill`, and retry sleeps, and verifies only recorded signals. It covers trusted desktop/helper selection, command-line/interpreter rejection, ambiguous paths, orphan helpers, successful TERM/KILL, PID reuse, access denied, respawn after a force request, partial failure, and enumeration failure.
- `tests/fixtures/windows/fixtures.psd1` supplies AppX package, process, VPN, and adapter data.
- `tests/windows/ClaudeWatch.Tests.ps1` injects package/process providers that return fixtures or throw controlled errors; graceful termination, forced termination, and sleep use in-memory mocks.
- Phase 04 fixture tests use injected numeric times and local command/provider mocks. They cover candidate versus verified semantics, IPv4 default and OpenVPN split-default handling, required IPv6 coverage, physical fallback, multiple-tunnel ambiguity, explicit selection, stale/generation behavior, malformed/provider failure behavior, timeout, cancellation, and duplicate diagnostic scheduling. No test starts a worker, changes a network setting, or performs an internet/DNS/public-IP probe.
- Phase 05 classifier fixtures do not contact public endpoints. Authorized real-network validation was not run: starting the interactive monitor would inspect the current route/VPN and may terminate real Claude processes. ShellCheck and Windows PowerShell were unavailable on the local host; Windows execution also remains outside the project scope.
- Phase 07 fixture coverage verifies only that unavailable enforcement is
  represented explicitly and cannot be mistaken for route verification. It
  does not mock or claim a native adapter, packet blocking, existing-flow
  revocation, policy ownership, rollback, or traffic capture. The Phase 07
  traffic matrix remains in [ADR-006](ADR-006-network-enforcement.md). The
  read-only macOS inspection does not demonstrate that PF, a Network Extension,
  or a VPN protects Claude Watch. Live rule/extension/helper installation and
  packet testing were not run and require a separately authorized isolated
  environment.
- `tools/check-macos-enforcement-readiness.sh` checks only local tool and
  repository prerequisites. Its Bash fixture test never reads Apple account or
  Keychain data and never invokes a Network Extension, firewall, VPN, route,
  process, or privileged operation.

No third-party test framework is a runtime dependency. Pester and PSScriptAnalyzer may be used in a future Windows validation environment; Windows execution and validation remain outside the authorized scope and are not claimed here.

## CI

The single `Compatibility` workflow has explicit `contents: read` permission and a five-minute job limit. It runs syntax, fixtures, and self-test on `ubuntu-latest`. Windows fixture tests remain in the repository but are intentionally not scheduled. The job is regression coverage only; it does not substitute for the recorded local macOS Bash 3.2 validation.
