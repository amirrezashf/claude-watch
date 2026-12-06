# Claude Watch

**English | فارسی below**

This file is the single, bilingual README. The English and Persian sections
describe the same implementation, safety boundaries, commands, and release
status. Historical phase records remain separate evidence documents under
`docs/` and are not rewritten as current-product guidance.

## English

Claude Watch is an interactive terminal monitor for supported Claude Desktop
processes on macOS and Windows. It collects conservative local VPN/route
evidence, applies the project's existing time-zone policy, and uses a bounded,
revalidated stop path only for supported, verified local process identities.

> This is not a network kill switch. It does not install firewall rules, bind
> application traffic to a VPN, prove DNS or application traffic paths, prevent
> traffic during monitor gaps, or establish a leak-free connection. Read
> [SECURITY.md](SECURITY.md) before relying on it for privacy or security.

## Purpose and supported use

The monitor is intended to keep a narrowly identified local Claude Desktop
process closed unless its existing policy has fresh route-correlated VPN
evidence and, when enabled, the expected time-zone state. It is not a VPN
client, traffic-enforcement product, background service, telemetry agent, or
automatic updater.

On macOS, the supported target is the locally verified
`/Applications/Claude.app` bundle with bundle identifier
`com.anthropic.claudefordesktop`, a valid Apple-rooted signature, and the
observed Anthropic Team ID `Q6L2SF6YDW`. Only its main executable and the four
observed Electron helpers with the verified desktop parent are eligible. On
Windows, the supported target is only `Claude.exe` at the exact root executable
path of a `Claude_pzs8sxrjxfjjc` AppX/MSIX package returned by
`Get-AppxPackage`.

Names, arguments, shells, Node.js, Claude Code/CLI, generic runtimes, custom or
moved bundles, orphan helpers, unreadable metadata, and unverified identities
are not targets. This deliberate narrowness reduces accidental termination; it
does not eliminate polling or PID-reuse races.

## Current capability status

| Capability | Status | Meaning |
| --- | --- | --- |
| Process identification and bounded stop | IMPLEMENTED | Fresh identity checks precede termination; fixtures cover the path. |
| VPN/routing observation | IMPLEMENTED | A selected tunnel needs address and default-route correlation. Profile/interface names alone are candidates. |
| Connectivity diagnostic | IMPLEMENTED, limited | macOS-only, route-gated, bounded diagnostic; it does not authorize Claude or prove protection. |
| Lifecycle invalidation | IMPLEMENTED, limited | Network/sleep hints invalidate old observations; they are not trusted network signals. |
| DNS configuration summary | IMPLEMENTED, limited | Count-only configuration observation; it is not DNS-flow evidence. |
| Network enforcement | UNAVAILABLE | No product-owned Network Extension or WFP adapter exists. |
| DNS-leak and application-flow verification | UNAVAILABLE | No validated live flow-visibility adapter exists. |
| Public-IP and quality monitoring | DISABLED / UNAVAILABLE | Deterministic models exist, but active workers remain gated by unavailable enforcement. |
| Stable release | BLOCKED | See [Release](docs/RELEASE.md). |

`VERIFIED` route evidence means only that local route/interface observations
met the implemented checks for that generation. It does not prove the VPN
server, public IP, DNS behavior, application traffic, absence of more-specific
routes, or network enforcement.

## Platform, runtime, and VPN evidence

The implementation targets macOS with the included Bash 3.2-compatible source
and Windows 10/11 with Windows PowerShell 5.1. The only recorded local
platform evidence is macOS 27.2.1 on Apple silicon (`arm64`) with Bash 3.2.57,
for safe deterministic checks. Intel macOS and Windows execution are `NOT RUN`;
Windows validation is outside the current authorized scope. No live
compatibility claim is made for OpenVPN, WireGuard, IKEv2, Tailscale, proxy,
IPv4-only, IPv6-only, or multi-tunnel configurations. See
[Compatibility](docs/COMPATIBILITY.md) and [Testing](docs/TESTING.md).

## Installation and initial configuration

