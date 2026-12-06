# Phase 21 — final macOS release gate and publication decision

## Verdict

**NOT READY.** This is an independent, fail-closed review of the published
candidate `c014dd3db03bc44ecee5b19fc41bb3f30dd9f7e5` (`main` and
`origin/main` at review time), performed on 2026-12-06. The proposed version
`0.1.0-rc.1` remains a proposal only.

Publication authorization: absent. No tag, GitHub Release, artifact,
checksum, signature, notarization result, provenance attestation, installer,
or distribution channel has been approved or created. This phase did not
create, sign, upload, publish, modify, or delete any release object.

The platform decision is macOS only. Windows remains outside this release
decision and is not validated or claimed as supported.

## Candidate and repository audit

| Audit item | Observed evidence | Result | Limit or required remediation |
| --- | --- | --- | --- |
| Candidate identity and working tree | `HEAD` and `origin/main` both resolved to `c014dd3db03bc44ecee5b19fc41bb3f30dd9f7e5`; `git status --short --branch` was clean. | PASS, limited | This identifies a clean source revision, not reviewed provenance or a release authorization. |
| Repository integrity | `git fsck --no-reflogs --full` completed but reported one dangling local commit (`f1a59b89d2479d0e617f327e9d9614516c89d31b`). | PASS, limited | The object is not reachable from the candidate and would not enter a fresh-clone source archive. Confirm ownership before any cleanup; do not delete it as part of release work. |
| Remotes and tag state | `origin` is `https://github.com/amirrezashf/claude-watch.git`; `upstream` is `https://github.com/omidkorat/claude-watch.git`. No tag contains the candidate and no GitHub Release exists. | PASS, limited | Neither remote URL nor a source SHA authenticates a release. |
| Branch governance | GitHub returned `Branch not protected` for `main`. | BLOCKED | Repository administrator must define and enforce the required review/status-check policy before a release candidate is approved. |
| Candidate CI | GitHub Actions `Compatibility` run [47643944986](https://github.com/amirrezashf/claude-watch/actions/runs/47643944986) completed successfully for the exact candidate SHA. | PASS, limited | The workflow is a Linux portable-fixture check; it does not replace macOS, traffic, installation, or artifact validation. |
| Open work and published objects | GitHub Issues are disabled; no open pull requests or published releases were returned. | OBSERVED | This is not proof that no defect exists or that independent review occurred. |
| Security-alert metadata | Dependabot and secret-scanning queries returned no open alerts. Code scanning returned `no analysis found`; repository security-configuration inspection was unavailable to the current token. | BLOCKED | No CodeQL/code-scanning result or security-configuration proof exists. An independent final security review remains required. |
| Artifact and provenance inventory | No `.pkg`, `.dmg`, `.app`, release archive, signature, checksum, or provenance/attestation file was present; no signed source-provenance policy exists. | BLOCKED | Release owner must produce reviewed artifacts and channel-appropriate signing, notarization, checksum, and provenance evidence. |
| Release notes and documentation | The README, security guidance, compatibility matrix, release procedure, changelog, and Phase 15–20 records consistently state the source-checkout-only and no-enforcement boundaries. | PASS, limited | Approved version-specific release notes and an immutable artifact inventory do not exist. |

## Re-run evidence for the candidate

The following safe checks were rerun from the candidate on macOS 27.2.1
(26B131), Apple silicon (`arm64`), with `/bin/bash` 3.2.57 and Apple clang
21.0.0. ShellCheck was not installed. The checks do not start the interactive
monitor, alter time zone/networking, connect a VPN, capture traffic, install a
policy, or create an artifact.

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
git diff --check
```

All listed commands passed. The lifecycle test compiled and exercised only its
unprivileged fixture observer and verified cleanup; it is not a live
network/sleep/traffic test. The successful CI run above independently reran
the portable subset. Neither result supplies a release artifact or an
unmet-platform gate.

## Claim-to-evidence traceability matrix

Every release-relevant current claim is constrained to the evidence below. A
`BLOCKED` row is not eligible for release inference.

| Release claim or gate | Current reproducible evidence | State | Owner and closure phase |
| --- | --- | --- | --- |
| Candidate source is clean and portable fixture coverage passes | Exact SHA above; local commands in this record; Compatibility run 47643944986. | PASS, limited | Release owner: repeat after the immutable approved candidate is selected. |
| Source-checkout launcher has bounded update/recovery behavior | Launcher fixtures; [Installation](INSTALLATION.md) and [Release](RELEASE.md). | PASS, limited | Release owner: artifact-specific update/recovery evidence in Phase 20. |
| Network traffic is enforced or leak-free | [Phase 17](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md) records no adapter, lab, policy, capture, receiver, or cleanup evidence. | BLOCKED | Product, Apple Developer, lab, and engineering owners: Phases 15 and 17. |
| Active diagnostics/public-IP/DNS/quality workers are safe to enable | [Phase 18](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md) requires the relevant Phase 17 PASS and has no live worker evidence. | BLOCKED | Lab and engineering owners: Phase 18 after Phase 17. |
| macOS compatibility is supported on Apple silicon and Intel | [Phase 19](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md) has only limited arm64 deterministic evidence; Intel is not tested. | BLOCKED | QA owner: Phase 19 selected macOS/architecture matrix. |
| Reliability, resource limits, and lifecycle recovery meet a release budget | Phase 19 records no 24-hour soak, real resource baseline, budget, or full lifecycle-failure matrix. | BLOCKED | QA and lab owners: Phase 19 after enforcement/lab prerequisites. |
| No unresolved critical/high security issue remains | No Code Scanning analysis exists; independent external security review is not run; existing source review is explicitly non-independent. | BLOCKED | Security reviewer and repository administrator: Phase 19/21 final-candidate review and code-scanning governance. |
| A distributable is signed, notarized, and traceable to the candidate | [Phase 20](PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md) records no artifact, signing identity, full Xcode target, entitlement, notarization, checksum, or provenance. | BLOCKED | Product/Apple Developer/release owners: Phase 20. |
| Installation, update, rollback/recovery, and removal preserve user and foreign state | Phase 20 records no isolated-account artifact validation, recovery receipt, or removal/non-interference evidence. | BLOCKED | QA and release owners: Phase 20 after an approved artifact exists. |
| Release governance protects the approved candidate | `main` is not branch-protected; no version/channel approval or tag decision exists. | BLOCKED | Repository administrator and product/release owner: Phase 21 before publication. |
| macOS release is available | No supported macOS release set exists. | BLOCKED | All blocking rows above. |

## Compatibility and limitation statement

Supported macOS release set: none. The only substantiated present statement is
that Claude Watch is a source checkout with conservative local process and
route observations; it has no validated product-owned macOS traffic-enforcement
adapter and makes no traffic-protection, leak-prevention, notarization, or
stable-release claim. Apple-silicon safe deterministic checks are not an
installation, performance, soak, VPN, traffic, or distribution result. Intel
macOS is not tested. Windows remains outside this release decision.

## Required remediation sequence

1. **Product owner and repository administrator — Phase 21:** approve the
   exact version/channel only after setting the required protection/review
   policy for `main` and defining release acceptance ownership.
2. **Product, Apple Developer, security, privacy, and lab owners — Phase 15:**
   supply the written authorization, entitlement/signing ownership, security
   and privacy approval, and reversible isolated-lab authority.
3. **Engineering and lab owners — Phase 17:** implement only the authorized
   adapter and produce the complete controlled traffic/ownership/cleanup
   evidence matrix.
4. **Engineering and lab owners — Phase 18:** validate each active capability
   independently after the applicable Phase 17 PASS.
5. **QA and independent security reviewer — Phase 19:** complete the selected
   Apple-silicon and Intel matrix, measured budgets, 24-hour soak, lifecycle
   failures, and final independent review; configure and review code scanning.
6. **Release, Apple Developer, and QA owners — Phase 20:** build an approved
   immutable artifact, retain signing/notarization/provenance evidence, and
   complete isolated-account installation, update, rollback/recovery, removal,
   and non-interference validation.
7. **Release owner — Phase 21:** rerun this gate against that immutable SHA,
   ensure every row above is PASS, obtain explicit user authorization for the
   exact version and channel, then publish.

## Publication and rollback boundary

No publication command is authorized by this record. Once every gate is PASS
and the user explicitly approves the exact version, channel, immutable SHA,
release notes, artifacts, checksums, and provenance, the release owner may
use commands of this form after substituting only reviewed values:

```bash
git tag -a "v<approved-version>" "<approved-full-40-character-sha>" -m "Claude Watch <approved-version>"
git push origin "refs/tags/v<approved-version>"
gh release create "v<approved-version>" \
  --repo amirrezashf/claude-watch \
  --title "Claude Watch <approved-version>" \
  --notes-file "<approved-release-notes-file>" \
  "<reviewed-artifact>" "<reviewed-checksum>" "<reviewed-provenance>"
```

Those commands are intentionally not executable as shown and must not be run
for `0.1.0-rc.1` today. After publication, verify the remote tag's object,
release notes, attached artifact digests, provenance, and default-branch SHA.
Do not force-push, retag, rewrite history, or delete a published release as a
rollback shortcut. For source-checkout recovery, inspect the launcher-created
`refs/claude-watch/last-known-good` ref in a separate worktree as documented
in [Installation](INSTALLATION.md); a packaged rollback requires the separate
Phase 20 recovery receipt.

## References

- [Release procedure](RELEASE.md)
- [Release candidate record](RELEASE_CANDIDATE.md)
- [Phase 15 authorization and readiness](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md)
- [Phase 16 reference model](PHASE_16_MACOS_ENFORCEMENT_REFERENCE_MODEL.md)
- [Phase 17 traffic-evidence boundary](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md)
- [Phase 18 observability/lifecycle boundary](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md)
- [Phase 19 macOS QA boundary](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md)
- [Phase 20 distribution preflight](PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md)
