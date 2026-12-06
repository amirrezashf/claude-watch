# Architecture

## Current structure

```
terminal/Finder input
        │
        ├── claude-watch.sh ── process identity/termination + platform commands ── macOS state
        │       └── lib/claude-watch-core.sh ── pure parsing, state targets, process-record helpers
        │
        └── claude-watch.ps1 ── identity/termination + platform cmdlets ── Windows state
                └── AppX package-root selector and injectable providers
```

The two entry points own platform command invocation, terminal input, time-zone changes, and termination. Both now reduce platform command output into the same structured network-observation contract before a pure policy evaluator decides whether to use the existing local process-stop path. Bash keeps the contract in `lib/claude-watch-core.sh`; PowerShell exposes equivalent objects and functions in `claude-watch.ps1`. Terminal rendering receives observations and policy output, not raw command success.

## Existing control flow

1. Poll macOS process metadata, collect a fast legacy-VPN observation, and read the current time zone.
2. Admit only individually verified desktop targets; retain plausible but unverifiable identities as non-actionable unknowns.
3. Select a target time zone from the existing VPN/hold state.
4. If a confirmed target is present while the current policy is unsafe, run the bounded, revalidated termination sequence.
5. Render status and wait up to two seconds for a key.

Phase 10 adds lifecycle invalidation but not event-driven authorization. Windows consumes documented .NET address/availability/power events from the current PowerShell session. macOS compiles one unprivileged observer from checked-in C source using the local compiler; it combines `SystemConfiguration` Dynamic Store callbacks with IOKit sleep/wake callbacks and reads only its fixed event token from a private file. The observer starts after the synchronous process-policy decision, so compilation cannot delay the restrictive path. Both paths normalize a change to a lifecycle reason, advance the generation, cancel obsolete diagnostic work, invalidate affected observations, and recollect evidence before policy evaluation. There is still no firewall enforcement, telemetry, persistent state, background service, or traffic-protection claim. Phase 05 adds a short-lived macOS diagnostic worker only after route verification; it has a bounded overall budget, single-flight state, cancellation on exit, and result-generation/routing revalidation. Phase 08 adds pure, in-memory public-IP observation state but starts no public-IP worker while enforcement is unavailable.

## Network-state contract (Phase 03)

Each observation has seven fields: `kind`, `status`, `source`, `reason-code`, monotonic observation time, validity window, and network generation. Command output and exception text are diagnostic data and are not placed in terminal messages or treated as evidence.

`kind` is one of `vpn`, `internet`, `dns`, `routing`, `protection`, or `quality`. `status` is one of `UNKNOWN`, `CANDIDATE`, `VERIFIED`, `ABSENT`, `ERROR`, `STALE`, `NOT_IMPLEMENTED`, `UNAVAILABLE`, or adapter-only `ENFORCED`.

- `CANDIDATE` is a positive profile/interface/adapter signal but is never authorization. Phase 04 emits `VERIFIED` only for route/interface/address-correlated evidence.
- `ABSENT` means every attempted source completed and produced no candidate. `ERROR` means required evidence failed; `UNKNOWN` means it was ambiguous, inaccessible, or insufficient. An invalid, expired, future-dated, or generation-mismatched record reduces to `STALE`.
- `routing` is implemented in Phase 04. On macOS, Phase 05 owns `internet`, `dns`, and `quality`; they start `UNKNOWN`, remain separate from VPN state, and become fresh only from route-gated evidence. `UNAVAILABLE` means the project has no validated native enforcement adapter for the platform; it cannot be confused with `ENFORCED` or route evidence.

## Public-IP observation contract (Phase 08)

IPv4 and IPv6 use distinct records: `family`, state, current and previous successful values, monotonic observation time, validity window, endpoint source, network generation, and reason code. `BASELINE` is the first valid value; `CHANGED` is emitted only when a later comparable valid value differs; a subsequent equal result is `CURRENT`. Invalid/mismatched-family, malformed, private, loopback, link-local, documentation, multicast, reserved, or otherwise non-global values are rejected. Candidate endpoint disagreement yields `INCONSISTENT` and preserves the last-known value rather than claiming a change. A failed, obsolete, or expired result is `ERROR`/`STALE`; cached data is labelled not-current.