Clone the canonical fork; do not run a copied Finder launcher:

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh 'Claude Watch.command'
```

The macOS path uses `ps`, `scutil`, `netstat`, `codesign`, `systemsetup`, and
`/usr/libexec/PlistBuddy`; the optional lifecycle observer uses system `clang`.
The Windows path requires Windows PowerShell 5.1 plus the relevant AppX and
network cmdlets. There is no signed installer, package, notarized app, or
published release artifact.

## Usage and controls

Run the interactive monitor only when you accept that it can stop a supported
local Claude Desktop process and may request time-zone elevation:

```bash
./claude-watch.sh
./claude-watch.sh --no-timezone
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -NoTimeZone
```

`--no-timezone` / `-NoTimeZone` disables time-zone handling only for the
current monitor session; it does not disable VPN-based process policy.
`-ExecutionPolicy Bypass` applies only to that PowerShell invocation.

While running, `k` requests a verified stop, `t` prepares the New York target
state, `i` requests the Iran hold state when no confirmed process is running,
and `x`, `q`, or Ctrl-C exits. The default policy requires fresh verified route
evidence before Claude is allowed; it otherwise holds Tehran (`Asia/Tehran`).
The New York target is `America/New_York` on macOS and the corresponding
Windows time-zone identifier. A time-zone change may require administrator
credentials/UAC and is verified against the observed system state.

## Configuration

Configuration is read from `CLAUDE_WATCH_*` environment variables at startup;
invalid values fail validation. The main defaults are a two-second refresh,
five-second observation freshness, 30-second diagnostic/quality intervals,
public-IP monitoring disabled, quality monitoring disabled, and IPv6 route
evidence required on macOS. `enabled` for public-IP or quality monitoring is
only an accepted setting: the current missing enforcement adapter keeps active
workers unavailable and prevents DNS/HTTP/ICMP probes.

Use an explicit interface selector only to resolve an otherwise ambiguous VPN
candidate. It does not create or protect a tunnel:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

The full defaults, platform distinctions, constraints, endpoints, thresholds,
and safety limits are in [Configuration](docs/CONFIGURATION.md).

## Permissions, privacy, and security boundaries

Read-only process, route, and DNS-configuration observations use normal user
permissions where the operating system permits them. Time-zone changes can
prompt for elevation. The project currently installs no daemon, privileged
helper, system extension, firewall rule, VPN profile, packet capture, persistent
network policy, telemetry, or automatic update mechanism.

The macOS diagnostic can make bounded route-gated requests to its configured
endpoints when its gate permits. Public-IP and quality workers do not start in
the current release. DNS configuration is reduced to in-memory counters; the
monitor does not claim to observe DNS flows or Claude traffic. See
[SECURITY.md](SECURITY.md) and [Architecture](docs/ARCHITECTURE.md).

## Troubleshooting

`NETWORK ENFORCEMENT: UNAVAILABLE` is an expected truthful status, not a
misconfiguration. If VPN routing is not verified, check the intended tunnel,
address, and route evidence; with multiple candidates, explicitly select the
correct interface/index or leave the fail-closed state intact. Do not add PF,
firewall, or third-party VPN rules as an unvalidated workaround.

For configuration, time-zone, and launcher recovery guidance, see
[Troubleshooting](docs/TROUBLESHOOTING.md). Use deterministic checks rather
than launching the monitor merely to test it.

## Updates, rollback, and uninstallation

Normal Finder launch is offline. It never clones, pulls, changes remotes,
deletes files, changes permissions, or executes downloaded code. A separate
pinned update requires a clean `main` checkout and an independently reviewed
full SHA:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

Only a fast-forward to exactly that fetched `origin/main` commit is allowed;
the old revision is retained at `refs/claude-watch/last-known-good`. A SHA and
HTTPS do not authenticate source. Review the saved revision in a separate
worktree before any operator-chosen rollback. Removal is simply exiting the
monitor and, after preserving needed work, deleting that specific source clone.
Detailed procedures are in [Installation](docs/INSTALLATION.md).

## Testing and development

The safe checks are deterministic and must not start the interactive monitor,
terminate real processes, change time zones/networking, require a VPN, or run
the Finder launcher:

```bash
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

