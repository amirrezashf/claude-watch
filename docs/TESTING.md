# Testing

## Safety contract

All tests must be deterministic and non-destructive. They must not start the interactive loop, identify or terminate a real user process, call `sudo`, invoke `systemsetup`/`Set-TimeZone`, change networking, require a VPN, or run the Finder launcher.

## Test commands

| Platform | Command | Scope | Recorded result |
| --- | --- | --- | --- |
| macOS arm64 | Phase 13 safe local validation (see [report](PHASE_13_QA_SECURITY_RELIABILITY.md)) | Syntax, deterministic fixtures, lifecycle observer, launcher contract, readiness preflights, and self-test; final validated contents published as `5556f0d233b7b734ffebaa2d7773919f41341ab9` | PASS on macOS 27.2.1/arm64 with Bash 3.2.57; [Compatibility run 47319134074](https://github.com/amirrezashf/claude-watch/actions/runs/47319134074) also passed; this is not traffic, soak, installation, performance, Intel, or Windows evidence |
| macOS arm64 | Phase 19 safe local validation (see [record](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md)) | Syntax, core/launcher fixtures, readiness-preflight fixtures, lifecycle token/cleanup fixture, self-test, and documentation check | PASS on macOS 27.2.1/arm64 with Bash 3.2.57 at `e10e35921b369e686f99ec437f66c85d14c151ff`; no monitor, VPN, traffic, performance, soak, Intel, installation, or independent-review evidence |
| macOS | `bash -n ./lib/claude-watch-core.sh` | Bash syntax | PASS locally |
| macOS | `bash -n ./claude-watch.sh` | Bash entry-point syntax | PASS locally |
| macOS | `bash -n ./lib/claude-watch-launcher.sh && bash ./tests/bash/test-launcher.sh` | Phase 12 launcher contract: canonical remote, `main`, tracked entry points, ownership/restrictive permissions, dirty-worktree preservation, detached-HEAD and unexpected-origin rejection, SHA format, symlink rejection, update lock, exact revision match, fast-forward, recovery ref, and lock cleanup | PASS locally; no launcher, network fetch, or monitor execution |
| macOS | `bash ./tests/bash/test-core.sh` | Fixture parsing, identity selection, mocked termination, freshness/generation guards, route-interface correlation, Phase 05 classifications, explicit Phase 07 enforcement-unavailable state, Phase 08 IPv4/IPv6 validation, Phase 09 DNS evidence models, Phase 10 lifecycle transitions, Phase 11 quality calculations/gate, and the Phase 16 adapter reference model | PASS locally; no ICMP/DNS traffic |
| macOS | `bash ./tests/bash/test-enforcement-readiness.sh` | Read-only Phase 07 prerequisite preflight and its conservative blocked result | PASS locally (Phase 07) |
| macOS | `bash ./tests/bash/test-phase09-lab-readiness.sh` | Phase 09 isolated-lab preflight fixture; explicit operator attestation, distinct interfaces, owned endpoint labels, and no-capture boundary | PASS locally (Phase 09) |
| macOS | `bash ./claude-watch.sh --self-test` | Deterministic time-zone, verified-routing policy/scheduler, and enforcement-unavailable logic | PASS locally (Phase 07) |
| macOS / Linux CI | `bash ./tools/check-documentation.sh` | Required documentation presence, paired English/Persian sections in active guides, contribution maintenance rule, local Markdown-file links, and the Phase 15/17/18/19/20 authorization, traffic-evidence, soak, Intel, independent-review, and distribution safeguards | PASS locally; this checks documentation boundaries only, not traffic; CI required after merge candidate push |
| macOS | `bash ./tests/bash/test-phase10-lifecycle-monitor.sh` | Compiles the unprivileged Phase 10 Dynamic Store/IOKit observer, verifies it remains alive, injects fixed network and resume tokens into its private event file, and verifies cleanup | PASS locally (Phase 10); does not generate a Dynamic Store/network or power callback |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1` | AppX identity, route/interface/metric fixtures, Phase 08 public-IP pure state/gate fixtures, Phase 09 flow models, Phase 10 lifecycle, and Phase 11 pure quality calculations/gate | NOT RUN — explicitly excluded by the current project scope |
| Windows | `powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest` | AppX identity, time-zone, and structured-state logic | NOT RUN — explicitly excluded by the current project scope |
| GitHub Actions | Compatibility workflow | Portable Bash regression checks | PASS — [run 47115139524](https://github.com/amirrezashf/claude-watch/actions/runs/47115139524) on `ac09c063c728d6132998d5989085affc489f9577` |
| macOS | Phase 06 read-only capability inspection | OS/architecture, installed command paths, PF permission boundary, system-extension inventory, application-firewall state | PASS as observation only — macOS 27.2.1/arm64; no privilege or configuration was changed |
| macOS | Phase 07 live enforcement test | Per-app/tunnel enforcement, existing flows, crash/recovery | NOT RUN — native delivery is cancelled for the current scope; no adapter or isolated test environment exists |
| macOS | Phase 17 controlled traffic-enforcement matrix | IPv4/IPv6 TCP/UDP/QUIC, DNS/proxy/delegation, lifecycle/failure, existing-flow, and non-interference evidence | BLOCKED — no signed adapter, entitlement, approved isolated lab, owned fixture/endpoints, policy receipt, or capture/receiver evidence; see [Phase 17](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md) |
| macOS | Phase 18 active-observability and lifecycle live matrix | Route refusal/dispatch, public-IP, DNS/application-flow, lifecycle transitions, ICMP quality, cancellation, resource limits, and cleanup | BLOCKED — Phase 17 has no relevant PASS; no worker was enabled and no live traffic/capture was performed; see [Phase 18](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md) |
| macOS | Phase 19 compatibility, reliability, performance, and security matrix | Intel/Apple-silicon, user class, locale/Unicode path, VPN/network pairwise cases, 24-hour soak, budgets, lifecycle/failure matrix, and independent review | BLOCKED — only a safe Apple-silicon deterministic baseline exists; see [Phase 19](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md) |
| macOS | Phase 20 distribution, installation, update, recovery, and removal matrix | Signed/notarized artifact provenance, isolated-account clean install, offline operation, update/rollback/recovery, and removal/non-interference | BLOCKED — no approved channel/version, signed artifact, notarization, or artifact validation exists; see [Phase 20](PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md) |
| Windows | Phase 07 capability and traffic validation | WFP/BFE, privileges, filters, IPv4/IPv6 TCP/UDP, existing flows, recovery | BLOCKED — Windows execution is outside the authorized scope and no native WFP adapter has been validated |

The macOS local evidence is macOS 27.2.1/arm64 with Bash 3.2.57. It is not evidence for Intel macOS or Windows. GitHub-hosted CI runs a newer Bash on Linux and does not replace this macOS Bash 3.2 evidence.

## Fixtures and mocks

- `tests/fixtures/macos/` contains captured-format service, interface, and route text. The Bash suite supplies explicit process-metadata fixtures in memory so it never enumerates or targets a real user process.
- `tests/bash/test-core.sh` sources the monitor in library mode, replaces enumeration, bundle verification, process existence, `kill`, and retry sleeps, and verifies only recorded signals. It covers trusted desktop/helper selection, command-line/interpreter rejection, ambiguous paths, orphan helpers, successful TERM/KILL, PID reuse, access denied, respawn after a force request, partial failure, and enumeration failure.
- Phase 13 adds a literal process-record accumulator regression and an exhaustive deterministic policy invariant: among every accepted VPN observation status, only a fresh `VERIFIED` record can return `allow-process`. These are unit-level checks and do not prove traffic enforcement or live process behavior.
- `tests/fixtures/windows/fixtures.psd1` supplies AppX package, process, VPN, and adapter data.
- `tests/windows/ClaudeWatch.Tests.ps1` injects package/process providers that return fixtures or throw controlled errors; graceful termination, forced termination, and sleep use in-memory mocks.
- Phase 04 fixture tests use injected numeric times and local command/provider mocks. They cover candidate versus verified semantics, IPv4 default and OpenVPN split-default handling, required IPv6 coverage, physical fallback, multiple-tunnel ambiguity, explicit selection, stale/generation behavior, malformed/provider failure behavior, timeout, cancellation, and duplicate diagnostic scheduling. No test starts a worker, changes a network setting, or performs an internet/DNS/public-IP probe.
- Phase 05 classifier fixtures do not contact public endpoints. Phase 08 fixtures use only injected strings and observations: they validate public IPv4/IPv6 versus private/reserved/mismatched values, baseline/change deduplication, disagreement, stale cache labelling, and the requirement for fresh verified VPN/routing plus `ENFORCED` protection before dispatch. They do not resolve DNS, call HTTP, follow redirects, parse `Retry-After`, use a proxy, alter a firewall, or capture packets. Authorized real-network validation was not run: the active probe is intentionally blocked by missing enforcement, and starting the interactive monitor would inspect the current route/VPN and may terminate real Claude processes. ShellCheck and Windows PowerShell were unavailable on the local host; Windows execution also remains outside the project scope.
- Phase 09 Bash fixtures parse representative `scutil --dns` format into counters only and prove the conservative evidence classifiers. Windows fixtures inject `Get-DnsClientServerAddress`-shaped objects. They do not query a resolver, create a unique name, contact an endpoint, inspect a flow, run `Get-NetTCPConnection`/`Get-NetUDPEndpoint`, capture packets, decrypt TLS, change DNS/VPN/proxy/firewall settings, or inspect a real process. Consequently, fixture success does not validate DNS leak detection or application traversal on a host.
- Phase 10 fixtures inject lifecycle reason/time values only. They prove generation advancement, duplicate-event coalescing, resume invalidation, pending revalidation, and stale-generation rejection without subscribing to host events, changing an interface/route/DNS setting, suspending the machine, starting the interactive monitor, or running a diagnostic worker. They do not validate Dynamic Store/.NET event delivery, Wi-Fi/Ethernet/hotspot/VPN transitions, sleep/wake, packet capture, or restrictive traffic coverage.
- Phase 12 launcher fixtures create an owned temporary Git repository and test only local metadata and ref state. A private `git` wrapper makes the fixture's `fetch` a no-op so it can exercise exact-revision fast-forward and recovery-ref behavior without a network request. They do not launch the monitor, call the Finder launcher, contact a remote, exercise a concurrent update, alter a real repository, delete a managed path, or change permissions outside that temporary fixture.
- Phase 11 fixtures feed synthetic `reply:<milliseconds>`, `timeout`, `error`, and `cancelled` tokens directly to pure models. They validate statistics and gates, not native `ping`/`Test-Connection`, ICMP filtering, permission errors, localized command output, destination routing, battery/CPU/memory use, measured request frequency, or real VPN transitions. Bash evidence is local only; Windows fixtures are NOT RUN in the current authorized scope.
- The Phase 10 macOS observer check is read-only. It compiles the checked-in source with the installed system compiler, starts the observer, injects the fixed network/resume tokens that its callbacks may emit, and verifies cleanup. Separately authorized manual validation toggled `en0` off/on and invoked `pmset sleepnow`: the source-loaded observer returned `network-event` for both network changes and `resume-detected` after wake. These checks do not establish Ethernet/hotspot/VPN/DNS/route coverage, a monitor-gap guarantee, packet capture, or traffic protection.
- Phase 07 fixture coverage verifies only that unavailable enforcement is
  represented explicitly and cannot be mistaken for route verification. It
  does not mock or claim a native adapter, packet blocking, existing-flow
  revocation, policy ownership, rollback, or traffic capture. The Phase 07
  traffic matrix remains in [ADR-006](ADR-006-network-enforcement.md). The
  read-only macOS inspection does not demonstrate that PF, a Network Extension,
  or a VPN protects Claude Watch. Live rule/extension/helper installation and
  packet testing were not run and require a separately authorized isolated
  environment.
- Phase 16 adds a pure reference-model regression for versioned request
  validation, synthetic caller binding, nonces, revisions, generations,
  bounded-deadline expiry, ownership mismatch, partial installation, tunnel
  invalidation, exact withdrawal, and redacted receipt shape. It does not
  create authenticated IPC, validate a signing identity, install a System
  Extension, enumerate a host policy object, or demonstrate traffic
  enforcement. Its `ENFORCED` value is confined to the deterministic model;
  the monitor remains `UNAVAILABLE`.
- `tools/check-macos-enforcement-readiness.sh` checks only local tool and
  repository prerequisites. Its Bash fixture test never reads Apple account or
  Keychain data and never invokes a Network Extension, firewall, VPN, route,
  process, or privileged operation.
- `tools/check-phase09-lab-readiness.sh` is a read-only operator preflight. It
  validates only supplied labels, local interface availability, a capture-tool
  binary, and the presence of the Phase 09 record. It does not prove isolation
  or endpoint ownership, and never captures, resolves, transmits, starts a
  container, or changes host networking.
- Phase 18 did not execute a live worker because Phase 17 remains blocked. Its
  capability matrix and live-lab requirements are a planning/validation record,
  not evidence of endpoint review, protected-path dispatch, lifecycle coverage,
  resource behaviour, or traffic protection.

No third-party test framework is a runtime dependency. Pester and PSScriptAnalyzer may be used in a future Windows validation environment; Windows execution and validation remain outside the authorized scope and are not claimed here.

## CI

The single `Compatibility` workflow has explicit `contents: read` permission and a five-minute job limit. Its `actions/checkout` dependency is pinned to the reviewed immutable v5 commit and does not persist the GitHub token in Git configuration. It runs syntax, the core and launcher fixtures, enforcement-readiness and Phase 09 lab-readiness preflight fixtures, self-test, and the documentation check on `ubuntu-latest`. The macOS-only lifecycle-observer fixture is separately gated and skips outside macOS. Windows fixture tests remain in the repository but are intentionally not scheduled. The job is regression coverage only; it does not substitute for the recorded local macOS Bash 3.2 validation.

The documentation check is intentionally lightweight and dependency-free: it
verifies required files, paired language sections in active guidance, the
documentation maintenance rule, repository-local Markdown file links, and the
blocked Phase 15/17/18/19/20 safety boundaries. It does not prove translation
quality, semantic equivalence, rendered GitHub anchors, external URLs, Apple
approval, entitlement/signing state, traffic behavior, artifact provenance, or
security claims; those remain review responsibilities.

---

<div dir="rtl">

## فارسی

همهٔ تست‌ها باید deterministic و غیرمخرب باشند: interactive loop، شناسایی/termination فرایند واقعی، `sudo`، `systemsetup`/`Set-TimeZone`، تغییر network، VPN واقعی و Finder launcher نباید در تست اجرا شوند.

در macOS arm64 با Bash 3.2.57، syntax، core fixture، launcher fixture، enforcement-readiness، Phase 09 lab-readiness، Phase 10 lifecycle monitor، self-test و documentation check به‌صورت محلی PASS شده‌اند. فاز ۱۹ این safe baseline را روی `e10e35921b369e686f99ec437f66c85d14c151ff` ثبت کرده است. فاز ۲۰ نیز `BLOCKED` است: artifact امضاشده/notarized، approval کانال/نسخه، clean install، update/rollback/recovery و removal روی artifact وجود ندارند. این evidence ترافیک، soak، performance، installation، Intel macOS، VPN/network matrix یا independent security review را اثبات نمی‌کند. Windows PowerShell fixture و self-test در scope مجاز فعلی `NOT RUN` هستند و نباید به CI Windows افزوده شوند.

workflow Compatibility در Linux، Bash syntax، fixtureهای core/launcher، enforcement-readiness، Phase 09 lab-readiness، self-test و documentation check را اجرا می‌کند. test مربوط به lifecycle observer فقط در macOS اجرا می‌شود و در Linux صریحاً skip می‌شود. CI Linux جایگزین platform validation macOS/Windows نیست. documentation check وجود فایل‌های لازم، بخش‌های جفت‌شدهٔ زبان در راهنماهای فعال، rule نگهداری مستندات، linkهای محلی Markdown و مرزهای مسدود فازهای ۱۵، ۱۷، ۱۸، ۱۹ و ۲۰ را بررسی می‌کند؛ کیفیت ترجمه، برابری معنایی، anchorهای renderشده، URL خارجی، approval اپل، entitlement/signing، رفتار ترافیک، provenance artifact یا ادعای امنیتی را اثبات نمی‌کند.

</div>
