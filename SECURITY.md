# Security policy and current boundaries

## Current threat model

Claude Watch is a local, interactive helper. Its current mitigation is process termination based on a polling loop and heuristic VPN/time-zone observations. It is not designed to resist a compromised host, privileged attacker, DNS manipulation, process spoofing, process restart races, routing changes between polls, or untrusted repository content.

## Protection limitations

- Terminating a local process is not a firewall or network-level kill switch. Existing connections can transmit before or between polls, and other applications are outside scope.
- Phase 02 replaces macOS process-name authorization with an exact executable, verified bundle/signature, start-time, and parent-relation check. It deliberately excludes uncertain identities. It still cannot eliminate the small check-to-signal race or prove a process cannot respawn.
- The supported macOS path is only the locally verified official `/Applications/Claude.app` bundle. Moved, custom, ad-hoc-signed, or inaccessible Claude-shaped bundles are not terminated. This can leave a session running when metadata is unavailable; that is a deliberate safety trade-off.
- Claude Code/CLI and interpreter-hosted processes (including Node.js and shells) are unsupported. They are never selected from process arguments or working directories.
- Windows accepts only the exact root `Claude.exe` under a registered `Claude_pzs8sxrjxfjjc` AppX/MSIX install location, with readable path and creation metadata. Its helpers and other distributions are fail-closed. A Windows identity mismatch after the close request skips force termination; the remaining process is reported rather than guessed at.
- Profiles and adapter/interface names are only `CANDIDATE` evidence. Phase 04 can emit `VERIFIED` only after operational-address and route/interface correlation, with independent IPv4 and IPv6 policy coverage. Multiple candidates, metric ties, physical fallback, stale, malformed, inaccessible, or incomplete evidence fail closed for the existing process-stop action. This is not network enforcement.
- Route verification does not validate or block the VPN endpoint transport path, internet reachability, DNS, public IP, application traffic path, more-specific route exceptions, or leaks. Connection-quality models are independent from this evidence and must not be interpreted as protection, leak prevention, or a kill switch.
- Phase 08 may hold a public address in memory while the monitor runs. It does not persist or log that address. No endpoint traffic is currently sent because the required independent enforcement adapter is unavailable. A public IP value, including an observed change, does not prove application routing, authorize traffic, detect a leak, or trigger termination.
- Phase 09 reads configured resolver metadata only long enough to reduce it to counters. DNS configuration, a successful lookup, a route lookup, and public-IP evidence do not establish DNS traffic paths or the absence of leaks. The repository has no authorized DNS/application-flow observer, packet capture, TLS interception, or receiver-side validation, so its live DNS leak and application-path states are `UNAVAILABLE` rather than clean. DNS names, resolver addresses, destinations, and flow metadata are not persistently logged.
- Phase 10 event delivery is an early invalidation hint, not a trusted-network signal, authorization, or enforcement mechanism. A missed, delayed, duplicate, or unavailable notification cannot grant permission: the monitor advances generation and uses bounded reconciliation. It still cannot prevent traffic in the interval before its process-stop path runs, during a monitor gap, or during host sleep. Raw event payloads, SSIDs/BSSIDs, local addresses, gateway/resolver values, and interface labels are not persisted or rendered.
- Phase 11 ships no active ICMP measurement. An opt-in setting cannot dispatch a probe without a fresh verified route/VPN observation and a real `ENFORCED` adapter; the present adapter is `UNAVAILABLE`. A future destination receives source-address and timing metadata inherent in ICMP. Packet loss must never include local command errors/cancellations, and quality may never terminate a process, prove a VPN, weaken protection, or bypass a proxy/VPN.
- Time-zone state is not a security signal and changing it is privileged system state. A failed or cancelled change can leave the monitor in a blocked state but does not protect network traffic.
- The Finder launcher accepts only the user-owned, non-symlinked canonical fork
  on `main`, checks the tracked entry point and restrictive permissions, and is
  offline during normal execution. It never clones, pulls, deletes paths,
  changes a remote, chmods code, elevates, or executes a newly fetched revision.
  Its separate `--update <full-sha>` mode requires a clean fast-forward from the
  exact canonical `origin/main` revision and exits before execution. The SHA is
  an operator-selected integrity value, not code-authentication evidence: this
  repository has no signed release, verified commit-signature policy, or artifact
  attestation yet. Do not use updater behavior as a provenance or release claim.