The compatibility workflow runs portable Bash syntax, core/launcher fixtures,
enforcement-readiness and Phase 09 lab-readiness fixtures, self-test, and
documentation checks on Linux. The lifecycle-observer fixture is macOS-only
and separately gated. CI does not replace macOS or Windows validation. See [Testing](docs/TESTING.md),
[Development](docs/DEVELOPMENT.md), and [Contributing](CONTRIBUTING.md).

## Documentation map

| Topic | Reference |
| --- | --- |
| Security model and vulnerability reporting | [SECURITY.md](SECURITY.md) |
| Architecture and engineering conventions | [Architecture](docs/ARCHITECTURE.md), [Development](docs/DEVELOPMENT.md) |
| Exact configuration defaults and constraints | [Configuration](docs/CONFIGURATION.md) |
| Platform installation, update, recovery, and removal | [Installation](docs/INSTALLATION.md) |
| Simple day-to-day operation and safe decisions | [Practical user guide](docs/USER_GUIDE.md) |
| Tested platforms and evidence limits | [Compatibility](docs/COMPATIBILITY.md), [Testing](docs/TESTING.md) |
| Operational diagnosis | [Troubleshooting](docs/TROUBLESHOOTING.md) |
| Release gates and source-artifact rehearsal | [Release](docs/RELEASE.md), [Release candidate](docs/RELEASE_CANDIDATE.md) |
| macOS traffic-enforcement evidence boundary | [Phase 17](docs/PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md) |
| macOS compatibility, reliability, performance, and security evidence | [Phase 19](docs/PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md) |
| macOS distribution, installation, update, recovery, and removal preflight | [Phase 20](docs/PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md) |
| Final macOS release decision and publication boundary | [Phase 21](docs/PHASE_21_FINAL_MACOS_RELEASE_GATE.md) |
| Contribution, roadmap, and upstream decision | [Contributing](CONTRIBUTING.md), [Roadmap](docs/ROADMAP.md), [Upstream synchronization](docs/UPSTREAM_SYNC.md) |

## Releases, roadmap, license, and attribution

`0.1.0-rc.1` is a proposal only. Stable publication is blocked by missing
enforcement, controlled traffic evidence, a soak, performance baseline,
installation/recovery evidence, Intel macOS validation, and authorized Windows
validation. Phase 20 also confirms there is no approved distribution channel,
signing identity, artifact, notarization, or isolated-account artifact
validation. Do not create a tag or GitHub Release without explicit approval.
See [Release](docs/RELEASE.md), [release-candidate record](docs/RELEASE_CANDIDATE.md),
[Phase 21 final gate](docs/PHASE_21_FINAL_MACOS_RELEASE_GATE.md), and
[Roadmap](docs/ROADMAP.md).

Claude Watch is licensed under the [MIT License](LICENSE). This fork preserves
the original project and contributor attribution. Its verified upstream
relationship and current synchronization decision are recorded in
[Upstream synchronization](docs/UPSTREAM_SYNC.md).

---

<div dir="rtl">

## فارسی

Claude Watch یک پایشگر تعاملی ترمینال برای فرایندهای پشتیبانی‌شدهٔ Claude Desktop در macOS و Windows است. این ابزار شواهد محافظه‌کارانهٔ محلیِ VPN و مسیر را جمع‌آوری می‌کند، سیاست زمانی فعلی پروژه را اعمال می‌کند و فقط برای هویت‌های محلیِ تأییدشده، مسیر توقف محدود و بازاعتبارسنجی‌شده دارد.

> این ابزار kill switch شبکه نیست. قانون فایروال نصب نمی‌کند، ترافیک برنامه را به VPN متصل نمی‌کند، مسیر DNS یا ترافیک برنامه را اثبات نمی‌کند، در فاصله‌های میان پایش از ترافیک جلوگیری نمی‌کند و اتصال بدون نشت را تضمین نمی‌کند. پیش از اتکا برای حریم خصوصی یا امنیت، [SECURITY.md](SECURITY.md) را بخوانید.

