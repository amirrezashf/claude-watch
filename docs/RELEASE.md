# Release procedure and current status

## Current status

The proposed first version is `0.1.0-rc.1`; it is a proposal only. No tag,
GitHub Release, package, checksum-backed distributable, signature,
notarization, or provenance attestation has been created. The repository is in
development/release-candidate preparation, not stable-release status.

The release remains blocked on a product-owned enforcement adapter, authorized
isolated traffic proof, a 24-hour primary-platform soak, monitor performance
baseline, clean install/update/recovery/removal evidence, Intel macOS coverage,
and explicitly authorized Windows PowerShell 5.1/WFP validation. See
[RELEASE_CANDIDATE.md](RELEASE_CANDIDATE.md) and
[Phase 13](PHASE_13_QA_SECURITY_RELIABILITY.md).

Phase 15 completed readiness planning only. It records a conditional macOS
content-filter System Extension candidate and a reversible lab design, but not
product approval, entitlement/certificate/profile ownership, full Xcode,
reviewed deployment consent, a native target, a signed/notarized package, or
traffic evidence. Per-flow selected-tunnel binding and existing-flow behavior
are unproven. The runtime therefore remains `UNAVAILABLE`; Phase 15 neither
removes a release gate nor authorizes a protection claim. See
[Phase 15](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md).

Phase 17 did not execute a traffic matrix. The required signed/entitled
adapter, authorized isolated lab, owned fixture/endpoints, policy receipt, and
independent physical/tunnel capture plus receiver evidence are absent. It adds
no supported protected configuration and no traffic claim; see
[Phase 17](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md).

Phase 19 reran only safe deterministic checks on macOS 27.2.1/arm64 and
closed a portable CI-suite omission. It did not run a monitor, VPN, traffic
test, performance baseline, 24-hour soak, Intel validation, or independent
external security review. The macOS release verdict remains **NOT READY**; see
[Phase 19](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md).

Phase 20 completed only a distribution preflight. Phases 17–19 remain
blocked, and there is no approved candidate version/channel, signing identity,
production entitlement, artifact, notarization result, isolated-account
installation/update/recovery/removal evidence, or provenance attestation. It
does not authorize packaging or publication; see
[Phase 20](PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md).

Phase 21 independently audited the published candidate
`c014dd3db03bc44ecee5b19fc41bb3f30dd9f7e5`. Its exact Compatibility run
passed, but that portable CI result does not close the macOS gates. The final
macOS verdict remains **NOT READY**: `main` is not branch-protected, no
independent final security review or code-scanning analysis exists, and every
functional, compatibility, soak, artifact, and recovery gate recorded in
Phases 15–20 remains blocked. No release authorization exists; see
[Phase 21](PHASE_21_FINAL_MACOS_RELEASE_GATE.md).

## Before a release

1. Obtain explicit approval for the exact SemVer and distribution channel.
2. Verify a clean reviewed commit, synchronized changelog, README versions,
   release notes, and all version references.
3. Run the required platform and security validation, including any evidence
   invalidated by integration changes.
4. Confirm applicable CI success for the final commit. CI does not replace
   real-platform, traffic, or distribution evidence.
5. Review source-artifact contents, integrity recording, signing, notarization,
   and attestation requirements for the selected channel.
6. Create a tag and GitHub Release only after those gates and approvals are
   complete. Do not force-push or rewrite published history.

## Source-artifact rehearsal

After approval, use a clean clone and an immutable reviewed SHA. The following
creates a source archive only; it is not an authenticated executable package:

```bash
git clone https://github.com/amirrezashf/claude-watch.git claude-watch-release
cd claude-watch-release
git checkout --detach <approved-full-commit-sha>
bash -n ./lib/claude-watch-core.sh
bash -n ./lib/claude-watch-launcher.sh
bash -n ./claude-watch.sh
bash ./tests/bash/test-core.sh
bash ./tests/bash/test-launcher.sh
bash ./tests/bash/test-enforcement-readiness.sh
bash ./tests/bash/test-phase09-lab-readiness.sh
bash ./tests/bash/test-phase10-lifecycle-monitor.sh
bash ./claude-watch.sh --self-test
git archive --format=zip --prefix=claude-watch-0.1.0-rc.1/ --output=../claude-watch-0.1.0-rc.1-source.zip HEAD
shasum -a 256 ../claude-watch-0.1.0-rc.1-source.zip
unzip -l ../claude-watch-0.1.0-rc.1-source.zip
```

Record the commit, archive SHA-256, command results, OS, architecture, and
runtime. A checksum from the same build environment does not authenticate the
archive; it must be paired with a reviewed provenance policy.

## Upgrade and rollback