The model is deliberately outside `NetworkPolicyDecision`. Probe dispatch requires fresh `VERIFIED` VPN and routing observations plus a distinct, native-adapter `ENFORCED` protection observation for the same generation. The present `UNAVAILABLE` adapter fails that gate, so no DNS resolution, HTTP request, redirect, proxy handling, worker, or endpoint traffic is started. This avoids using a route check as a substitute for enforcement.

## DNS and application-flow evidence contract (Phase 09)

DNS health (`dns` from Phase 05), DNS configuration, DNS leak evidence, and
application traffic-path evidence are independent records. A configuration
summary is short-lived and contains counters only: configured resolvers by
IPv4/IPv6 family, interface-scoped resolvers, search domains where the platform
reports them, and local stubs. macOS creates it from `scutil --dns`; Windows
creates the available count-only view from `Get-DnsClientServerAddress` and
labels its unavailable search-suffix view explicitly. Neither command observes
a packet or proves which resolver a client chose.

The pure DNS evidence model maps `unauthorized` to `ERROR`, `approved` and
`approved-split` to limited `VERIFIED` observations, `unknown` to `UNKNOWN`,
and missing visibility to `UNAVAILABLE`. The traffic model similarly maps an
attributed unauthorized application flow to `ERROR`, a selected-tunnel flow to
limited `VERIFIED`, delegated/ambiguous attribution to `UNKNOWN`, and no flow
observer to `UNAVAILABLE`. `VERIFIED` means only that an authorized observer
reported the stated measured event; it never proves the absence of other leaks.

No current monitor path supplies those evidence tokens: it has no signed flow
provider, packet capture, receiver-side observer, or enforced policy. The live
macOS and Windows states are intentionally `UNAVAILABLE`. A future active
observer must be separately authorized, bounded, generation-checked, privacy
reviewed, and gated by fresh `VERIFIED` VPN/routing plus real adapter
`ENFORCED` status. It must not delay the fast process safety path or replace
the Phase 07 enforcement contract.

## Connectivity diagnostics (Phase 05)

The worker first rejects unsafe/unknown routing and proxy-configured environments; it never bypasses a proxy. It obtains configured system resolver addresses from `scutil --dns`, verifies every resolver route against the selected tunnel, resolves each configured hostname through the system resolver, verifies the selected destination route, performs bounded TCP/443 reachability, then uses `curl --resolve` for a TLS-verified HTTPS request with an exact expected status. Route selection can still change after the final check; that residual race is reported by discarding results whenever the routing generation changes.

`INTERNET_UNAVAILABLE` needs two independent IP/TCP failures corroborated by two system-DNS failures. A DNS failure with IP reachability, one endpoint failure, a TLS failure, an HTTP captive-portal-like response, proxy configuration, missing tools, timeout, IPv4/IPv6 asymmetry, or contradictory successes is rendered as its own reason code or `UNKNOWN`/`CANDIDATE`; it is not called a VPN disconnect. ICMP is not used as decisive evidence. The worker makes no route, DNS, VPN, proxy, firewall, or system configuration change.

The policy evaluator is deterministic: only a fresh `VERIFIED` VPN observation returns `AllowProcess`; `CANDIDATE`, `ABSENT`, `ERROR`, `UNKNOWN`, `STALE`, `NOT_IMPLEMENTED`, and `UNAVAILABLE` return `StopProcess`. `StopProcess` invokes the existing identity-guarded Claude termination path only. It neither changes routes nor blocks network traffic.

The time-zone transition keeps the existing confirmation/grace behavior, but it consumes only fresh verified route evidence. A candidate is never rendered as a verified VPN, protected network, or network-level block.

## Scheduling and time

