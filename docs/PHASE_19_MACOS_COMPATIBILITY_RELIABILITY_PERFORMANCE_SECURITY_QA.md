# Phase 19 — macOS compatibility, reliability, performance, and security QA

## Status

**BLOCKED.** This record establishes the release-evidence contract and records
the safe deterministic baseline available on 2026-12-06. It does not replace
real-platform, controlled-network, or independent-review evidence. No
unsupported configuration is promoted to supported status.

## Verified baseline

The following read-only host facts and safe deterministic checks were run from
the repository at `e10e35921b369e686f99ec437f66c85d14c151ff`:

```bash
git rev-parse HEAD
sw_vers
uname -m
sysctl -n hw.model
/bin/bash --version | head -1
clang --version | head -1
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

Results: macOS 27.2.1 (26B131), `arm64`, model `Mac16,8`, `/bin/bash`
3.2.57, and Apple clang 21.0.0. The listed syntax, fixture, preflight,
lifecycle-token, self-test, and documentation checks passed. These commands
did not start the interactive monitor, identify or stop a real Claude process,
change time zone or networking, connect a VPN, send/capture traffic, install a
policy, or create a release artifact. ShellCheck was not installed and was not
substituted by another static-analysis result.

## Compatibility matrix

`PASS` below has only the stated scope. `NOT TESTED` means no execution
evidence exists; it is not an inferred failure or a support claim.

| Configuration | Required coverage | Status | Evidence / limitation |
| --- | --- | --- | --- |
| Apple silicon, macOS 27.2.1 (26B131), Bash 3.2.57 | Safe deterministic source and fixture checks | PARTIALLY VALIDATED | Verified baseline above; no standard-user/admin, locale, Unicode-path, installation, update/removal, VPN, traffic, performance, or soak result. |
| Apple silicon, any other macOS version | Same | NOT TESTED | No compatibility inference from one OS build. |
| Intel macOS: any version/hardware | Safe checks and primary real-lab configuration | NOT TESTED | No Intel host or execution evidence. |
| Standard user and administrator/elevation path | Install, monitor, time-zone, and cleanup paths | NOT TESTED | Safe tests deliberately do not invoke elevation or change time zone. |
| Non-English locales and Unicode/space-containing paths | Launcher, monitor, temporary-file, and documentation paths | NOT TESTED | Existing fixture repository path covers spaces only; locale and Unicode execution were not run. |
| OpenVPN, WireGuard, IKEv2, Tailscale | Full/split tunnel; IPv4-only, IPv6-only, dual stack; Wi-Fi, Ethernet, hotspot; proxy, captive/restricted network, DNS failure | NOT TESTED | No selected provider/configuration is supported for live protection, and no controlled lab run exists. |
| Multiple tunnels, tunnel replacement, reconnect, or route loss | Security-critical protection path | NOT TESTED | Existing route fixtures model conservative selection only; they are not real-network evidence. |
| Product-owned traffic enforcement | Any hardware/network combination | UNSUPPORTED | Phase 17 has no signed/entitled adapter or traffic evidence; runtime remains `UNAVAILABLE`. |

The planned release support set is therefore empty. Before a support statement
is made, choose the exact macOS versions, Intel and Apple-silicon hardware,
VPN/provider types, and network modes from the table, then perform risk-based
pairwise coverage for ordinary combinations and exhaustive coverage for every
security-critical protection path. A provider name, route fixture, or
configuration value must never be used as compatibility evidence.

Intel macOS: NOT TESTED and NOT SUPPORTED for release. This status remains
until a real Intel host completes the required selected compatibility and
primary-configuration evidence.

## Reliability and performance

No 24-hour soak was run. No real-duration monitor/resource data, performance
baseline, or measured budget exists. The primary architecture/configuration is
not yet selected because the enforcement and controlled-network prerequisites
are absent; Intel is also unavailable. Therefore CPU, memory, process/thread,
file-descriptor, temporary-file, subscription, request-rate, responsiveness,
error/recovery, and lifecycle measurements are all `NOT MEASURED`.

The existing deterministic lifecycle check passed only this bounded scope:
compile the unprivileged observer, inject its two fixed event tokens, observe
`network-event` and `resume-detected`, and verify private temporary-directory
cleanup. It is not evidence for real start/stop cycling, reconnect, event
storms, sleep/wake, helper/extension crash/restart, update/withdraw, or
cancellation races.

For an authorized future run, use one run ID per architecture/configuration
and retain redacted metadata under the access-controlled, ignored path
`evidence/phase19/<run-id>/`. Required files are `manifest.md` (hardware,
OS/build, Bash/runtime, account class, locale, VPN/network configuration,
operator authorization, repository SHA, start/end monotonic times),
`resource.csv` (periodic CPU, RSS, process/thread/fd counts, temporary-file
inventory, subscriptions, request/probe count, responsiveness), `events.md`,
`errors.md`, and `cleanup.md`. Do not store packet payloads, credentials,
private addresses, full DNS names, or unrelated process data. A redacted index
and verdict may be committed only after review.

The lab operator must first obtain the Phase 15/17 approvals and then record a
minimum uninterrupted 24-hour soak for each selected primary architecture and
configuration. Exercise start/stop, rapid transitions, reconnect, event
storm, sleep/wake, helper/extension crash/restart, update/withdraw, and
cancellation races. Investigate any regression against measured baselines; do
not weaken enforcement or drop a metric to make a budget pass.

## Security review and test quality

### Source-review observations

The implementation author performed a scoped, non-independent source review
of the Bash launcher, monitor, core model, lifecycle observer, tests, and
workflow. The following safeguards were observed in source and deterministic
fixtures:

| Area | Observation | Result and remaining limit |
| --- | --- | --- |
| Identity validation | macOS target selection restricts path, bundle identifier, Apple-rooted signature, team ID, executable role, parent relation, start time, and revalidation before signalling. | No new defect observed in this review; polling/PID-reuse race remains documented. |
| IPC and parsing | No production IPC exists. Structured model fields and lifecycle tokens are validated; bounded execution passes command arguments without shell interpolation. | Future native IPC/parser requires a separate review and hostile-input tests. |
| Configuration | Environment values are validated at startup; disabled active workers cannot bypass unavailable enforcement. | Configuration is not live traffic evidence. |
| Symlinks and permissions | Finder launcher rejects symlinks, requires user ownership and no group/world write bits, canonical `main`, one canonical origin, and tracked entry points. | Added a regression that rejects a group-writable entry point. |
| Temporary files and cleanup | Lifecycle helper uses `umask 077`, `mktemp -d`, fixed-token output, traps, and exact private-directory cleanup. | Real crash/power-loss cleanup remains untested. |
| Update provenance | Update is explicit, clean-checkout-only, exact full SHA, fetched-origin equality, fast-forward-only, locked, and retains a recovery ref. | An operator-selected SHA is not signing, provenance attestation, or release authentication. |
| Logs and policy ownership | No persistent telemetry/log sink or installed policy exists; Phase 16 models exact ownership only. | No installed-policy cleanup or log-retention result exists. |

No high-risk defect was identified in that limited source review. This is not a
claim that the code is free of vulnerabilities.

Independent external security review: NOT RUN. An independent reviewer must
inspect identity validation, future IPC and parsing, configuration, symlinks,
permissions, temporary files, update provenance, logs, policy ownership, and
cleanup on the final release candidate. Any unresolved high-risk finding blocks
the release.

### Deterministic coverage and CI

The `Compatibility` workflow is configured to execute all portable deterministic Bash
suites: syntax, core fixture, launcher fixture, enforcement-readiness preflight
fixture, Phase 09 lab-readiness fixture, self-test, and documentation check.
The macOS-only lifecycle-observer test remains separately gated: Linux exits
with an explicit skip and cannot provide macOS evidence. Privileged, traffic,
VPN, hardware, Intel, real-lifecycle, and soak work remain separately gated
and must retain the evidence specified above.

No fuzzer, mutation framework, or aggregate coverage metric was added. The
current security-critical implementation is shell code with deterministic
fixtures and no production IPC/native adapter; adding an unmaintained tool
without a real parser/adapter target would not provide useful assurance. Once
a native adapter or IPC surface is approved, add target-specific malformed
message/property testing, mutation of fail-closed policy decisions, and
coverage reporting for that code. Aggregate coverage must not be presented as
proof of enforcement or traffic protection.

## Defects, changes, and release verdict

One deterministic quality gap was fixed: the workflow previously omitted the
safe enforcement-readiness and Phase 09 lab-readiness fixture suites. They are
now included in the CI workflow. A focused launcher test now verifies that a group-writable
tracked entry point is rejected. Documentation checks preserve this phase's
blocked release boundaries.

The macOS release-readiness verdict is **NOT READY**. Blocking items are:

- no product-owned signed/entitled enforcement adapter or Phase 17 traffic
  pass;
- no approved controlled VPN/network lab or supported VPN matrix;
- no 24-hour Apple-silicon or Intel soak, performance baseline, lifecycle
  failure matrix, or installation/update/removal evidence;
- no Intel macOS execution; and
- no independent external security review.

No rollback is needed: this phase installed no policy, altered no network or
system configuration, and started no monitor or VPN.

## Dependencies

- [Phase 15 authorization and readiness](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md)
- [Phase 17 traffic-evidence boundary](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md)
- [Phase 18 observability/lifecycle boundary](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md)
- [Compatibility matrix](COMPATIBILITY.md)
- [Testing policy](TESTING.md)
- [Release gates](RELEASE.md)