### هدف و کاربرد پشتیبانی‌شده

هدف ابزار این است که یک فرایند محلی Claude Desktop با هویت مشخص را تا زمانی که سیاست فعلی، شواهد تازه و هم‌بسته با مسیر VPN و در صورت فعال بودن وضعیت زمانی مورد انتظار را ندارد، بسته نگه دارد. این ابزار سرویس VPN، محصول اعمال ترافیک، سرویس پس‌زمینه، عامل تله‌متری یا به‌روزرسان خودکار نیست.

در macOS هدف پشتیبانی‌شده فقط bundle محلی `/Applications/Claude.app` با شناسهٔ `com.anthropic.claudefordesktop`، امضای معتبر Apple-rooted و Team ID مشاهده‌شدهٔ Anthropic یعنی `Q6L2SF6YDW` است. فقط executable اصلی و چهار helper مشاهده‌شدهٔ Electron با والدِ تأییدشده مجاز هستند. در Windows نیز فقط `Claude.exe` در مسیر دقیق ریشهٔ بستهٔ AppX/MSIX با نام `Claude_pzs8sxrjxfjjc` که `Get-AppxPackage` برمی‌گرداند، هدف پشتیبانی‌شده است.

نام‌ها، آرگومان‌ها، shellها، Node.js، Claude Code/CLI، runtimeهای عمومی، bundleهای جابه‌جا یا سفارشی، helperهای بی‌والد، metadata ناخوانا و هویت‌های تأییدنشده هدف نیستند. این محدودیت احتمال توقف اشتباه را کاهش می‌دهد، اما race ناشی از polling یا PID reuse را کاملاً حذف نمی‌کند.

### وضعیت فعلی قابلیت‌ها

| قابلیت | وضعیت | معنا |
| --- | --- | --- |
| شناسایی فرایند و توقف محدود | IMPLEMENTED | بررسی هویت تازه پیش از توقف انجام می‌شود و برای مسیر آن fixture وجود دارد. |
| مشاهدهٔ VPN و مسیر | IMPLEMENTED | tunnel انتخابی باید هم‌بستگی آدرس و default route داشته باشد؛ نام profile/interface فقط CANDIDATE است. |
| تشخیص اتصال | IMPLEMENTED, limited | فقط macOS، وابسته به مسیر و محدود است؛ مجوز اجرای Claude یا اثبات حفاظت نیست. |
| invalidation چرخهٔ شبکه | IMPLEMENTED, limited | رویداد شبکه/sleep شواهد قدیمی را باطل می‌کند؛ سیگنال شبکهٔ مورد اعتماد نیست. |
| خلاصهٔ پیکربندی DNS | IMPLEMENTED, limited | مشاهدهٔ شمارشی است و شاهد DNS flow نیست. |
| اعمال شبکه | UNAVAILABLE | Network Extension یا WFP adapter متعلق به محصول وجود ندارد. |
| اعتبارسنجی DNS leak و application flow | UNAVAILABLE | adapter معتبر برای مشاهدهٔ flow زنده وجود ندارد. |
| پایش Public IP و کیفیت | DISABLED / UNAVAILABLE | مدل قطعی وجود دارد، اما worker فعال به‌سبب نبود enforcement مسدود است. |
| انتشار پایدار | BLOCKED | [Release](docs/RELEASE.md) را ببینید. |

شاهد مسیر `VERIFIED` فقط می‌گوید که مشاهده‌های محلی route/interface برای همان generation از کنترل‌های پیاده‌سازی‌شده عبور کرده‌اند. این وضعیت server VPN، Public IP، رفتار DNS، ترافیک برنامه، نبود مسیرهای اختصاصی‌تر یا اعمال شبکه را اثبات نمی‌کند.

### شواهد پلتفرم، runtime و VPN