Fast legacy VPN collection is synchronous and remains on the safety path. Phase 03 supplied the explicit interval, timeout, generation, completion, and cancellation state machine; Phase 05 uses it for the macOS worker. The worker is cancelled on normal exit, interruption, timeout, and route-generation change. Windows still has only the Phase 03 scheduler contract in the currently authorized scope.

Windows uses `System.Diagnostics.Stopwatch` elapsed milliseconds for refresh deadlines and observation time. macOS Bash prefers `Time::HiRes` `CLOCK_MONOTONIC` when the system Perl capability is available; its Bash 3.2 fallback is `SECONDS`. Since Bash documents `SECONDS` as system-clock derived, a backwards fallback value becomes `STALE` rather than being accepted. Tests inject numeric times and cover that transition.

## Network lifecycle (Phase 10)

Lifecycle state is a small normalized record: generation, last reason,
monotonic change time, and revalidation-pending flag. No raw network identity
is part of this record. The acceptable reasons are generic network event,
network fingerprint change, DNS configuration change, resume, clock change,
subscription failure, and reconciliation. Duplicate reasons inside the bounded
debounce interval coalesce; a different reason advances the generation.

On invalidation, VPN, routing, connectivity, DNS, traffic, and public-IP
observations become zero-freshness `UNKNOWN` or `STALE`; the Phase 03 schedule
is cancelled and any owned macOS worker is terminated. Existing freshness and
generation checks reject late worker output. The monitor can only restore its
existing local process-policy allowance after a current, fresh `VERIFIED`
route observation. `protection` stays independently `UNAVAILABLE`, so the
lifecycle design cannot claim a fail-closed traffic path.

## Connection quality (Phase 11)

Phase 11 has an independent, in-memory ICMP record per numeric global
destination, IP family, method, and generation. It keeps sent, reply, timeout,
local-error, and cancelled counts distinct. Median RTT is calculated from
successful replies; jitter is mean absolute RTT difference only between
successive replies in an uninterrupted sequence; packet loss is
`timeouts / sent`. Errors/cancellations are excluded from loss. The model does
not combine families, destinations, methods, or generations, and never maps a
TCP/HTTPS failure into packet loss or RTT.

Current terminal records are `DISABLED` or `UNAVAILABLE`, because probe
dispatch has the same strict fresh `VERIFIED` VPN/routing plus independent
`ENFORCED` protection gate as active public-IP work. Phase 07's adapter remains
`UNAVAILABLE`, so the project does not invoke `ping`/`Test-Connection`, resolve
a quality destination, or start a worker. A future worker must share the
bounded single-flight/cancellation lifecycle, invalidate all windows on a
generation transition or resume, discard late results, and never affect
`NetworkPolicyDecision`.

## Process safety boundary (Phase 02)

The macOS collector reads `pid`, `ppid`, exact start time, and executable path from `ps`; it never treats process arguments as identity. A confirmed target must be in the verified official `/Applications/Claude.app` bundle. Helper binaries are accepted only from the explicit Electron helper paths and only when their direct parent is the independently confirmed desktop executable. The collector does not recursively trust or terminate descendants.

Termination snapshots the approved records, rechecks each record before each signal, requests `TERM`, then uses `KILL` only after the grace period for the same still-confirmed record. A changed start time, executable, signature state, parent relation, inaccessible record, or PID reuse makes that target non-actionable. There remains a small race between the final shell check and the kernel signal delivery; no claim of process-level or network-level enforcement is made.

On Windows, `Get-AppxPackage` supplies the approved AppX/MSIX install root rather than a guessed directory. A candidate must be the exact root `Claude.exe` for package family `Claude_pzs8sxrjxfjjc`, with readable executable path and creation time. The main window is asked to close before a bounded force attempt; each attempt re-enumerates the approved process and compares PID, creation time, and path. Helpers and generic runtimes are intentionally not targeted until supported identity evidence exists.

## Boundaries and deferred design

