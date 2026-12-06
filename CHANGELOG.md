# Changelog

## Unreleased — Phase 21 (final macOS release gate: NOT READY)

- Independently audited the exact published `main` candidate, its portable CI
  run, remotes, tags, releases, documentation, phase evidence, security-alert
  metadata, artifact inventory, and publication authority. The macOS verdict
  remains fail-closed `NOT READY`; no tag, release, artifact, or publication
  action was performed.
- Added a complete release-claim traceability matrix with a reproducible
  evidence boundary, specific remediation owners/phases, compatibility limits,
  branch-governance finding, and post-approval publication/rollback boundary.
- Extended documentation regression checks so a clean candidate or passing
  portable suite cannot be represented as publication authorization or macOS
  release readiness.

## Unreleased — Phase 20 (macOS distribution evidence blocked)

- Added an auditable distribution preflight that records the inspected source,
  release/version/channel state, macOS toolchain, signing/notarization absence,
  native-artifact inventory, prerequisite matrix, and explicit `NOT READY`
  verdict. No artifact, signing, notarization, installer, release, update, or
  removal action was performed.
- Defined the post-approval reproducible artifact/provenance procedure and the
  isolated-account clean-install, offline, update, rollback/recovery, and
  removal/non-interference matrix. Source-checkout fixtures are explicitly not
  counted as artifact validation.
- Extended documentation regression checks and active release/testing guidance
  so missing Phase 20 distribution evidence cannot be represented as release
  readiness.

## Unreleased — Phase 19 (macOS release evidence blocked)

- Added the exact macOS Apple-silicon safe-check baseline, a compatibility and
  evidence matrix, resource/soak evidence contract, security-review scope, and
  an explicit `NOT READY` macOS release verdict. Intel, VPN/network, traffic,
  performance, 24-hour soak, and independent-review requirements remain
  blocked rather than inferred.
- Added the safe enforcement-readiness and Phase 09 lab-readiness fixture
  suites to the portable Compatibility workflow.
- Added a launcher regression for rejection of a group-writable tracked entry
  point and a documentation safeguard for Phase 19 release boundaries.

## Unreleased — Phase 18 (active observability blocked)

- Recorded the per-capability Phase 18 acceptance contract for connectivity,
  public-IP, DNS/application-flow, lifecycle, and quality work, including
  data minimization, evidence, bounds, failure, cancellation, rollback, and
  resource-measurement requirements.
- Preserved all active-worker gates: Phase 17 has no relevant traffic-evidence
  PASS, so no worker was enabled and no DNS/HTTP/ICMP traffic, capture, or
  lifecycle transition was generated.
- Extended documentation regression checks to preserve the Phase 17
  prerequisite and no-active-worker boundary.

## Unreleased — Phase 17 (controlled macOS traffic evidence blocked)

- Recorded the mandatory traffic-enforcement matrix as `BLOCKED` with no
  inferred pass rows: no signed/entitled adapter, authorized isolated lab,
  owned fixture/endpoints, policy receipt, capture, receiver evidence, or
  cleanup receipt exists.
- Ran only read-only repository, host, enforcement-readiness, and lab-readiness
  checks. No traffic was transmitted, captured, resolved, received, or
  attributed; no policy, VPN, firewall, extension, consent, or configuration
  changed.
- Added a documentation regression safeguard for the no-supported-configuration
  boundary. The runtime remains `UNAVAILABLE`; no traffic-protection or
  leak-prevention claim is supported.

## Unreleased — Phase 15 (macOS readiness planning; implementation blocked)

- Added an auditable macOS authorization gate matrix, conditional
  content-filter System Extension assessment, restrictive future adapter/IPC
  contract, consent/privacy/signing requirements, acceptance evidence matrix,
  and reversible isolated-lab/rollback design.
- Reproduced the read-only enforcement preflight: full Xcode, a native provider
  target, and a production content-filter entitlement manifest are missing.
  Product approval, Apple capability/profile evidence, reviewed deployment,
  and an authorized laboratory are also absent.
- Made no executable, entitlement, signing, privilege, network-policy,
  firewall/PF, VPN, capture, or production-session change. No production
  architecture is selected because selected-tunnel binding and existing-flow
  behavior are unproven; `UNAVAILABLE` remains the only truthful runtime state.
