# Development

## Baseline and compatibility contract

Keep `/bin/bash` syntax compatible with Bash 3.2: no associative arrays, `mapfile`, `coproc`, or newer shell features. Keep PowerShell syntax and APIs compatible with Windows PowerShell 5.1; do not require PowerShell 7. The baseline source snapshot is fork `70b75fce94bd1f3523403db020820510e54b597e` and upstream `c2e587e4d61a62b835640058f15cb2b1d7b5707f`, audited on 2026-12-03.

The local Phase 01 host was macOS 27.2.1, arm64, `/bin/bash` 3.2.57, and Git 2.56.1. This is test evidence, not a promise of compatibility with every macOS release or CPU. Windows 10/11 and Windows PowerShell 5.1 are intended targets but were not locally executed in this phase.

## Safe local checks

```bash
bash -n ./lib/claude-watch-core.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./claude-watch.sh --self-test
```

Windows fixture commands are retained for a future, explicitly authorized Windows validation scope. Do not run them under the current project scope:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tests\windows\ClaudeWatch.Tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\claude-watch.ps1 -SelfTest
```

Do not run the monitor, Finder launcher, or an elevated time-zone command as a development check. Fixture tests replace process enumeration, VPN checks, termination, and retry sleeps; they must remain non-destructive.

## Official references

- [Apple: change date and time on Mac](https://support.apple.com/guide/mac-help/change-the-date-and-time-mchlp2996/mac) — user-facing time-zone behavior; privileged command behavior still needs platform testing.
- [Microsoft: Get-VpnConnection](https://learn.microsoft.com/en-us/powershell/module/vpnclient/get-vpnconnection?view=windowsserver2025-ps) and [Get-NetAdapter](https://learn.microsoft.com/en-us/powershell/module/netadapter/get-netadapter?view=windowsserver2025-ps) — cmdlet availability/output are platform-dependent and can fail.
- [Git: git-merge-base](https://git-scm.com/docs/git-merge-base) — fork/upstream ancestry comparison.
- [GitHub Actions: automatic token authentication](https://docs.github.com/actions/security-for-github-actions/security-guides/automatic-token-authentication) — workflow permissions are explicitly limited to read-only contents.

These references do not guarantee support for this program's particular VPN providers, macOS version, hardware, or runner image.
