# Contributing

Thank you for improving Claude Watch. This repository is a safety-sensitive
terminal monitor, so changes must preserve its fail-closed boundaries.

## Before changing code

1. Read [AGENTS.md](AGENTS.md), [Architecture](docs/ARCHITECTURE.md),
   [Security](SECURITY.md), and [Testing](docs/TESTING.md).
2. Work from a current branch of this fork. Do not modify the upstream
   repository.
3. Keep changes narrow. Do not add telemetry, privileged services, automatic
   updates, firewall rules, remote-code execution, or network enforcement
   without a separately approved design and security review.

## Development workflow

Use Bash 3.2-compatible syntax in the macOS path and Windows PowerShell 5.1
syntax in the Windows path. Put parsing and policy logic in deterministic
helpers; keep platform side effects in small wrappers that tests can replace.
Add fixtures before changing process enumeration, termination, route/VPN,
network, time-zone, or lifecycle behavior.

Run the applicable commands from [Testing](docs/TESTING.md). The normal
interactive monitor must not be used as a test: it can inspect local state,
start an observer, stop a verified Claude Desktop process, and request a
time-zone change. Windows execution is outside the current authorized scope;
do not add a Windows CI job or report Windows checks as run without an
authorized host.

## Documentation and review

Update the two language sections in `README.md` and the relevant active guide
under `docs/` whenever user-visible behavior, safety boundaries, configuration,
compatibility, or validation evidence changes. Mark untested capabilities as `NOT RUN`,
`BLOCKED`, or `UNAVAILABLE`; do not infer a security guarantee from fixture or
route evidence.

Use focused Conventional Commit messages where practical. Before opening a
pull request, review the staged diff for credentials, captures, logs, generated
files, and unrelated edits. Describe the changed behavior, security impact,
tests actually run, platform limits, and any deferred upstream changes.

## Reporting vulnerabilities

Do not open a public issue for a suspected vulnerability. Follow
[SECURITY.md](SECURITY.md).

---

<div dir="rtl">

## فارسی

از بهبود Claude Watch استقبال می‌شود، اما این مخزن با مرزهای fail-closed کار می‌کند و هر تغییر باید آن‌ها را حفظ کند.

### پیش از تغییر

1. [AGENTS.md](AGENTS.md)، [Architecture](docs/ARCHITECTURE.md)، [SECURITY.md](SECURITY.md) و [Testing](docs/TESTING.md) را بخوانید.
2. روی شاخه‌ای به‌روز از همین fork کار کنید و upstream را تغییر ندهید.
3. telemetry، سرویس privileged، update خودکار، firewall rule، remote-code execution یا network enforcement را بدون design و security review مستقل اضافه نکنید.

### گردش توسعه

مسیر macOS باید با Bash 3.2 و مسیر Windows با Windows PowerShell 5.1 سازگار بماند. parsing و policy را deterministic نگه دارید، side effectها را در wrapperهای کوچک قابل جایگزینی در تست قرار دهید و پیش از تغییر process، termination، route/VPN، network، time zone یا lifecycle fixture اضافه کنید.

دستورهای [Testing](docs/TESTING.md) را اجرا کنید. monitor تعاملی ابزار تست نیست: ممکن است state محلی را بررسی کند، observer آغاز کند، Claude Desktop تأییدشده را متوقف کند یا elevation تغییر time zone بخواهد. Windows در دامنهٔ مجاز فعلی اجرا نمی‌شود؛ CI Windows اضافه نکنید و نتیجهٔ اجرا نشده را PASS اعلام نکنید.

### مستندات و review

با تغییر رفتار کاربرمحور، مرز امنیتی، configuration، compatibility یا شواهد validation، هر دو بخش زبان در `README.md` و راهنمای فعال مرتبط زیر `docs/` را به‌روز کنید. وضعیت تست‌نشده را `NOT RUN`، `BLOCKED` یا `UNAVAILABLE` ثبت کنید و از fixture یا route evidence نتیجهٔ امنیتی نگیرید.

پیش از PR، diff staged را برای credential، capture، log، فایل تولیدی و تغییر نامرتبط بازبینی کنید. در PR رفتار تغییرکرده، اثر امنیتی، تست‌های واقعاً اجراشده، محدودیت پلتفرم و تصمیم‌های upstream را بنویسید. آسیب‌پذیری مشکوک را عمومی نکنید و [SECURITY.md](SECURITY.md) را دنبال کنید.

</div>