The Finder launcher's explicit update saves the prior revision in
`refs/claude-watch/last-known-good`. Inspect it through a separate worktree as
described in [Installation](INSTALLATION.md). Rolling an active branch backward
is a destructive operator action, not an automatic recovery path.

---

<div dir="rtl">

## فارسی

### وضعیت فعلی

نسخهٔ پیشنهادی `0.1.0-rc.1` فقط proposal است. tag، GitHub Release، package، distributable دارای checksum، signature، notarization یا provenance attestation ایجاد نشده است. وضعیت مخزن development/release-candidate preparation است، نه انتشار پایدار.

انتشار پایدار تا زمان وجود adapter enforcement متعلق به محصول، traffic proof ایزوله و مجاز، soak بیست‌وچهارساعته روی پلتفرم اصلی، baseline عملکرد monitor، evidence نصب/update/recovery/removal، پوشش macOS Intel و Windows PowerShell 5.1/WFP مجاز مسدود است.

Phase 15 فقط planning آمادگی را تکمیل کرده است: candidate مشروط content filter و طرح lab برگشت‌پذیر ثبت شده‌اند، اما product approval، ownership entitlement/certificate/profile، Xcode کامل، consent deployment reviewشده، target native، package امضاشده/notarized و evidence ترافیک وجود ندارند. binding هر flow به tunnel انتخاب‌شده و رفتار flow موجود اثبات نشده‌اند؛ در نتیجه runtime همچنان `UNAVAILABLE` است و Phase 15 هیچ release gate یا claim حفاظت را مجاز نمی‌کند. [Phase 15](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md) را ببینید.

Phase 17 traffic matrix را اجرا نکرده است: adapter امضاشده/entitled، lab ایزولهٔ مجاز، fixture و endpointهای متعلق به پروژه، policy receipt و evidence مستقل capture فیزیکی/tunnel و receiver وجود ندارند. هیچ configuration محافظت‌شده یا claim ترافیک اضافه نشده است. [Phase 17](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md) را ببینید.

Phase 19 فقط بررسی‌های deterministic امن را در macOS 27.2.1/arm64 تکرار و یک omission از suiteهای قابل‌حمل CI را رفع کرده است. monitor، VPN، traffic test، baseline عملکرد، soak بیست‌وچهارساعته، اعتبارسنجی Intel یا independent external security review اجرا نشده است؛ verdict انتشار macOS همچنان **NOT READY** است. [Phase 19](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md) را ببینید.

Phase 20 فقط preflight توزیع را ثبت کرده است. فازهای ۱۷ تا ۱۹ همچنان مسدود هستند و approval نسخه/channel، identity امضا، entitlement production، artifact، نتیجهٔ notarization، evidence نصب/update/recovery/removal در حساب ایزوله یا provenance attestation وجود ندارد. این مرحله packaging یا publication را مجاز نمی‌کند؛ [Phase 20](PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md) را ببینید.

فاز ۲۱ candidate منتشرشدهٔ `c014dd3db03bc44ecee5b19fc41bb3f30dd9f7e5` را مستقل بررسی کرده است. Compatibility run همان SHA موفق بود، اما این CI قابل‌حمل gateهای macOS را نمی‌بندد. verdict نهایی macOS همچنان **NOT READY** است: `main` branch protection ندارد، independent final security review یا code-scanning analysis وجود ندارد و همهٔ gateهای عملکرد، سازگاری، soak، artifact و recovery ثبت‌شده در فازهای ۱۵ تا ۲۰ مسدودند. هیچ مجوز انتشار وجود ندارد؛ [Phase 21](PHASE_21_FINAL_MACOS_RELEASE_GATE.md) را ببینید.

### فرایند انتشار

پیش از انتشار باید: نسخه و channel دقیق صریحاً تأیید شود؛ commit تمیز و reviewشده، changelog، هر دو بخش README و release notes همگام باشند؛ validation پلتفرم و security لازم اجرا شود؛ CI قابل‌اعمال روی commit نهایی موفق باشد؛ artifact، integrity، signing، notarization و attestation برای channel انتخاب‌شده بررسی شود. سپس و فقط با تأیید، tag و GitHub Release ایجاد کنید. force-push یا بازنویسی تاریخچه مجاز نیست.

روش source-artifact بخش انگلیسی فقط rehearsal است و executable package authenticated نیست. commit، SHA-256 archive، نتایج commandها، OS، architecture و runtime را ثبت کنید. checksum تولیدشده در همان build environment به‌تنهایی authentication نیست. update launcher revision قبلی را در `refs/claude-watch/last-known-good` نگه می‌دارد؛ آن را در worktree جداگانه بررسی کنید و rollback را تصمیم تخریبی و مستقل اپراتور بدانید.

</div>