پیاده‌سازی، macOS با source سازگار با Bash 3.2 و Windows 10/11 با Windows PowerShell 5.1 را هدف می‌گیرد. تنها شاهد محلیِ ثبت‌شده macOS 27.2.1 روی Apple silicon (`arm64`) با Bash 3.2.57 و مربوط به بررسی‌های قطعیِ امن است. اجرای macOS Intel و Windows، `NOT RUN` است و اعتبارسنجی Windows خارج از دامنهٔ مجاز فعلی است. برای OpenVPN، WireGuard، IKEv2، Tailscale، proxy، IPv4-only، IPv6-only یا multi-tunnel ادعای سازگاری زنده وجود ندارد. [Compatibility](docs/COMPATIBILITY.md) و [Testing](docs/TESTING.md) را ببینید.

### نصب و پیکربندی اولیه

فورک canonical را clone کنید؛ Finder launcher کپی‌شده را اجرا نکنید:

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh 'Claude Watch.command'
```

مسیر macOS از `ps`، `scutil`، `netstat`، `codesign`، `systemsetup` و `/usr/libexec/PlistBuddy` استفاده می‌کند و lifecycle observer اختیاری به `clang` سیستم نیاز دارد. مسیر Windows به Windows PowerShell 5.1 و cmdletهای AppX و شبکه نیاز دارد. installer، package، app notarized یا artifact انتشار امضاشده‌ای منتشر نشده است.

### استفاده و کنترل‌ها

فقط زمانی monitor تعاملی را اجرا کنید که می‌پذیرید ممکن است فرایند محلیِ پشتیبانی‌شدهٔ Claude Desktop را متوقف کند و برای تغییر time zone درخواست elevation بدهد:

```bash
./claude-watch.sh
./claude-watch.sh --no-timezone
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -NoTimeZone
```

`--no-timezone` / `-NoTimeZone` فقط مدیریت time zone را در همان session غیرفعال می‌کند و سیاست فرایندی مبتنی بر VPN را غیرفعال نمی‌کند. `-ExecutionPolicy Bypass` نیز فقط بر همان اجرای PowerShell اثر دارد. در حال اجرا، `k` توقف تأییدشده درخواست می‌کند، `t` وضعیت هدف New York را آماده می‌کند، `i` در نبود فرایند تأییدشده Iran hold را درخواست می‌کند و `x`، `q` یا Ctrl-C خارج می‌شود. سیاست پیش‌فرض، پیش از اجازهٔ Claude به route evidence تازه و `VERIFIED` نیاز دارد و در غیر این صورت Tehran (`Asia/Tehran`) را حفظ می‌کند. تغییر time zone ممکن است credential مدیر/UAC بخواهد و با وضعیت مشاهده‌شدهٔ سیستم بازبینی می‌شود.

### پیکربندی، امنیت و حریم خصوصی

پیکربندی هنگام شروع از متغیرهای محیطی `CLAUDE_WATCH_*` خوانده می‌شود و مقدار نامعتبر validation را متوقف می‌کند. مقادیر اصلی شامل refresh دوثانیه‌ای، freshness پنج‌ثانیه‌ای، interval سی‌ثانیه‌ای diagnostic/quality، غیرفعال بودن public-IP و quality monitoring و اجباری بودن شاهد IPv6 در macOS است. `enabled` برای public-IP یا quality فقط مقدار پذیرفته‌شده است؛ نبود adapter enforcement باعث می‌شود worker فعال همچنان unavailable باشد و probeهای DNS/HTTP/ICMP آغاز نشوند.

برای رفع ابهام tunnel، فقط پس از شناسایی مستقل آن، interface را صریح تعیین کنید:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

این انتخاب فقط شاهد route است و tunnel ایجاد یا حفاظت نمی‌کند و ترافیک Claude را اثبات نمی‌کند. مشاهدهٔ read-only فرایند، route و DNS configuration در حد مجاز سیستم‌عامل با مجوز کاربر عادی انجام می‌شود. این نسخه daemon، helper privileged، system extension، firewall rule، VPN profile، packet capture، network policy پایدار، telemetry یا automatic update نصب نمی‌کند. جزئیات در [Configuration](docs/CONFIGURATION.md)، [SECURITY.md](SECURITY.md) و [Architecture](docs/ARCHITECTURE.md) آمده است.

### رفع اشکال، update و حذف

`NETWORK ENFORCEMENT: UNAVAILABLE` وضعیت صادقانه و مورد انتظار است، نه پیکربندی نادرست. اگر VPN routing تأیید نمی‌شود، tunnel مورد نظر، آدرس و شاهد route را بررسی کنید؛ در چند candidate، interface/index درست را صریحاً تعیین کنید یا وضعیت fail-closed را حفظ کنید. برای workaround، PF، firewall یا rule ابزارهای VPN دیگر اضافه نکنید.

اجرای عادی Finder offline است و clone، pull، تغییر remote، حذف فایل، تغییر permission یا اجرای کد دانلودشده انجام نمی‌دهد. update جداگانه به checkout تمیز روی `main` و full SHA مستقلِ بررسی‌شده نیاز دارد:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

فقط fast-forward به همان commit دقیق در `origin/main` پذیرفته می‌شود و revision قبلی در `refs/claude-watch/last-known-good` می‌ماند. SHA و HTTPS، source را authenticate نمی‌کنند. برای بازیابی و حذف امن، [Installation](docs/INSTALLATION.md) و [Troubleshooting](docs/TROUBLESHOOTING.md) را دنبال کنید.

### تست، توسعه و انتشار

برای اعتبارسنجی از بررسی‌های deterministic استفاده کنید، نه اجرای monitor تعاملی:

```bash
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