- Extended the dependency-free documentation check so CI preserves the Phase 15
  authorization record, gate matrix, and blocked implementation/runtime status.

## Unreleased — Phase 14 (documentation and synchronization)

- Added a practical bilingual user guide that explains the mental model,
  safe daily use, status messages, explicit limits, configuration choices,
  deterministic validation, recovery, and stop conditions without adding new
  product behavior.
- Consolidated the main README into one bilingual file and removed the
  duplicate standalone Persian README. Active guidance now keeps paired English
  and Persian sections in the same Markdown file; historical phase reports
  remain preserved as evidence records.
- Added synchronized English and Persian README documentation, engineering
  guides for configuration, installation, compatibility, troubleshooting,
  release preparation, and upstream synchronization, plus a contribution
  workflow and concise repository-agent references.
- Added a dependency-free documentation check to the Compatibility workflow
  and a `.gitignore` for local credentials, network captures, logs, generated
  files, and common editor artifacts.
- Verified the configured fork/upstream relationship after fetch: the fork was
  27 commits ahead and 0 behind `upstream/main`, so no upstream change was
  imported, rejected, or deferred at this revision.
- Kept `0.1.0-rc.1` proposal-only and stable release status blocked. No tag,
  release, package, signing, notarization, or provenance claim was created.

## Unreleased — Phase 13 (partial, release blocked)

- Independently reran the safe macOS Bash syntax, fixture, lifecycle-observer,
  enforcement-readiness, Phase 09 lab-readiness, launcher-contract, and
  self-test checks on macOS 27.2.1/arm64 with Bash 3.2.57.
- Replaced an unnecessary `eval` used solely to append private process-record
  accumulators with Bash 3.2-compatible indirect expansion and `printf -v`.
  Added literal-metadata and accumulator-name regression coverage, plus an
  exhaustive fail-closed VPN-policy invariant over every accepted observation
  status.
- Fixed a confirmed fail-closed policy gap: valid `UNAVAILABLE` and `ENFORCED`
  statuses in a VPN observation now explicitly return a stop decision instead
  of producing no policy result. The new invariant test reproduces both cases.
- Added the evidence-based Phase 13 QA report. The overall result remains
  partial and every platform remains NOT READY: no product-owned enforcement
  adapter, authorized traffic lab, required 24-hour soak, installation/update
  recovery run, monitor performance baseline, Intel macOS run, or authorized
  Windows validation exists.

## Unreleased — Phase 12 (partial, release blocked)

- Removed Finder-launcher automatic cloning, pulling, `rm -rf`, permission
  rewriting, fallback repository discovery, and automatic execution after an
  update. Normal launch now validates the canonical fork, `main`, user
  ownership, restrictive permissions, tracked entry points, and symlink safety
  without network access.
- Added a separately invoked pinned fast-forward update that requires a clean
  checkout, a full operator-supplied commit SHA equal to fetched `origin/main`,
  an update lock, and a last-known-good Git ref; it exits before execution.
- Added deterministic launcher contract tests and immutable pinning for the
  GitHub Actions checkout action. There is still no signed release, provenance
  attestation, package, notarization, Windows execution, or traffic-level
  enforcement evidence. This change does not make a release ready.

## Unreleased — Phase 11 (partial, active measurement blocked)

- Added cross-platform deterministic ICMP-quality models scoped by numeric destination, IP family, method, and network generation. They calculate median successful RTT, uninterrupted-success delay variation, packet loss, sample/error/cancellation counts, stability, and conservative GOOD/FAIR/POOR/UNKNOWN classification with hysteresis.
- Added bounded validated configuration, concise terminal capability status, lifecycle-generation invalidation, and fixture coverage for threshold boundaries, total/zero loss, intermittent replies, local errors, cancellation, malformed input, insufficient evidence, and the mandatory enforcement gate.
- No ICMP echo, DNS resolution, worker, network configuration change, privilege request, telemetry, persistent history, or process-policy change was added. Current active measurement remains `UNAVAILABLE` until a product-owned adapter truthfully reports `ENFORCED`; Windows execution remains NOT RUN in the authorized scope.

