# Installation, update, recovery, and removal

## Supported source checkout

The Finder launcher accepts only a non-symlink checkout of the canonical fork
on `main` with a single origin URL, tracked entry points, user ownership, and
non-group/world-writable paths. Clone the fork rather than copying the
`.command` file:

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh 'Claude Watch.command'
```

On macOS, the Bash entry point expects the supplied Bash-compatible source and
uses system tools such as `ps`, `scutil`, `netstat`, `codesign`, `systemsetup`,
and `/usr/libexec/PlistBuddy`. The optional lifecycle observer needs the system
`clang` and macOS frameworks. On Windows, use Windows PowerShell 5.1 and the
network/AppX cmdlets documented in the source. No package, installer,
notarized app, or signed release artifact is currently published.

## Initial run

Run the monitor only when you understand that it can stop a verified local
Claude Desktop target and may request time-zone elevation:

```bash
./claude-watch.sh
```

To omit time-zone handling for this session only:

```bash
./claude-watch.sh --no-timezone
```

On Windows:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1
```

`-ExecutionPolicy Bypass` applies only to that PowerShell process. It does not
change machine policy. Windows execution has not been validated in the current
authorized scope; see [Compatibility](COMPATIBILITY.md).

## Explicit update and recovery

Normal Finder launch is offline and never clones, pulls, changes remotes,
deletes files, changes permissions, or executes a downloaded revision. An
update is a separate command; it requires a clean `main` checkout and the
exact full 40-character commit SHA that was independently reviewed:

```bash
./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>
```

The launcher fetches only `origin/main`, permits only a pinned fast-forward,
and writes the previous commit to `refs/claude-watch/last-known-good`. A SHA
and HTTPS do not authenticate source code; this repository currently provides
no signed release or provenance attestation.

To inspect the saved revision without moving the current branch:

```bash
git worktree add ../claude-watch-recovery refs/claude-watch/last-known-good
```

Do not reset the active checkout as an automatic rollback. Review the recovery
worktree and choose a rollback only as a separate operator decision.

## Removal

Exit the monitor with `x`, `q`, or Ctrl-C. The current release installs no
daemon, launch agent, system extension, firewall rule, VPN profile, packet
capture, persistent network policy, or telemetry. To remove the source
checkout, first retain any local work you need, then delete that specific clone
using your normal file-management workflow. Do not use a broad recursive
deletion command based on an ambiguous path.

---

<div dir="rtl">

## فارسی

### clone و پیش‌نیازها

Finder launcher فقط checkout غیر-symlink از fork canonical روی `main`، با origin یکتا، entry pointهای tracked، مالکیت کاربر و permission غیرگروهی/غیرعمومی را می‌پذیرد. ابتدا clone کنید:

```bash
git clone https://github.com/amirrezashf/claude-watch.git
cd claude-watch
chmod +x claude-watch.sh 'Claude Watch.command'
```

macOS به ابزارهای سیستمی `ps`، `scutil`، `netstat`، `codesign`، `systemsetup` و `/usr/libexec/PlistBuddy` نیاز دارد و observer اختیاری به `clang` نیاز دارد. Windows هدف Windows PowerShell 5.1 و cmdletهای AppX/network است. installer، package، app notarized یا artifact امضاشده موجود نیست.

### اجرا، update و حذف

اجرای `./claude-watch.sh` ممکن است Claude تأییدشده را متوقف کند و elevation time zone بخواهد. `./claude-watch.sh --no-timezone` فقط همان بخش را برای همان session غیرفعال می‌کند. در Windows از دستور PowerShell ثبت‌شده در بخش انگلیسی استفاده کنید؛ Windows در scope فعلی validate نشده است.

اجرای عادی Finder offline است و clone/pull/remotes/permissions/files را تغییر نمی‌دهد. update فقط با checkout تمیز روی `main` و full SHA مستقلِ بررسی‌شده مجاز است: `./Claude\ Watch.command --update <trusted-full-40-character-commit-sha>`. فقط fast-forward دقیق `origin/main` پذیرفته می‌شود و revision قبلی در `refs/claude-watch/last-known-good` می‌ماند. SHA یا HTTPS authentication source نیست. برای بررسی revision ذخیره‌شده، worktree جداگانه بسازید؛ rollback active branch خودکار نیست.

با `x`، `q` یا Ctrl-C خارج شوید. این نسخه daemon، launch agent، system extension، firewall rule، VPN profile، packet capture، persistent policy یا telemetry نصب نمی‌کند. برای حذف، پس از حفظ کارهای محلی فقط همان clone مشخص را حذف کنید.

</div>
