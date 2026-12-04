# Phase 13 — QA, security, and reliability validation

## Scope and verdict

This is an independent, evidence-based review of source revision
`780262f1b14ef011fcb528ef9d7a9907e37e4370` before the Phase 13 local edits.
The tested host was macOS 27.2.1 (build 26B131), Apple Silicon (`arm64`), with
`/bin/bash` 3.2.57 and the Apple system `clang`. The working tree was clean at
baseline. Windows execution and validation are outside the authorized project
scope. Tests did not start the interactive monitor, terminate a real process,
alter networking, invoke the Finder launcher, or contact an external endpoint.

The final local validation exercised the staged implementation subsequently
published as `5556f0d233b7b734ffebaa2d7773919f41341ab9`. Its Linux regression
CI also passed in [Compatibility run 47319134074](https://github.com/amirrezashf/claude-watch/actions/runs/47319134074).
That CI is supplementary; it does not replace the recorded macOS Bash 3.2
evidence or any blocked platform/traffic requirement.

**Overall Phase 13 status: PARTIAL.** **macOS: NOT READY. Windows: NOT READY.**
The safe local test suite passes, but mandatory release evidence listed below
is absent. Fixture, simulation, source review, and CI evidence do not establish
application traffic protection or real-world leak resistance.

## Requirements-to-evidence traceability

| Requirement area | Evidence | Result | Limit |
| --- | --- | --- | --- |
| Process identity and termination | `tests/bash/test-core.sh` mocks process metadata, bundle verification, PID reuse, signals, failure, respawn, and partial termination | PASS | No real process was observed or stopped |
| VPN/routing freshness and lifecycle invalidation | Core fixtures plus `tests/bash/test-phase10-lifecycle-monitor.sh` | PASS | Observer tokens are injected; full network/VPN/power traffic matrix is not run |
| Fail-closed policy and active-probe gates | Core fixtures, including Phase 13 enumeration of every accepted VPN status | PASS | No adapter can report actual enforcement |
| DNS/public-IP/traffic/quality models | Core fixtures and Phase 09 readiness fixture | PASS for deterministic models | Active probes and flow attribution intentionally remain unavailable |
| Launcher/update safety | `tests/bash/test-launcher.sh` | PASS | Temporary Git fixture only; no Finder launch, remote fetch, concurrent update, or recovery on a user checkout |
| Native observer compilation and cleanup | `tests/bash/test-phase10-lifecycle-monitor.sh` | PASS | No real Dynamic Store or power callback is required by the test |
| Enforcement readiness contract | `tests/bash/test-enforcement-readiness.sh` | PASS: conservative blocked result | No Network Extension/WFP adapter, policy, packet capture, or traffic proof |
| Windows PowerShell 5.1 and Windows 10/11 | Not authorized | NOT RUN | Platform release gate remains blocked |
| Leak/fail-closed traffic matrix | No isolated, authorized, adapter-backed lab | BLOCKED | No valid positive/negative controls or receiver-side evidence |
| Stress, 24-hour soak, resources, performance | Not run | NOT RUN | No monitor CPU/memory/request/handle baseline or completed duration evidence |
| Installation, update, rollback, removal | Not run on a release artifact | NOT RUN | No package, signing, notarization, or artifact provenance exists |

## Executed commands and actual results

| Command | Exit | Duration | Result |
| --- | ---: | ---: | --- |
| `bash -n ./lib/claude-watch-core.sh` | 0 | <1 s | PASS |
| `bash -n ./claude-watch.sh` | 0 | <1 s | PASS |
| `bash -n ./lib/claude-watch-launcher.sh` | 0 | <1 s | PASS |
| `bash -n './Claude Watch.command'` | 0 | <1 s | PASS |
| `bash ./tests/bash/test-core.sh` (baseline) | 0 | 1 s | PASS |
| `bash ./tests/bash/test-launcher.sh` | 0 | 1 s | PASS |
| `bash ./tests/bash/test-enforcement-readiness.sh` | 0 | <1 s | PASS |
| `bash ./tests/bash/test-phase09-lab-readiness.sh` | 0 | <1 s | PASS |
| `bash ./tests/bash/test-phase10-lifecycle-monitor.sh` | 0 | 1 s | PASS |
| `bash ./claude-watch.sh --self-test` (baseline) | 0 | <1 s | PASS |
| `bash -n ./claude-watch.sh` after hardening | 0 | <1 s | PASS |
| `bash ./tests/bash/test-core.sh` after hardening | 0 | 2 s | PASS |
| `bash ./claude-watch.sh --self-test` after hardening | 0 | <1 s | PASS |
| `shellcheck …` | — | — | NOT RUN — binary unavailable on the host |

The lifecycle C source is also compiled and run by the passed lifecycle
observer fixture. A separate `clang -fsyntax-only` invocation with framework
linker flags was not a code failure: `clang` correctly rejects linker-only
framework arguments in syntax-only mode under `-Werror`; the final linked
fixture is the relevant validation.

## Test quality and remediation

The audit confirmed one medium-severity reliability defect in
`claude_watch_network_policy_evaluate`: the generic observation contract
accepts `UNAVAILABLE` and `ENFORCED`, but when either appeared as a VPN status
the policy produced no decision. Existing collectors do not normally emit
those states for VPN, so no live impact was observed; nevertheless a future or
faulting producer could leave the caller with an empty policy result. The
smallest correct fix maps both to the existing fail-closed
`stop-process|legacy-vpn-unknown` outcome. The added exhaustive status
invariant reproduces the prior failure and passes with the fix.

A controlled literal-input experiment also confirmed that the former `eval`
in the private process-record accumulator did not reparse record content in
its current call pattern. It was nevertheless unnecessary maintenance and
command-injection risk. The code now permits only the six private accumulators
and uses Bash 3.2-compatible indirect expansion and `printf -v`; a regression
test proves adversarial-looking record text stays literal and unexpected
variable names are rejected.

The added deterministic invariant checks every accepted VPN status and proves
that only fresh `VERIFIED` can produce `allow-process`. Existing fixtures cover
malformed output, provider failure, generation mismatch, stale observations,
timeouts, cancellation, event coalescing, partial process failure, and PID
reuse. There is no coverage tool, mutation tool, property-testing framework,
or fuzzer installed; aggregate statement/branch coverage was therefore not
measured. The deterministic invariant enumeration is not a substitute for
those tools or for a real traffic lab.

## Security, compatibility, and release blockers

| Configuration | Classification | Basis |
| --- | --- | --- |
| macOS 27.2.1 / Apple Silicon / Bash 3.2.57 | PARTIALLY VALIDATED | Safe deterministic local checks passed; no enforcement, traffic, soak, installation, or performance proof |
| macOS Intel | NOT TESTED | No host evidence |
| Windows 10 / PowerShell 5.1 | NOT TESTED | Explicitly outside authorization |
| Windows 11 / PowerShell 5.1 | NOT TESTED | Explicitly outside authorization |
| PowerShell 7 | NOT TESTED | Supplementary runtime, no authorized execution |
| OpenVPN, WireGuard, IKEv2, Tailscale, multiple VPNs, captive/proxy, IPv4-only, IPv6-only, dual-stack | NOT TESTED for live traffic protection | No product-owned enforcement adapter or controlled lab |

`protection = UNAVAILABLE` remains truthful. The project does not currently
claim a kill switch, DNS leak detection, application traffic verification, or
public-IP/quality probing. No packet capture, positive control, physical/tunnel
interface comparison, or receiver-side evidence was produced by this phase;
therefore no leak-free claim is permitted.

The release-blocking next prerequisites are: an approved product-owned native
enforcement adapter; an isolated, reversible, authorized traffic lab with
owned applications and destinations; full IPv4/IPv6 TCP/UDP/QUIC, DNS, proxy,
existing-flow, crash, and recovery evidence; completed 24-hour primary-platform
soaks; measured monitor resource/performance budgets; clean installation,
offline/update/rollback/removal tests; Intel macOS coverage; and explicit
Windows authorization with PowerShell 5.1 and WFP validation. Until those
exist, the project is suitable only for continued development, not release.