## Unreleased — Phase 10 (partial, lifecycle traffic coverage unavailable)

- Added normalized lifecycle generations, event-storm coalescing, immediate invalidation of affected observations, stale-result rejection, bounded diagnostic cancellation, concise terminal status, and deterministic Bash and Windows fixture coverage.
- Added a locally compiled, unprivileged macOS `SystemConfiguration` Dynamic Store and IOKit sleep/wake observer with private token-only event file, worker cleanup, resume/clock-discontinuity invalidation, and bounded refresh reconciliation. Added Windows PowerShell 5.1 address/availability/power event subscriptions with queue draining and `finally` cleanup.
- Authorized macOS validation confirmed token delivery for one Wi-Fi off/on cycle and one short `pmset sleepnow` wake cycle. It did not change routes, DNS, VPN, firewall, WFP, System Extension, process identity, terminal controls, or enforcement availability. Packet capture, traffic coverage, Windows execution, and application-level protection remain unproven.

## Unreleased — Phase 09 (partial, traffic-level verification unavailable)

- Added read-only, count-only DNS configuration observations and independent
  deterministic models for DNS leak evidence and application traffic-path
  evidence on macOS and Windows. Configuration, DNS health, leak evidence,
  traffic-path evidence, routing, public IP, and enforcement remain separate.
- Added fixtures for scoped configuration, IPv4/IPv6 counters, local stubs,
  approved split-DNS exceptions, confirmed unauthorized egress, ambiguous
  delegation, unavailable visibility, and the strict Phase 07 probe gate.
- Added an opt-in, read-only isolated-lab preflight with deterministic tests.
  It requires explicit operator attestation, distinct named interfaces, and
  owned test endpoint labels, but never captures, resolves, transmits, starts
  a container, or changes networking.
- Did not capture traffic, resolve a test name, contact a DNS/HTTP endpoint,
  install a component/rule, inspect TLS, persist sensitive metadata, or claim
  an absence of leaks or verified application traversal. Live flow-level
  verification is explicitly `UNAVAILABLE` pending a separately authorized,
  validated observer and traffic-level evidence.

## Unreleased — Phase 08 (partial, active monitoring blocked)

- Added separate in-memory IPv4/IPv6 observation contracts, public-address
  validation, baseline/change deduplication, stale-cache labelling, endpoint
  disagreement handling, bounded safe HTTPS endpoint configuration, and
  concise terminal status on macOS and Windows.
- Added deterministic Bash and Windows fixture coverage for family validation,
  baseline/change behavior, disagreement, stale state, configuration, and the
  mandatory verified-route plus `ENFORCED` adapter dispatch gate.
- Did not send a public-IP request, change a route/DNS/proxy/firewall setting,
  persist/log an address, or claim a VPN/application-traffic/leak result.
  Active probing remains unavailable until a separately validated native
  enforcement adapter and platform traffic proof exist.

## Unreleased — Phase 07 (blocked enforcement implementation)

- Recorded the owner decision to cancel native macOS delivery for the current
  scope. No entitlement, signing, System Extension, prototype, live policy, or
  packet-capture enforcement test will be pursued unless that scope is reopened.
- Added deterministic, Bash 3.2-compatible policy serialization and adapter
  lifecycle modeling. It rejects incomplete identity, tunnel, IPv4/IPv6,
  TCP/UDP, delegation, nonce, revision, and generation evidence; it is not a
  native adapter and cannot install or report real enforcement.
- Added a read-only macOS enforcement preflight, deterministic fixture test,
  entitlement example, and readiness record. The preflight can identify missing
  local prerequisites but never reports traffic enforcement as ready.
- Added the `UNAVAILABLE` protection observation and terminal rendering so
  route verification and process termination cannot be mistaken for an
  application-level kill switch. macOS reports the missing product-owned
  Network Extension adapter; Windows reports the missing validated WFP adapter.
- Added deterministic Bash and retained PowerShell fixture/self-test coverage
  for the explicit unavailable state. No firewall, PF, Network Extension, WFP
  policy, privileged service, driver, or network configuration is touched.
- Recorded macOS and Windows traffic-level validation as BLOCKED rather than
  claiming enforcement from mocks, route inspection, or adapter design.

