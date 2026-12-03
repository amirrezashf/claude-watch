# Testing

## Safety contract

All tests must be deterministic and non-destructive. They must not start the interactive loop, identify or terminate a real user process, call `sudo`, invoke `systemsetup`/`Set-TimeZone`, change networking, require a VPN, or run the Finder launcher.

## Test commands

| Platform | Command | Scope | Phase 01 result |
| --- | --- | --- | --- |
| macOS | `bash -n ./lib/claude-watch-core.sh` | Bash syntax | PASS locally |
| macOS | `bash -n ./claude-watch.sh` | Bash entry-point syntax | PASS locally |
| macOS | `bash ./tests/bash/test-core.sh` | Fixture parsing, malformed/unavailable output, decisions, mocked termination | PASS locally |
| macOS | `bash ./claude-watch.sh --self-test` | Existing deterministic state logic | PASS locally |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1` | Fixture process/VPN states, provider failures, mocked termination | NOT RUN — explicitly outside the current project scope |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest` | Existing deterministic state logic | NOT RUN — explicitly outside the current project scope |
| GitHub Actions | Compatibility workflow | Portable Bash regression checks | PASS — [run 47115139524](https://github.com/amirrezashf/claude-watch/actions/runs/47115139524) on `ac09c063c728d6132998d5989085affc489f9577` |

The macOS local evidence is macOS 27.2.1/arm64 with Bash 3.2.57. It is not evidence for Intel macOS or Windows. GitHub-hosted CI runs a newer Bash on Linux and does not replace this macOS Bash 3.2 evidence.

## Fixtures and mocks

- `tests/fixtures/macos/` contains captured-format process, service, interface, and route text. Empty and malformed inputs stand in for unavailable commands.
- `tests/bash/test-core.sh` replaces `kill` inside the test process and verifies only recorded signals.
- `tests/fixtures/windows/fixtures.psd1` supplies process, VPN, and adapter data.
- `tests/windows/ClaudeWatch.Tests.ps1` injects providers that return fixtures or throw controlled errors; termination and sleep use in-memory mocks.

No third-party test framework is a runtime dependency. Pester and PSScriptAnalyzer may be used in a future Windows validation environment, but Phase 01 does not claim their execution.

## CI

The single `Compatibility` workflow has explicit `contents: read` permission and a five-minute job limit. It runs syntax, fixtures, and self-test on `ubuntu-latest`. Windows fixture tests remain in the repository but are intentionally not scheduled. The job is regression coverage only; it does not substitute for the recorded local macOS Bash 3.2 validation.
