# Roadmap

## Audit record — Phase 01

Reviewed 2026-12-03: fork `70b75fce94bd1f3523403db020820510e54b597e`; upstream `c2e587e4d61a62b835640058f15cb2b1d7b5707f`; merge base `c2e587e4d61a62b835640058f15cb2b1d7b5707f`. The fork is four commits ahead and zero behind. Its only divergence is the Finder launcher and README changes. The working snapshot exactly matched fork `70b75fc` before Phase 01 edits; it arrived without its own `.git` directory, so the comparison used isolated read-only clones.

| Finding | Evidence | Severity | Remediation phase |
| --- | --- | --- | --- |
| Name-prefix matching can target an unrelated similarly named process; PID reuse/identity is not verified. | `claude-watch.sh:claude_pids`; `claude-watch.ps1:Test-ClaudeProcess` | High | 02 |
| Termination is polling-based and does not block network traffic. | `kill_claude`, `Stop-ClaudeProcesses`; no firewall/service code | High | 06–07 |
| VPN evidence uses interface/profile/adapter names and can be false positive/negative. | `vpn_status`, `Get-VpnStatus` | High | 03–04 |
| `sudo`/UAC prompts and process termination can block the monitor; status is only a sampled view. | `set_timezone`, `Set-ClaudeWatchTimeZone`, polling loops | Medium | 03, 10, 13 |
| Finder launcher retrieves and executes Git content without revision/signature trust. | `Claude Watch.command` clone/pull paths | High | 12 |
| Baseline had only self-tests and no deterministic provider-failure/termination fixtures. | initial scripts/workflow | Medium | 01 complete; 13 independently validates |

## Core implementation roadmap

| Phase | Scope | Status |
| --- | --- | --- |
| 01 | Repository audit, foundation, deterministic non-destructive tests and documentation | Complete: local macOS checks and CI run 47115139524 passed; Windows validation intentionally out of scope |
| 02 | Conservative process identification and verified termination | Complete implementation: macOS checks passed; Windows fixture execution remains explicitly NOT RUN in the current scope |
| 03 | Structured network-state architecture | Complete implementation: structured cross-platform observation/policy contract, freshness and generation guards, and deferred diagnostic scheduler; macOS Bash checks passed locally, Windows execution remains explicitly NOT RUN in the current scope |
| 04 | VPN and routing verification | Complete implementation: route/interface/address correlation, IPv4/IPv6 coverage, explicit multiple-tunnel selection, conservative policy, and deterministic macOS fixtures; Windows implementation/fixtures are NOT RUN under the current scope |
| 05 | Bounded connectivity diagnostics | Partial: macOS implementation and deterministic classifier coverage are present; Windows implementation and validation remain outside the authorized scope |
| 06 | Enforcement feasibility and validation plan | Complete as a design decision: macOS is blocked pending product-owned Network Extension entitlement/deployment and traffic proof; Windows WFP is conditional but Phase 07 is blocked pending authorized Windows validation. No live enforcement was installed. See [ADR-006](ADR-006-network-enforcement.md). |
| 07 | Application-level kill switch | Cancelled for native delivery in the current scope: terminal reports explicit adapter unavailability and deterministic policy/preflight preparation remains. No live enforcement is implemented or planned. |
| 08 | Privacy-conscious public IPv4/IPv6 monitoring | Partial: cross-platform in-memory IPv4/IPv6 validation, baseline/change/stale/disagreement state, safe endpoint configuration, terminal status, and enforcement dispatch gate are implemented and fixture-tested on macOS. Active discovery is blocked on both platforms because no validated enforcement adapter exists; Windows execution remains out of scope. |
| 09 | DNS leak and application traffic verification | Partial: count-only DNS configuration observation and deterministic DNS/application-flow evidence classifiers are implemented. Live DNS-flow and per-application traffic attribution remain unavailable; no packet capture, active probe, enforcement adapter, or real-platform traffic validation exists. Windows execution remains out of scope. |
| 10 | Network lifecycle and sleep/wake management | Partial: normalized lifecycle generations, locally compiled unprivileged macOS Dynamic Store plus IOKit sleep/wake observer, Windows event subscriptions, bounded reconciliation, cancellation, and deterministic fixtures are implemented. Authorized macOS Wi-Fi off/on and short sleep/wake validation passed for lifecycle-token delivery; Windows execution is outside scope and traffic-level coverage remains BLOCKED. |
| 11 | Connection quality monitoring | Partial: deterministic per-family/destination ICMP metric, classification, hysteresis, configuration, terminal capability state, and Bash fixture coverage are implemented. Active measurements are BLOCKED because the Phase 07 enforcement adapter is unavailable; no ICMP/DNS traffic was sent. Windows implementation exists but execution remains out of scope. See [Phase 11](PHASE_11_CONNECTION_QUALITY.md). |
| 12 | Integration, launcher hardening, release candidate validation | Partial: the unsafe automatic clone/pull/delete launcher paths were removed; canonical-checkout validation, explicit pinned fast-forward update, update lock, recovery ref, fixture coverage, workflow SHA pinning, traceability, and release records are present. No signed release/provenance, Windows execution, Intel macOS run, authorized traffic proof, packaging, signing/notarization, or release artifact exists; release readiness is blocked. See [Phase 12](PHASE_12_INTEGRATION_AND_RELEASE.md). |
| 13 | Independent QA, security, and reliability validation | Partial: safe macOS 27.2.1/arm64 syntax, deterministic fixture, observer, launcher, preflight, and self-test evidence was rerun; an unnecessary process-record `eval` was removed and regression/invariant coverage added. The audit fixed a fail-closed gap in which valid VPN `UNAVAILABLE`/`ENFORCED` states returned no decision. Release readiness remains blocked by absent enforcement and controlled traffic proof, no completed 24-hour soak, monitor performance baseline, installation/update/recovery validation, Intel macOS run, and authorized Windows validation. See [Phase 13](PHASE_13_QA_SECURITY_RELIABILITY.md). |
| 14 | Documentation, repository synchronization, and release finalization | Complete for documentation and synchronization preparation: bilingual documentation, engineering guides, repository hygiene, documentation validation, and the upstream relationship record are present. The checked upstream revision was already the merge base; no upstream changes were available to import. Stable release remains blocked by the Phase 13 gates. See [Upstream synchronization](UPSTREAM_SYNC.md) and [Release](RELEASE.md). |
| 15 | macOS enforcement programme authorization and readiness | Complete for readiness planning only: a gate matrix, conditional content-filter System Extension assessment, restrictive IPC/policy/lifecycle contract, privacy/consent/deployment requirements, acceptance matrix, and reversible isolated-lab plan are recorded. Implementation remains BLOCKED: no written product approval, full Xcode, Apple capability/profile evidence, reviewed production manifest/signing/notarization/consent design, or authorized lab exists. Tunnel binding and existing-flow behavior are unproven, so no production architecture is selected and runtime remains `UNAVAILABLE`. See [Phase 15](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md). |
| 16 | macOS adapter reference model | Partial: deterministic Bash 3.2 request/lifecycle model and fixtures are implemented, but no IPC, native adapter, policy, entitlement, consent, or traffic evidence exists. Runtime remains `UNAVAILABLE`. See [Phase 16](PHASE_16_MACOS_ENFORCEMENT_REFERENCE_MODEL.md). |
| 17 | Controlled macOS traffic enforcement and leak evidence | BLOCKED: the mandatory traffic matrix was not executed because no signed/entitled adapter, approved isolated lab, owned fixture/endpoints, policy receipt, or capture/receiver evidence exists. No protected configuration is supported and no traffic claim is authorized. See [Phase 17](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md). |
| 18 | Active observability and full lifecycle validation | BLOCKED: Phase 17 has no relevant traffic-enforcement PASS, so no active diagnostic, public-IP, DNS/flow, lifecycle, or quality worker was enabled. The per-capability evidence, privacy, resource, failure, rollback, and live-lab requirements are recorded in [Phase 18](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md). |
| 19 | macOS compatibility, reliability, performance, and security QA | BLOCKED: safe deterministic checks passed on macOS 27.2.1/arm64 and the Compatibility workflow now includes its portable preflight suites, but no real Intel/VPN/network configuration, 24-hour soak, performance baseline, lifecycle-failure matrix, installation evidence, or independent external security review exists. The macOS release verdict remains `NOT READY`. See [Phase 19](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md). |