- Phase 06 is an architecture decision, not a kill switch. The only documented
  macOS app-flow candidate requires this product's Network Extension
  entitlement, signed deployment, user approval, and traffic-level validation;
  those prerequisites are absent, so macOS enforcement is blocked. Windows WFP
  is only a conditional candidate pending an authorized Windows validation host
  and tests for interface binding, IPv4/IPv6 TCP/UDP coverage, existing flows,
  BFE behavior, and recovery. PF, vendor VPN extensions, and high-level
  Windows Firewall scripting are not accepted substitutes. See
  [ADR-006](docs/ADR-006-network-enforcement.md).
- Phase 15 is an authorization and lab-design record, not a reopened native
  implementation. Its conditional macOS content-filter System Extension
  candidate has documented source-app-flow metadata, but no verified
  per-flow selected-tunnel binding or existing-flow guarantee. It therefore
  cannot be installed, called `ENFORCED`, or used as a protection claim until
  the external approvals and isolated traffic matrix in
  [the Phase 15 record](docs/PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md) are
  complete. Its proposed IPC, logs, and recovery design are restrictive:
  unknown identity/path, stale policy, consent loss, partial state, crash, or
  cleanup failure never broadens policy; only exact owned configuration may be
  removed.

## Enforcement availability (Phase 07)

The monitor now reports `protection = UNAVAILABLE` with a platform-specific
reason (`macos-network-extension-unavailable` or
`windows-wfp-adapter-unavailable`). This is an explicit fail-closed statement
of capability absence, not an adapter invocation and not evidence that traffic
is blocked. No firewall rule, PF anchor, Network Extension, WFP provider,
service, driver, privileged IPC endpoint, persistent setting, or live network
policy is installed by this repository.

Only a separately packaged native adapter may later report `ENFORCED`, and
only after it has atomically installed and enumerated its own policy objects
and passed the traffic matrix in ADR-006. It must retain restrictive coverage
for stale generation, tunnel loss/replacement, partial installation, crashes,
and existing flows. Until that validation exists, there is no recovery or
rollback command because there is no project-owned policy to remove.

## Public-IP endpoint boundary (Phase 08)

The only shipped defaults are ipify text endpoints: `api.ipify.org` for IPv4
and `api6.ipify.org` for IPv6. They receive the connecting source address as
an inherent property of answering the request; do not enable a future active
worker if that disclosure is unacceptable. Credentials, user/device IDs,
application content, and telemetry are not sent. Configuration accepts only a
bounded list of HTTPS host URLs and rejects local hosts and unsafe schemes.
Future active implementation must preserve TLS certificate validation, an
explicit IPv4/IPv6 client-family option, no redirects, bounded response size,
proxy-policy compliance, 429/`Retry-After` backoff, and the enforcement gate.

## DNS and flow-observation boundary (Phase 09)

Any future active DNS or traffic-path verifier requires a separate security and
privacy review, owned/authorized test infrastructure, bounded collection, a
fresh generation check, and a validated native enforcement adapter. It must
not weaken policy or intentionally bypass a VPN to produce a positive control.
It may collect only the minimum metadata needed for an explicit result and
must clean up owned resources on cancellation. Encrypted DNS (DoH/DoT), local
stubs/caches, proxy delegation, QUIC, and system-mediated flows remain
attribution gaps unless the approved observer can demonstrate their coverage.

## Lifecycle-event boundary (Phase 10)

Windows event subscriptions run without a privileged helper and are removed on
exit. macOS compiles an unprivileged, checked-in `SystemConfiguration`
observer into a private temporary directory and removes it on exit. It writes
only a fixed event token; Dynamic Store keys and values never reach Bash. A
subscription failure must remain visible as `monitor-subscription-failed` and
must not disable reconciliation or turn `UNAVAILABLE` protection into a
success state. Do not add a background service, telemetry, polling of SSIDs,
or raw event logging to compensate for delivery gaps.

## Reporting a vulnerability

Do not open a public issue for a suspected security vulnerability. Contact the repository owner privately through the GitHub profile linked by the repository, include affected revision/platform, reproduction steps, impact, and a safe proof of concept. Do not include credentials, private addresses, or executable payloads. The project currently has no published response-time or bounty commitment.