## Unreleased — Phase 06 (feasibility and design only)

- Added ADR-006 with an explicit network-enforcement threat model, lifecycle
  contract, platform comparison, failure/recovery design, and reproducible
  Phase 07 traffic matrix.
- Rejected macOS PF, vendor-owned VPN enforcement, and high-level Windows
  Firewall scripting as the project's application-level mechanism. macOS is
  blocked pending a product-owned Network Extension entitlement/deployment and
  isolated proof; Windows WFP remains a conditional candidate pending an
  authorized Windows validation host.
- Performed only read-only macOS capability inspection. No firewall rule,
  helper, driver, system extension, VPN setting, route, or persistent service
  was installed, and `protection` remains `NOT_IMPLEMENTED`.

## Unreleased — Phase 05 (partial platform coverage)

- Added macOS route-gated, bounded connectivity diagnostics with system-DNS, TCP/443, TLS-verified HTTPS, strict expected response codes, single-flight scheduling, cancellation, and generation/routing result rejection.
- Added conservative classification for unavailable internet, DNS-only failure, endpoint-specific/partial connectivity, TLS failure, proxy interference, and ambiguous evidence. Diagnostics do not modify the existing process policy or claim network enforcement.

## Phase 04

- Replaced the positive legacy VPN policy with route/interface/address-correlated `VERIFIED` evidence; profiles, interface names, adapters, and incomplete routes remain fail-closed candidates.
- Added independent IPv4 default/split-default and IPv6 default-route analysis, explicit multiple-tunnel selection, macOS destination route lookups, Windows interface-index/metric evaluation, and deterministic fixtures for verified, ambiguous, and incomplete coverage.
- Documented the strict boundaries: route evidence does not prove internet health, application traffic, leaks, public IP, or a kill switch. Windows implementation fixtures remain NOT RUN in the current authorized scope.

## Phase 03

- Replaced collapsed VPN status consumption with a cross-platform structured observation contract for VPN, internet, DNS, routing, protection, and quality. Each observation carries status, source, reason code, elapsed observation time, freshness, and generation.
- Reclassified interface/profile/route detection as a legacy `CANDIDATE`, not verified tunnel connectivity. Unknown, stale, absent, and failed evidence preserve the identity-guarded Claude process-stop policy without claiming network blocking or protection.
- Added deterministic freshness, generation-invalidation, backwards-clock, timeout, cancellation, and single-flight scheduling tests. Phase 03 creates no network probes or diagnostic workers.
- Switched Windows monitor refresh deadlines from wall-clock `Get-Date` to `Stopwatch` elapsed time; macOS prefers `CLOCK_MONOTONIC` where available and rejects backwards fallback observations as stale.
- Updated architecture, security, development, testing, roadmap, and README documentation with state semantics and actual platform coverage.

## Phase 02

- Replaced macOS name-prefix matching with explicit executable paths, verified official bundle metadata/signature, exact start-time records, and direct verified-parent checks for observed Claude Electron helpers.
- Added a shared manual/automatic bounded termination path with identity rechecks before `TERM` and `KILL`, PID-reuse/identity-change skips, and truthful result counters.
- Extended deterministic Bash coverage with mocked process metadata, verification, process existence, signals, and waits. No real application is enumerated or terminated by the tests.
- Replaced Windows name-prefix authorization with an AppX/MSIX package-root, creation-time, and exact executable-path check; added revalidated graceful/forced stop handling and deterministic Windows fixtures.
- Documented supported identities, unsupported variants, permissions, residual races, and the explicitly NOT RUN Windows validation status.

## Phase 01 baseline

- Audited fork revision `70b75fce94bd1f3523403db020820510e54b597e` against upstream revision `c2e587e4d61a62b835640058f15cb2b1d7b5707f`.
- Added Bash 3.2-compatible pure parsing/decision helpers and fixture tests; extracted PowerShell pure selection logic and injectable providers for deterministic tests.
- Added non-destructive Bash and Windows PowerShell fixture tests and targeted GitHub Actions checks.
- Corrected README claims and added architecture, development, testing, roadmap, and security documentation.
- No firewall enforcement, network probing, telemetry, automatic time-zone switching changes, or launcher-update changes were introduced.