Phase 04 replaces the legacy positive decision with evidence-based route validation. macOS combines `scutil --nwi` candidate interfaces, `ifconfig` operational/address state, `netstat -rn` IPv4/IPv6 tables, and read-only `route -n get` destination samples. Windows combines `Get-NetAdapter`, `Get-NetIPInterface`, `Get-NetIPAddress`, and `Get-NetRoute`, correlating `InterfaceIndex` and selecting an unambiguous lowest route-plus-interface metric. Connected profiles and adapter names never verify a route. IPv4 accepts a default or paired OpenVPN split-default routes; IPv6 needs its own default unless explicitly disabled. Route verification does not establish internet health, application traffic traversal, leak absence, or enforcement. Phase 05 owns connectivity diagnostics; Phase 07 owns actual application-level enforcement.

The Finder launcher is outside the monitor trust boundary: it may retrieve Git content before `exec`ing the script. Its update, clone, and deletion paths are not exercised by Phase 01 tests and are reserved for Phase 12 hardening.

## Enforcement feasibility (Phase 06)

There is still no network enforcement component. Phase 07 reports
`protection = UNAVAILABLE` with a platform-specific adapter-absence reason;
no observed VPN/routing status, process stop, installed third-party extension,
or firewall configuration is represented as protection.

Phase 07 also supplies a Bash 3.2-compatible pure policy-preparation contract
for a future macOS adapter. It serializes a policy only when the caller supplies
a verified identity, tunnel, IPv4/IPv6 coverage, TCP/UDP coverage, attributable
delegated-flow state, a current generation, revision, and 128-bit nonce. Every
other input returns a conservative rejection code. Its adapter state machine is
deterministic test scaffolding only; the monitor does not call it, and no code
path may report `ENFORCED` without native installation and object verification.

Phase 06 records the proposed adapter boundary in
[ADR-006](ADR-006-network-enforcement.md). It keeps the Bash and PowerShell
entry points unprivileged and separates a future platform-native adapter from
the polling loop. The adapter would receive a complete, fresh application
identity plus selected-tunnel policy and could return `ENFORCED` only after
verifying its own exact policy objects. It must fail closed for missing
identity, unknown/stale tunnel evidence, partial installation, replacement
events, and unverified delegated flows.

PF and high-level Windows Firewall scripting are rejected as this project's
per-application enforcement mechanism. macOS is blocked until this product has
an approved Network Extension deployment and isolated traffic tests prove both
source identity and permitted tunnel-path behavior. Windows WFP is a
documentation-backed candidate but is blocked from Phase 07 integration until
an authorized Windows host validates layer conditions, IPv4/IPv6 TCP/UDP,
existing flows, failure behavior, and recovery. No implementation in this
repository changes the current process-stop policy.

## Phase 15 macOS authorization boundary

Phase 15 adds a planning-only authorization contract in
[the macOS programme record](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md). A
product-owned content-filter System Extension is the smallest conditional
candidate because its documented flow API exposes source-app metadata. It is
not selected for production: the current evidence does not establish a
per-flow binding to the independently selected tunnel or strict existing-flow
revocation. Until an entitled isolated prototype proves both, no component may
report `ENFORCED`; the monitor continues to report `UNAVAILABLE`.

The future host app, adapter, and optional control provider have separate
trust boundaries. Authenticated local IPC must bind policy revision, random
nonce, lifecycle generation, verified process identity, explicit IPv4/IPv6
TCP/UDP coverage, and a prototype-proven tunnel relation. Every stale,
ambiguous, delegated, unsupported, denied, partial, crash, or cleanup state is
restrictive and truthful. Only exact adapter-owned configuration is eligible
for enumeration or removal; PF, firewall/VPN changes, and foreign extensions
are outside its authority.

## Phase 16 deterministic adapter reference model

Phase 16 adds an unprivileged, Bash 3.2-compatible reference model for the
future adapter's versioned request envelope and lifecycle. It validates the
`cw-enforcement-v1` schema, monotonic revisions and generations, separate
policy/request nonces, a synthetic authenticated-caller binding, bounded
monotonic deadlines, exact request matching, and
complete owned-policy enumeration before its **test-only** model can enter
`ENFORCED`. Replay, stale revision, expired request, partial/foreign
enumeration, tunnel replacement, ambiguous cleanup, and a caller that fails
the future native authentication check remain restrictive. Its receipt model
retains only a nonce prefix and fixed reason code.