workflow سازگاری، syntax قابل‌حمل Bash، fixtureهای core/launcher، enforcement-readiness، Phase 09 lab-readiness، self-test و documentation check را در Linux اجرا می‌کند. fixture مربوط به lifecycle observer فقط macOS است و جداگانه gate شده است. CI جایگزین اعتبارسنجی macOS یا Windows نیست. `0.1.0-rc.1` فقط proposal است؛ انتشار پایدار به‌دلیل نبود enforcement، controlled traffic evidence، soak، performance baseline، شواهد installation/recovery، اعتبارسنجی macOS Intel، اعتبارسنجی مجاز Windows و نبود approval کانال توزیع، identity امضا، artifact/notarization و validation artifact در حساب ایزوله مسدود است. بدون تأیید صریح tag یا GitHub Release نسازید.

### نقشهٔ مستندات

| موضوع | مرجع |
| --- | --- |
| مدل امنیت و گزارش آسیب‌پذیری | [SECURITY.md](SECURITY.md) |
| معماری و قواعد مهندسی | [Architecture](docs/ARCHITECTURE.md)، [Development](docs/DEVELOPMENT.md) |
| مقادیر پیکربندی و محدودیت‌ها | [Configuration](docs/CONFIGURATION.md) |
| نصب، update، recovery و حذف | [Installation](docs/INSTALLATION.md) |
| استفادهٔ روزمره و تصمیم‌های ایمن | [Practical user guide](docs/USER_GUIDE.md) |
| سازگاری و شواهد تست | [Compatibility](docs/COMPATIBILITY.md)، [Testing](docs/TESTING.md) |
| تشخیص عملیاتی | [Troubleshooting](docs/TROUBLESHOOTING.md) |
| گیت‌های انتشار | [Release](docs/RELEASE.md)، [Release candidate](docs/RELEASE_CANDIDATE.md) |
| مرز شواهد اعمال ترافیک macOS | [Phase 17](docs/PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md) |
| شواهد سازگاری، پایداری، عملکرد و امنیت macOS | [Phase 19](docs/PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md) |
| preflight توزیع، نصب، update، recovery و حذف macOS | [Phase 20](docs/PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md) |
| تصمیم نهایی انتشار macOS و مرز publication | [Phase 21](docs/PHASE_21_FINAL_MACOS_RELEASE_GATE.md) |
| مشارکت، roadmap و upstream | [Contributing](CONTRIBUTING.md)، [Roadmap](docs/ROADMAP.md)، [Upstream synchronization](docs/UPSTREAM_SYNC.md) |

Claude Watch تحت [MIT License](LICENSE) منتشر می‌شود. این فورک attribution پروژه و contributorهای اصلی را حفظ می‌کند.

</div>
