# Troubleshooting and safe recovery

## The monitor says VPN routing is not verified

This is fail-closed behavior. Confirm that the intended VPN is connected and
that its tunnel has an assigned address and the relevant default-route evidence.
If more than one candidate tunnel is present, choose one explicitly with
`CLAUDE_WATCH_VPN_INTERFACE` on macOS or
`CLAUDE_WATCH_VPN_INTERFACE_INDEX` on Windows. Do not treat an interface name,
profile name, public IP, or a successful web request as proof of protected
Claude traffic.

## `NETWORK ENFORCEMENT: UNAVAILABLE`

This is expected in the current release. No product-owned network extension or
Windows Filtering Platform adapter is installed. The monitor is not a network
kill switch and cannot prove DNS-leak absence or application-flow traversal.
Do not attempt to add PF, firewall, VPN-product, or third-party rules as a
workaround; they are outside this repository's validated design.

## Time-zone prompt or failure

Time-zone changes can require macOS administrator credentials or Windows UAC.
The monitor rechecks the actual time zone after an attempted change. If a
change is declined or cannot be verified, Claude remains blocked by the
time-zone policy; retry only after resolving the operating-system permission
issue. `--no-timezone` / `-NoTimeZone` disables only time-zone handling for
that monitor session, not the VPN-based process policy.

## Finder launcher rejects the checkout

The launcher deliberately rejects a copied file, symlinked path, detached
HEAD, dirty update state, unexpected/ambiguous origin, unsafe ownership or
permissions, or untracked entry points. Clone the canonical fork again or
repair the specific condition. Do not alter remotes or permissions merely to
make the launcher pass. For an update, use the explicit pinned procedure in
[Installation](INSTALLATION.md).

## Configuration error

Unset the recently changed `CLAUDE_WATCH_*` variable and retry. Validate timing
relationships, endpoint syntax, IP family, enum values, and threshold ordering
against [Configuration](CONFIGURATION.md). Configuration is read only at
startup, so restart after correcting it.

## Safe diagnostics

Use deterministic checks rather than the interactive monitor:

```bash
bash -n ./lib/claude-watch-core.sh
bash -n ./lib/claude-watch-launcher.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./tests/bash/test-launcher.sh
bash ./claude-watch.sh --self-test
```

These checks do not establish live traffic behavior. For remaining known
limitations and release gates, see [Release](RELEASE.md) and
[Phase 13](PHASE_13_QA_SECURITY_RELIABILITY.md).

---

<div dir="rtl">

## فارسی

اگر monitor می‌گوید VPN routing تأیید نشده است، این fail-closed behavior است. tunnel مورد نظر، assigned address و default-route evidence را بررسی کنید. با چند candidate، `CLAUDE_WATCH_VPN_INTERFACE` در macOS یا `CLAUDE_WATCH_VPN_INTERFACE_INDEX` در Windows را فقط برای انتخاب صریح به‌کار ببرید. نام interface/profile، public IP یا وب‌درخواست موفق، ترافیک محافظت‌شدهٔ Claude را اثبات نمی‌کند.

`NETWORK ENFORCEMENT: UNAVAILABLE` در نسخهٔ فعلی مورد انتظار است؛ adapter متعلق به محصول وجود ندارد. PF، firewall یا rule ابزار VPN دیگر را به‌عنوان workaround اضافه نکنید. اگر time zone prompt یا failure رخ داد، permission سیستم‌عامل را حل و سپس retry کنید؛ `--no-timezone` / `-NoTimeZone` فقط time-zone handling را غیرفعال می‌کند.

launcher عمداً copied file، symlink، detached HEAD، worktree کثیف برای update، origin مبهم، ownership/permission ناامن یا entry point untracked را رد می‌کند. برای diagnostic از تست‌های deterministic بخش انگلیسی استفاده کنید، نه monitor تعاملی. تغییر environment نیازمند restart است؛ مقدار را با [Configuration](CONFIGURATION.md) تطبیق دهید.

</div>
