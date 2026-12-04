# Practical user guide

This is the shortest path to using Claude Watch safely. It complements the
reference documents; it does not add a protection claim beyond the
implementation.

## Mental model

Think of Claude Watch as a conservative local gate for one narrowly identified
Claude Desktop installation:

1. It checks whether a supported local Claude Desktop process is present.
2. It collects local VPN/route observations.
3. Only a fresh `VERIFIED` route observation can allow that process under the
   existing policy; every other state is restrictive for the process-stop path.
4. It can also maintain the project's time-zone policy when that option is not
   disabled.

It does not control packets. `VERIFIED` is route evidence, not proof of a
working VPN tunnel, a public IP, DNS behavior, per-application traffic,
leak-free traffic, or a kill switch.

## Choose the right action

| Goal | Recommended action | Do not infer |
| --- | --- | --- |
| Understand the project safely | Read this guide and run deterministic checks. | That tests inspect or protect current network traffic. |
| Start the monitor | Run `./claude-watch.sh` only when you accept its local process/time-zone side effects. | That it installs network enforcement. |
| Avoid a time-zone prompt for one session | Run `./claude-watch.sh --no-timezone`. | That VPN-based process policy is disabled. |
| Test code changes | Run the non-interactive commands below. | That an interactive run is a test. |
| Update a checkout | Use the explicit pinned launcher update after independent commit review. | That HTTPS or a SHA authenticates code. |

## Before starting the monitor

1. Use the canonical clone and confirm that you are on `main`.
2. Close or save work in Claude Desktop: a supported process can be stopped
   when the policy is restrictive.
3. Confirm you understand the current release is not network enforcement.
4. If a time-zone change is unacceptable, use `--no-timezone` for that one
   session.
5. Do not pass unsupported arguments. The documented Bash options are only
   `--self-test` and `--no-timezone`; there is no `--help` option.

## Everyday macOS use

```bash
git status --short --branch
./claude-watch.sh
```

The monitor is interactive. Its controls are:

| Key | Action | Safety boundary |
| --- | --- | --- |
| `k` | Request a verified stop. | Only a currently verified supported target is eligible. |
| `t` | Prepare the New York target state. | May request administrator authorization for time-zone change. |
| `i` | Request the Iran hold state when no confirmed target runs. | Does not protect network traffic. |
| `x`, `q`, Ctrl-C | Exit. | Stops the monitor; it does not roll back an already changed time zone. |

When the monitor prints `NETWORK ENFORCEMENT: UNAVAILABLE`, it is operating
honestly: no product-owned traffic filter exists. Do not compensate by adding
PF, firewall, or VPN-vendor rules as if they were a validated project feature.

## Reading common states

| Displayed state | Plain meaning | Safe next step |
| --- | --- | --- |
| `VPN: Routing not verified` | Required fresh route correlation is absent or ambiguous. | Keep the restrictive state; inspect the intended tunnel and route. |
| `NETWORK ENFORCEMENT: UNAVAILABLE` | No validated packet-level adapter is installed. | Do not make a protection or leak-free claim. |
| `DNS LEAK VERIFICATION: UNAVAILABLE` | No DNS-flow observer exists. | Treat DNS leak status as unknown. |
| `APPLICATION TRAFFIC PATH: UNAVAILABLE` | No per-process flow observer exists. | Do not infer Claude traffic uses the tunnel. |
| `PUBLIC IP MONITORING: disabled/unavailable` | Active public-IP work is intentionally gated. | Do not enable it expecting a request to run. |
| `CONNECTION QUALITY: disabled/unavailable` | Active ICMP work is intentionally gated. | Do not use it as VPN or policy evidence. |

## Configuration without surprises

Leave defaults in place unless you understand the specific setting. The safest
common adjustment is selecting a known tunnel only when several candidates make
route observation ambiguous:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

This only chooses an observation candidate; it does not create a VPN, route
traffic, or block traffic. For every supported setting, default, boundary, and
platform difference, use [Configuration](CONFIGURATION.md).

## Safe verification commands

These commands are the supported way to validate the repository without
starting the monitor's interactive loop:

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

They use fixtures and mocks. They do not prove live VPN behavior, traffic
protection, DNS behavior, installation readiness, Intel macOS support, or
Windows execution.

## Update, recovery, and removal

Normal Finder launch is offline. The explicit update form is:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

It requires a clean canonical `main` checkout, fetches only `origin/main`,
allows only the supplied exact fast-forward revision, and saves the previous
revision at `refs/claude-watch/last-known-good`. Review that revision in a
separate worktree before choosing a rollback. Exit with `x`, `q`, or Ctrl-C;
the repository has no installed service or network policy to remove.

## When to stop and ask

Stop rather than guessing when the intended VPN is ambiguous, time-zone
elevation is unexpected, the checkout is rejected by the launcher, a command
reports configuration error, or a security conclusion depends on live traffic.
Use [Troubleshooting](TROUBLESHOOTING.md), [Security](../SECURITY.md), and
[Release](RELEASE.md) for the detailed boundary and remaining gates.

---

<div dir="rtl">

## فارسی

این راهنما ساده‌ترین مسیر استفادهٔ ایمن از Claude Watch است و در کنار اسناد مرجع قرار می‌گیرد؛ ادعای حفاظتی فراتر از پیاده‌سازی ایجاد نمی‌کند.

### مدل ذهنی

Claude Watch را یک gate محلی و محافظه‌کار برای یک نصب دقیق Claude Desktop بدانید:

1. وجود فرایند محلیِ پشتیبانی‌شده را بررسی می‌کند.
2. مشاهده‌های محلی VPN و route را جمع می‌کند.
3. فقط route observation تازهٔ `VERIFIED` در سیاست فعلی اجازهٔ فرایند می‌دهد؛ همهٔ وضعیت‌های دیگر برای مسیر process-stop محدودکننده‌اند.
4. اگر غیرفعال نشده باشد، policy time zone پروژه را نیز نگه می‌دارد.

این ابزار packet را کنترل نمی‌کند. `VERIFIED` فقط route evidence است، نه اثبات tunnel سالم، public IP، DNS، ترافیک همان برنامه، نبود نشت یا kill switch.

### انتخاب اقدام درست

| هدف | اقدام پیشنهادی | برداشت نادرست ممنوع |
| --- | --- | --- |
| شناخت ایمن پروژه | این راهنما را بخوانید و تست‌های deterministic را اجرا کنید. | تست‌ها ترافیک فعلی شبکه را بررسی یا محافظت می‌کنند. |
| شروع monitor | فقط با پذیرش side effect فرایند/time zone، `./claude-watch.sh` را اجرا کنید. | ابزار enforcement شبکه نصب می‌کند. |
| حذف time-zone prompt در یک session | `./claude-watch.sh --no-timezone` را اجرا کنید. | process policy مبتنی بر VPN غیرفعال می‌شود. |
| تست تغییر کد | commandهای non-interactive پایین را اجرا کنید. | اجرای interactive یک تست محسوب می‌شود. |
| update checkout | فقط update pinned launcher پس از review مستقل commit. | HTTPS یا SHA source را authenticate می‌کند. |

### پیش از شروع monitor

1. از clone canonical و شاخهٔ `main` استفاده کنید.
2. کار باز در Claude Desktop را ذخیره یا ببندید؛ در حالت restrictive، فرایند پشتیبانی‌شده ممکن است متوقف شود.
3. بدانید این نسخه network enforcement نیست.
4. اگر تغییر time zone قابل‌قبول نیست، فقط برای همان session از `--no-timezone` استفاده کنید.
5. argument پشتیبانی‌نشده ندهید. گزینه‌های Bash فقط `--self-test` و `--no-timezone` هستند؛ `--help` وجود ندارد.

### استفادهٔ روزمره در macOS

```bash
git status --short --branch
./claude-watch.sh
```

`k` توقف تأییدشده درخواست می‌کند، `t` وضعیت New York را آماده می‌کند، `i` در نبود target تأییدشده Iran hold می‌خواهد و `x`، `q` یا Ctrl-C خارج می‌شود. `t` ممکن است برای تغییر time zone authorization مدیر بخواهد. خروج از monitor تغییر time zone قبلی را rollback نمی‌کند.

`NETWORK ENFORCEMENT: UNAVAILABLE` یعنی traffic filter متعلق به محصول وجود ندارد. PF، firewall یا rule سرویس VPN دیگر را به‌عنوان قابلیت اعتبارسنجی‌شدهٔ پروژه اضافه نکنید.

### خواندن وضعیت‌های رایج

| وضعیت | معنی ساده | گام ایمن بعدی |
| --- | --- | --- |
| `VPN: Routing not verified` | route correlation تازه وجود ندارد یا مبهم است. | حالت restrictive را حفظ و tunnel/route موردنظر را بررسی کنید. |
| `NETWORK ENFORCEMENT: UNAVAILABLE` | adapter معتبر packet-level نصب نیست. | ادعای protection یا نبود نشت نکنید. |
| `DNS LEAK VERIFICATION: UNAVAILABLE` | DNS-flow observer وجود ندارد. | DNS leak را نامعلوم بدانید. |
| `APPLICATION TRAFFIC PATH: UNAVAILABLE` | per-process flow observer وجود ندارد. | عبور ترافیک Claude از tunnel را نتیجه نگیرید. |
| `PUBLIC IP MONITORING: disabled/unavailable` | کار فعال public-IP عمداً gated است. | با انتظار اجرای request آن را enabled نکنید. |
| `CONNECTION QUALITY: disabled/unavailable` | کار فعال ICMP عمداً gated است. | از آن برای VPN یا policy evidence استفاده نکنید. |

### پیکربندی و تست امن

defaults را بدون نیاز تغییر ندهید. تنها تنظیم رایج و ایمن، انتخاب tunnel شناخته‌شده در زمان ابهام چند candidate است:

```bash
CLAUDE_WATCH_VPN_INTERFACE=utun4 ./claude-watch.sh --no-timezone
```

این کار فقط candidate observation را انتخاب می‌کند؛ VPN نمی‌سازد، ترافیک را route نمی‌کند و آن را مسدود نمی‌کند. همهٔ تنظیمات در [Configuration](CONFIGURATION.md) است. برای اعتبارسنجی repository، فقط commandهای deterministic بخش انگلیسی را اجرا کنید. آن‌ها VPN زنده، traffic protection، DNS، readiness نصب، macOS Intel یا Windows را اثبات نمی‌کنند.

### update، recovery و زمان توقف

Finder launch عادی offline است. update صریح به checkout canonical و تمیز `main` و full SHA بررسی‌شده نیاز دارد؛ revision قبلی در `refs/claude-watch/last-known-good` حفظ می‌شود. پیش از rollback، آن revision را در worktree جداگانه ببینید. با `x`، `q` یا Ctrl-C خارج شوید؛ service یا network policy نصب‌شده‌ای برای حذف وجود ندارد.

در ابهام VPN، elevation غیرمنتظره، ردشدن checkout توسط launcher، configuration error یا هر نتیجهٔ امنیتی وابسته به ترافیک زنده، توقف کنید و از [Troubleshooting](TROUBLESHOOTING.md)، [Security](../SECURITY.md) و [Release](RELEASE.md) استفاده کنید.

</div>
