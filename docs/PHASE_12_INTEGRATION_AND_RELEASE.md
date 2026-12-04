# Phase 12 — Integration, hardening, and release assessment

Reviewed 2026-12-04 against the current `main` checkout. This record separates
deterministic implementation evidence from live platform and traffic evidence.
It is not a production-readiness claim.

## Confirmed integration fixes

The previous Finder launcher was a confirmed high-risk defect: it selected
fallback directories, deleted a managed directory with `rm -rf`, cloned or
fast-forwarded Git content automatically, then executed it. `Claude Watch.command`
now runs only the adjacent canonical fork after restrictive local validation.
Normal launch is offline. `--update <full-sha>` is separate, rejects dirty or
detached worktrees and unexpected remotes, allows only a pinned fast-forward,
uses a repository-local lock, records `refs/claude-watch/last-known-good`, and
exits before running downloaded code. It intentionally does not claim that a
SHA or HTTPS authenticates source code.

The Compatibility workflow already had least-privilege `contents: read`; its
only third-party action is now pinned to the immutable reviewed
`actions/checkout` v5 commit and disables persisted Git credentials. No secrets,
artifact upload, release upload, privileged component, firewall, network policy,
or telemetry was added.

## Feature traceability

| Approved feature | Implementation and deterministic evidence | macOS evidence | Windows evidence | Release implication |
| --- | --- | --- | --- | --- |
| 02 Process identity and termination | Exact bundle/AppX identity and revalidation; Bash/PowerShell fixtures | Local macOS fixture checks passed historically | NOT RUN by authorized-scope rule | Process identity only; not traffic protection |
| 03 Structured state and freshness | Shared state contract, generations, bounded scheduling, fixtures | Local Bash fixtures passed historically | NOT RUN | No authorization from stale evidence |
| 04 VPN/routing verification | Route/interface/address correlation and fixtures | Local Bash fixtures passed historically | NOT RUN | Route evidence is not leak protection |
| 05 Connectivity diagnostics | Bounded macOS worker and pure classifiers | Local deterministic tests passed; live probes blocked | NOT RUN | No live health claim |
| 06 Enforcement feasibility | ADR and read-only preflight | Observation-only local preflight passed | BLOCKED | No adapter or kill switch |
| 07 Enforcement availability | Explicit `UNAVAILABLE` adapter contract and fixture/preflight checks | Fixtures passed; traffic proof NOT RUN | BLOCKED | Blocks protected-traffic release claim |
| 08 Public IPv4/IPv6 state | In-memory validators and enforcement gate | Fixtures passed; active requests blocked | NOT RUN | No public-IP routing claim |
| 09 DNS and application-flow evidence | Count-only configuration and pure evidence classifiers | Fixtures passed; live flow/DNS proof unavailable | NOT RUN | No DNS-leak or app-attribution claim |
| 10 Lifecycle handling | Generation invalidation, macOS observer, PowerShell subscriptions | Fixture and limited token-delivery checks passed; traffic coverage blocked | NOT RUN | Events are hints, not enforcement |
| 11 Connection quality | Pure ICMP metrics, hysteresis, and capability gate | Fixtures passed; active measurement blocked | NOT RUN | No measured quality or availability claim |

Phase 01 is the deterministic test foundation and is retained in the regression
suite. Phase 12 itself has local launcher-contract evidence only; it does not
close the existing traffic, platform, or distribution gaps.

## Validation boundary and resource baseline

Run only the commands in [TESTING.md](TESTING.md) for this phase. The Phase 12
fixture creates and removes an owned temporary repository; it makes no network
request and starts no monitor. On the reviewed macOS 27.2.1/arm64 host,
`/usr/bin/time -l bash ./tests/bash/test-launcher.sh` took 0.72 real seconds
(0.23 user, 0.32 system) with 9,175,040 bytes maximum resident set size; this
is fixture-only measurement, not a monitor idle/active baseline. A qualified
idle/active CPU, memory, network-request, and
responsiveness baseline is **NOT RUN** because the interactive monitor can
terminate real processes, potentially request a time-zone change, and the
required enforcement adapter is unavailable. No performance claim is made.

Live IPv4/IPv6 TCP/UDP, DNS, existing-flow, disconnect, tunnel replacement,
rapid reconnect, sleep/wake, crash, reboot, partial-installation, and receiver-
side traffic evidence is **BLOCKED** for macOS by the cancelled native adapter
and absent isolated authorized lab. It is **NOT RUN/BLOCKED** for Windows because
Windows execution is explicitly outside the project scope and no WFP adapter or
authorized host is available. Intel macOS has not been tested.

## Release status and recovery

`0.1.0-rc.1` is only a proposed first SemVer prerelease; no version tag,
package, signature, notarization, attestation, or publication was created. The
Phase 12 implementation is committed and published as
`a1f74f920de3f0c1790075e74ba83d15ae54c391`; its GitHub Actions Compatibility
run [47314375398](https://github.com/amirrezashf/claude-watch/actions/runs/47314375398)
completed successfully. That Linux CI evidence does not establish macOS
distribution or traffic protection. See [RELEASE_CANDIDATE.md](RELEASE_CANDIDATE.md)
for the required evidence and reproducible source-artifact procedure.

An explicit launcher update preserves the old revision at
`refs/claude-watch/last-known-good`. To inspect it without changing the current
checkout, use `git worktree add ../claude-watch-recovery
refs/claude-watch/last-known-good`. Any destructive branch rollback must remain
a separately reviewed operator action after confirming a clean worktree.

## Official references

- [Git fast-forward-only merge](https://git-scm.com/docs/git-merge)
- [Git commit-signature verification](https://git-scm.com/docs/git-verify-commit)
- [GitHub Actions secure use and immutable action pins](https://docs.github.com/en/actions/reference/security/secure-use)
- [GitHub artifact attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations)
- [Apple notarization requirements](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [Windows PowerShell support lifecycle](https://learn.microsoft.com/powershell/scripting/install/powershell-support-lifecycle?view=powershell-5.1)
