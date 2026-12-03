# Testing

## Safety contract

All tests must be deterministic and non-destructive. They must not start the interactive loop, identify or terminate a real user process, call `sudo`, invoke `systemsetup`/`Set-TimeZone`, change networking, require a VPN, or run the Finder launcher.

## Test commands

| Platform | Command | Scope | Phase 02 result |
| --- | --- | --- | --- |
| macOS | `bash -n ./lib/claude-watch-core.sh` | Bash syntax | PASS locally |
| macOS | `bash -n ./claude-watch.sh` | Bash entry-point syntax | PASS locally |
| macOS | `bash ./tests/bash/test-core.sh` | Fixture parsing, identity selection, PID-reuse handling, mocked termination, structured network states, stale/generation rejection, legacy collection failures, and single-flight scheduler transitions | PASS locally (Phase 03) |
| macOS | `bash ./claude-watch.sh --self-test` | Deterministic time-zone and structured-state/scheduler logic | PASS locally (Phase 03) |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1` | AppX identity, legacy VPN observation/state policy, stale/generation/scheduler transitions, provider failures, mocked graceful/forced termination | NOT RUN — explicitly excluded by the current project scope |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest` | AppX identity, time-zone, and structured-state logic | NOT RUN — explicitly excluded by the current project scope |
| GitHub Actions | Compatibility workflow | Portable Bash regression checks | PASS — [run 47115139524](https://github.com/amirrezashf/claude-watch/actions/runs/47115139524) on `ac09c063c728d6132998d5989085affc489f9577` |

The macOS local evidence is macOS 27.2.1/arm64 with Bash 3.2.57. It is not evidence for Intel macOS or Windows. GitHub-hosted CI runs a newer Bash on Linux and does not replace this macOS Bash 3.2 evidence.

## Fixtures and mocks

- `tests/fixtures/macos/` contains captured-format service, interface, and route text. The Bash suite supplies explicit process-metadata fixtures in memory so it never enumerates or targets a real user process.
- `tests/bash/test-core.sh` sources the monitor in library mode, replaces enumeration, bundle verification, process existence, `kill`, and retry sleeps, and verifies only recorded signals. It covers trusted desktop/helper selection, command-line/interpreter rejection, ambiguous paths, orphan helpers, successful TERM/KILL, PID reuse, access denied, respawn after a force request, partial failure, and enumeration failure.
- `tests/fixtures/windows/fixtures.psd1` supplies AppX package, process, VPN, and adapter data.
- `tests/windows/ClaudeWatch.Tests.ps1` injects package/process providers that return fixtures or throw controlled errors; graceful termination, forced termination, and sleep use in-memory mocks.
- Phase 03 observations use injected numeric times. Tests cover candidate versus verified semantics, unknown/error/stale handling, expired and backwards fallback clocks, generation invalidation, malformed Windows provider output, timeout, cancellation, and duplicate diagnostic scheduling. No test starts a worker, changes a network setting, or performs an internet/DNS/public-IP probe.

No third-party test framework is a runtime dependency. Pester and PSScriptAnalyzer may be used in a future Windows validation environment; Windows execution and validation remain outside the authorized scope and are not claimed here.

## CI

The single `Compatibility` workflow has explicit `contents: read` permission and a five-minute job limit. It runs syntax, fixtures, and self-test on `ubuntu-latest`. Windows fixture tests remain in the repository but are intentionally not scheduled. The job is regression coverage only; it does not substitute for the recorded local macOS Bash 3.2 validation.
