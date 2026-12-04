<div dir="rtl">

# Claude Watch

[English](README.md)

Claude Watch یک پایشگر تعاملی ترمینال برای فرایندهای پشتیبانی‌شدهٔ Claude Desktop در macOS و Windows است. این ابزار شواهد محافظه‌کارانهٔ محلیِ VPN و مسیر را جمع‌آوری می‌کند، سیاست زمانی فعلی پروژه را اعمال می‌کند و فقط برای هویت‌های محلیِ تأییدشده، مسیر توقف محدود و بازاعتبارسنجی‌شده دارد.

> این ابزار kill switch شبکه نیست. قانون فایروال نصب نمی‌کند، ترافیک برنامه را به VPN متصل نمی‌کند، مسیر DNS یا ترافیک برنامه را اثبات نمی‌کند، در فاصله‌های میان پایش از ترافیک جلوگیری نمی‌کند و اتصال بدون نشت را تضمین نمی‌کند. پیش از اتکا برای حریم خصوصی یا امنیت، [SECURITY.md](SECURITY.md) را بخوانید.

## هدف و کاربرد پشتیبانی‌شده

هدف ابزار این است که یک فرایند محلی Claude Desktop با هویت مشخص را تا زمانی که سیاست فعلی، شواهد تازه و هم‌بسته با مسیر VPN و در صورت فعال بودن وضعیت زمانی مورد انتظار را ندارد، بسته نگه دارد. این ابزار سرویس VPN، محصول اعمال ترافیک، سرویس پس‌زمینه، عامل تله‌متری یا به‌روزرسان خودکار نیست.

در macOS هدف پشتیبانی‌شده فقط bundle محلی `/Applications/Claude.app` با شناسهٔ `com.anthropic.claudefordesktop`، امضای معتبر Apple-rooted و Team ID مشاهده‌شدهٔ Anthropic یعنی `Q6L2SF6YDW` است. فقط executable اصلی و چهار helper مشاهده‌شدهٔ Electron با والدِ تأییدشده مجاز هستند. در Windows نیز فقط `Claude.exe` در مسیر دقیق ریشهٔ بستهٔ AppX/MSIX با نام `Claude_pzs8sxrjxfjjc` که `Get-AppxPackage` برمی‌گرداند، هدف پشتیبانی‌شده است.

نام‌ها، آرگومان‌ها، shellها، Node.js، Claude Code/CLI، runtimeهای عمومی، bundleهای جابه‌جا یا سفارشی، helperهای بی‌والد، metadata ناخوانا و هویت‌های تأییدنشده هدف نیستند. این محدودیت احتمال توقف اشتباه را کاهش می‌دهد، اما race ناشی از polling یا PID reuse را کاملاً حذف نمی‌کند.

## وضعیت فعلی قابلیت‌ها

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

## شواهد پلتفرم، runtime و VPN

پیاده‌سازی، macOS با source سازگار با Bash 3.2 و Windows 10/11 با Windows PowerShell 5.1 را هدف می‌گیرد. تنها شاهد محلیِ ثبت‌شده macOS 27.2.1 روی Apple silicon (`arm64`) با Bash 3.2.57 و مربوط به بررسی‌های قطعیِ امن است. اجرای macOS Intel و Windows، `NOT RUN` است و اعتبارسنجی Windows خارج از دامنهٔ مجاز فعلی است. برای OpenVPN، WireGuard، IKEv2، Tailscale، proxy، IPv4-only، IPv6-only یا multi-tunnel ادعای سازگاری زنده وجود ندارد. [Compatibility](docs/COMPATIBILITY.md) و [Testing](docs/TESTING.md) را ببینید.

## نصب و پیکربندی اولیه