## Safe testing

Use only the fixture tests in `tests/` for process, VPN, and termination scenarios. Do not start the interactive monitor or launcher when validating this repository. See [docs/TESTING.md](docs/TESTING.md).

---

<div dir="rtl">

## فارسی

### مدل تهدید و محدودیت‌ها

Claude Watch یک ابزار محلی و تعاملی است. mitigation فعلی آن توقف فرایند بر پایهٔ polling و مشاهده‌های heuristic از VPN/time zone است؛ در برابر host compromise، مهاجم privileged، DNS manipulation، spoofing فرایند، restart race، تغییر route میان pollها یا محتوای نامطمئن مخزن طراحی نشده است.

- توقف فرایند firewall یا kill switch شبکه نیست؛ connection موجود می‌تواند پیش از یا بین pollها ترافیک بفرستد.
- هویت macOS به bundle رسمی `/Applications/Claude.app`، executable دقیق، signature، start time و رابطهٔ parent محدود است. Claude Code/CLI، Node.js، shell و هویت مبهم هرگز target نیستند.
- هویت Windows فقط `Claude.exe` در root دقیق AppX/MSIX ثبت‌شده است. mismatch پس از close request به force termination حدسی منجر نمی‌شود.
- نام profile، adapter یا interface فقط `CANDIDATE` است. `VERIFIED` به address و route/interface correlation، policy مستقل IPv4/IPv6 و generation تازه نیاز دارد؛ اما network enforcement نیست.
- route verification، transport VPN، internet reachability، DNS، public IP، application traffic، exceptionهای route یا leak را اثبات یا مسدود نمی‌کند.
- public-IP در حافظه است و log/persist نمی‌شود. DNS configuration فقط به counter تقلیل می‌یابد. در نبود observer مجاز، DNS leak و application path صریحاً `UNAVAILABLE` هستند.
- lifecycle event فقط hint ابطال شواهد است و quality نیز مجوز، VPN یا حفاظت را اثبات نمی‌کند. time zone سیگنال امنیتی نیست.
- Phase 15 فقط رکورد مجوزدهی و طراحی lab است، نه بازگشایی implementation native. candidate مشروط content filter در macOS metadata مبدأ flow دارد، اما binding هر flow به tunnel انتخاب‌شده و guarantee مربوط به flow موجود هنوز اثبات نشده است. بنابراین تا زمان approval خارجی و traffic matrix ایزوله در [رکورد Phase 15](docs/PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md)، نصب، `ENFORCED` یا claim حفاظت مجاز نیست. IPC، log و recovery پیشنهادی restrictive هستند: هویت/path نامعلوم، policy کهنه، از دست‌رفتن consent، حالت partial، crash یا cleanup failure هرگز policy را بازتر نمی‌کنند و فقط configuration با ownership دقیق قابل حذف است.

### وضعیت enforcement و حریم خصوصی

`protection = UNAVAILABLE` نبود قابلیت را صادقانه نشان می‌دهد، نه اینکه ترافیک مسدود شده باشد. این مخزن firewall rule، PF anchor، Network Extension، WFP provider، service، driver، privileged IPC یا network policy پایدار نصب نمی‌کند. adapter آینده فقط پس از نصب atomic، enumeration policyهای متعلق به خود و عبور از traffic matrix می‌تواند `ENFORCED` اعلام شود.

endpointهای پیش‌فرض public-IP، در صورت فعال شدن worker آینده، ذاتاً source address اتصال را دریافت می‌کنند؛ credential، محتوای برنامه یا telemetry ارسال نمی‌شود. هر مشاهده‌گر DNS/flow آینده به privacy/security review، infrastructure مجاز، collection محدود و enforcement adapter معتبر نیاز دارد و نباید VPN را برای positive control دور بزند.

برای گزارش آسیب‌پذیری issue عمومی نسازید. از طریق GitHub owner به‌صورت خصوصی revision/platform، مراحل بازتولید، impact و proof ایمن را ارسال کنید؛ credential، آدرس خصوصی یا payload اجرایی نفرستید. برای تست فقط fixtureهای `tests/` را اجرا کنید و monitor یا launcher تعاملی را شروع نکنید.

</div>