This is neither authenticated IPC nor a native adapter: it does not identify a
caller, mutate policy, persist state, install an extension, or change the
monitor. The running product remains `protection = UNAVAILABLE`; only the
signed, entitled adapter and isolated-lab traffic evidence specified in Phase
15 can make a real enforcement result truthful.
See the [Phase 16 reference-model record](PHASE_16_MACOS_ENFORCEMENT_REFERENCE_MODEL.md)
for its precise scope and remaining gates.

---

<div dir="rtl">

## فارسی

### ساختار و جریان کنترل

دو entry point پلتفرمی وجود دارد: `claude-watch.sh` در macOS و `claude-watch.ps1` در Windows. هر دو commandهای پلتفرم، terminal input، time-zone و termination را کنترل می‌کنند و دادهٔ raw را به قرارداد observation ساخت‌یافته تبدیل می‌کنند. منطق parsing/state/policy قابل‌آزمون Bash در `lib/claude-watch-core.sh` و همتای PowerShell در همان entry point نگه‌داری می‌شود.

مسیر اصلی metadata فرایند را جمع می‌کند، فقط هویت دقیق را می‌پذیرد، observationهای VPN/route/time zone را بررسی می‌کند، در حالت ناامن مسیر termination محدود و بازاعتبارسنجی‌شده را اجرا می‌کند و سپس وضعیت را render می‌کند. lifecycle event فقط evidence قدیمی را invalidates می‌کند؛ firewall، telemetry، persistent state، background service یا traffic protection وجود ندارد.

### قرارداد شبکه و مرزها

هر observation شامل `kind`، `status`، `source`، `reason-code`، زمان monotonic، window اعتبار و generation است. statusهای `UNKNOWN`، `CANDIDATE`، `VERIFIED`، `ABSENT`، `ERROR`، `STALE`، `NOT_IMPLEMENTED`، `UNAVAILABLE` و برای adapter، `ENFORCED` هستند. فقط VPN تازهٔ `VERIFIED` اجازهٔ فرایند می‌دهد؛ سایر وضعیت‌ها fail-closed هستند. نام interface/profile به‌تنهایی `CANDIDATE` است و route evidence هرگز traffic enforcement نیست.

public-IP، DNS configuration/flow، application traffic، quality و lifecycle هرکدام state مستقل دارند. worker فعال public-IP/quality تا وجود VPN/route تازه و adapter واقعی `ENFORCED` شروع نمی‌شود. وضعیت فعلی protection و flow visibility، `UNAVAILABLE` است. diagnostic macOS نیز bounded، route-gated و مستقل از process policy است. CI Linux فقط regression Bash است و evidence ترافیک، VPN زنده یا distribution نیست.

### مرز مجوزدهی Phase 15 در macOS

Phase 15 فقط قرارداد برنامهٔ مجوزدهی را در [رکورد macOS](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md) ثبت می‌کند. Content-filter System Extension متعلق به محصول کوچک‌ترین candidate مشروط است، زیرا API مستند آن metadata مبدأ flow را دارد؛ اما هنوز binding هر flow به tunnel انتخاب‌شده و قطع سخت flowهای موجود اثبات نشده است. بنابراین معماری production انتخاب نشده و monitor همچنان فقط `UNAVAILABLE` گزارش می‌کند.

در طراحی آینده، host app، adapter و control provider احتمالی trust boundary جدا دارند. IPC محلی authenticated باید revision، nonce تصادفی، generation، هویت تأییدشده، پوشش صریح IPv4/IPv6 و TCP/UDP و relation تونلِ اثبات‌شده در prototype را مقید کند. هر حالت stale، مبهم، delegated، unsupported، denied، partial، crash یا cleanup restrictive و صادقانه است. فقط configuration دارای ownership دقیق adapter قابل enumerate یا remove است؛ PF، تغییر firewall/VPN و extensionهای دیگر خارج از اختیار آن‌اند.

</div>