فورک canonical را clone کنید؛ Finder launcher کپی‌شده را اجرا نکنید:

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh 'Claude Watch.command'
```

مسیر macOS از `ps`، `scutil`، `netstat`، `codesign`، `systemsetup` و `/usr/libexec/PlistBuddy` استفاده می‌کند و lifecycle observer اختیاری به `clang` سیستم نیاز دارد. مسیر Windows به Windows PowerShell 5.1 و cmdletهای AppX و شبکه نیاز دارد. installer، package، app notarized یا artifact انتشار امضاشده‌ای منتشر نشده است.

## استفاده و کنترل‌ها

فقط زمانی monitor تعاملی را اجرا کنید که می‌پذیرید ممکن است فرایند محلیِ پشتیبانی‌شدهٔ Claude Desktop را متوقف کند و برای تغییر time zone درخواست elevation بدهد:

```bash
./claude-watch.sh
./claude-watch.sh --no-timezone
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -NoTimeZone
```

`--no-timezone` / `-NoTimeZone` فقط مدیریت time zone را در همان session غیرفعال می‌کند و سیاست فرایندی مبتنی بر VPN را غیرفعال نمی‌کند. `-ExecutionPolicy Bypass` نیز فقط بر همان اجرای PowerShell اثر دارد.

در حال اجرا، `k` توقف تأییدشده درخواست می‌کند، `t` وضعیت هدف New York را آماده می‌کند، `i` در نبود فرایند تأییدشده Iran hold را درخواست می‌کند و `x`، `q` یا Ctrl-C خارج می‌شود. سیاست پیش‌فرض، پیش از اجازهٔ Claude به route evidence تازه و `VERIFIED` نیاز دارد و در غیر این صورت Tehran (`Asia/Tehran`) را حفظ می‌کند. هدف New York در macOS، `America/New_York` و در Windows شناسهٔ متناظر Windows است. تغییر time zone ممکن است credential مدیر/UAC بخواهد و با وضعیت مشاهده‌شدهٔ سیستم بازبینی می‌شود.

## پیکربندی

پیکربندی هنگام شروع از متغیرهای محیطی `CLAUDE_WATCH_*` خوانده می‌شود و مقدار نامعتبر validation را متوقف می‌کند. مقادیر اصلی شامل refresh دوثانیه‌ای، freshness پنج‌ثانیه‌ای، interval سی‌ثانیه‌ای diagnostic/quality، غیرفعال بودن public-IP و quality monitoring و اجباری بودن شاهد IPv6 در macOS است. `enabled` برای public-IP یا quality فقط مقدار پذیرفته‌شده است؛ نبود adapter enforcement باعث می‌شود worker فعال همچنان unavailable باشد و probeهای DNS/HTTP/ICMP آغاز نشوند.

برای رفع ابهام tunnel، فقط پس از شناسایی مستقل آن، interface را صریح تعیین کنید:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

این انتخاب فقط شاهد route است و tunnel ایجاد یا حفاظت نمی‌کند و ترافیک Claude را اثبات نمی‌کند. defaults، تفاوت پلتفرم‌ها، constraints، endpointها، thresholdها و محدودیت‌های ایمنی در [Configuration](docs/CONFIGURATION.md) آمده است.

## مجوزها، حریم خصوصی و مرزهای امنیتی

مشاهدهٔ read-only فرایند، route و DNS configuration در حد مجاز سیستم‌عامل با مجوز کاربر عادی انجام می‌شود. تغییر time zone ممکن است elevation بخواهد. این نسخه daemon، helper privileged، system extension، firewall rule، VPN profile، packet capture، network policy پایدار، telemetry یا automatic update نصب نمی‌کند.

diagnostic در macOS در صورت عبور از gate می‌تواند درخواست محدود و وابسته به route به endpointهای پیکربندی‌شده بفرستد. workerهای public-IP و quality در نسخهٔ فعلی شروع نمی‌شوند. DNS configuration به شمارنده‌های درون‌حافظه‌ای تقلیل می‌یابد و ابزار ادعای مشاهدهٔ DNS flow یا ترافیک Claude ندارد. [SECURITY.md](SECURITY.md) و [Architecture](docs/ARCHITECTURE.md) را ببینید.

## رفع اشکال

`NETWORK ENFORCEMENT: UNAVAILABLE` وضعیت صادقانه و مورد انتظار است، نه پیکربندی نادرست. اگر VPN routing تأیید نمی‌شود، tunnel مورد نظر، آدرس و شاهد route را بررسی کنید؛ در چند candidate، interface/index درست را صریحاً تعیین کنید یا وضعیت fail-closed را حفظ کنید. برای workaround، PF، firewall یا rule ابزارهای VPN دیگر اضافه نکنید؛ این‌ها خارج از طراحی اعتبارسنجی‌شده هستند.

برای configuration، time zone و بازیابی launcher به [Troubleshooting](docs/TROUBLESHOOTING.md) رجوع کنید. برای تست، به‌جای اجرای monitor از بررسی‌های قطعی استفاده کنید.

## به‌روزرسانی، rollback و حذف

اجرای عادی Finder offline است و clone، pull، تغییر remote، حذف فایل، تغییر permission یا اجرای کد دانلودشده انجام نمی‌دهد. update جداگانه به checkout تمیز روی `main` و full SHA مستقلِ بررسی‌شده نیاز دارد:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

فقط fast-forward به همان commit دقیق در `origin/main` پذیرفته می‌شود و revision قبلی در `refs/claude-watch/last-known-good` می‌ماند. SHA و HTTPS، source را authenticate نمی‌کنند. پیش از هر rollback انتخاب‌شده توسط اپراتور، revision قبلی را در worktree جداگانه بررسی کنید. حذف، یعنی خروج از monitor و حذف همان source clone مشخص، پس از نگه‌داشتن کارهای لازم. جزئیات در [Installation](docs/INSTALLATION.md) است.

## تست و توسعه

بررسی‌های امن deterministic هستند و نباید monitor تعاملی را شروع کنند، فرایند واقعی را متوقف کنند، time zone/network را تغییر دهند، VPN بخواهند یا Finder launcher را اجرا کنند:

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

workflow سازگاری، syntax قابل‌حمل Bash، fixtureهای core/launcher، self-test و documentation check را در Linux اجرا می‌کند و جایگزین اعتبارسنجی macOS یا Windows نیست. [Testing](docs/TESTING.md)، [Development](docs/DEVELOPMENT.md) و [Contributing](CONTRIBUTING.md) را ببینید.

## انتشار، roadmap، مجوز و attribution

`0.1.0-rc.1` فقط proposal است. انتشار پایدار به‌دلیل نبود enforcement، controlled traffic evidence، soak، performance baseline، شواهد installation/recovery، اعتبارسنجی macOS Intel و اعتبارسنجی مجاز Windows مسدود است. بدون تأیید صریح tag یا GitHub Release نسازید. [Release](docs/RELEASE.md)، [release-candidate record](docs/RELEASE_CANDIDATE.md) و [Roadmap](docs/ROADMAP.md) را ببینید.

Claude Watch تحت [MIT License](LICENSE) منتشر می‌شود. این فورک attribution پروژه و contributorهای اصلی را حفظ می‌کند. رابطهٔ upstream تأییدشده و تصمیم همگام‌سازی فعلی در [Upstream synchronization](docs/UPSTREAM_SYNC.md) ثبت شده است.

</div>