The supplied plan also contains Phase 14 (documentation, safe repository synchronization, and release finalization). It remains a release gate after the core implementation phases.

---

<div dir="rtl">

## فارسی

این roadmap وضعیت واقعی هر فاز را از implementation تا validation ثبت می‌کند. فازهای ۰۱ تا ۰۴ پایهٔ تست، process identity، state structure و VPN/route observation را پیاده‌سازی کرده‌اند. فازهای ۰۵، ۰۸ تا ۱۱ قابلیت‌های diagnostic، public-IP، DNS/application evidence، lifecycle و quality را فقط با مرزهای محافظه‌کارانه و بدون ادعای protection زنده پیش برده‌اند. فاز ۰۶ یک تصمیم معماری و فاز ۰۷ تحویل native enforcement را در scope فعلی لغو کرده است.

فاز ۱۲ launcher و release preparation را سخت‌سازی کرد؛ فاز ۱۳ validation مستقل را افزود، اما release readiness را به‌دلیل نبود enforcement، traffic proof، soak، baseline عملکرد، installation/recovery، macOS Intel و Windows مجاز مسدود نگه داشت. فاز ۱۴ مستندات، repository hygiene، validation مستندات و upstream synchronization preparation را تکمیل کرده است. هیچ‌یک از این موارد release gateهای باقی‌مانده را رفع نمی‌کند.

فاز ۱۵ فقط planning آمادگی macOS را تکمیل کرده است: gate matrix، ارزیابی مشروط content-filter System Extension، قرارداد restrictive برای IPC/policy/lifecycle، الزامات privacy/consent/deployment، acceptance matrix و طرح lab برگشت‌پذیر ثبت شده‌اند. پیاده‌سازی همچنان `BLOCKED` است: product approval، Xcode کامل، evidence توانمندی/profile اپل، manifest و طراحی signing/notarization/consent reviewشده و lab مجاز وجود ندارد. binding tunnel و رفتار flow موجود نیز اثبات نشده‌اند؛ پس معماری production انتخاب نشده و runtime همچنان `UNAVAILABLE` است.

فاز ۱۶ فقط model قطعی درخواست/lifecycle را فراهم می‌کند و adapter واقعی نیست. فاز ۱۷ نیز با `BLOCKED` ثبت شده است: adapter امضاشده/entitled، lab ایزولهٔ مجاز، fixture و endpointهای متعلق به پروژه، policy receipt و evidence مستقل capture/receiver وجود ندارند. بنابراین هیچ configuration محافظت‌شده‌ای پشتیبانی نمی‌شود و هیچ ادعای traffic یا leak مجاز نیست.

فاز ۱۸ نیز `BLOCKED` است، زیرا برای scope مربوطه هیچ PASS از فاز ۱۷ وجود ندارد. بنابراین هیچ worker فعال diagnostic، public-IP، DNS/flow، lifecycle یا quality فعال یا تغییر داده نشد. قرارداد evidence، privacy، resource، failure، rollback و live-lab برای هر قابلیت در [Phase 18](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md) ثبت شده است.

</div>
