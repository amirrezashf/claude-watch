# Phase 20 — macOS distribution, installation, update, recovery, and removal

## Status

**BLOCKED.** Phase 20 may create and validate a macOS distribution artifact
only after the prerequisite functional and security evidence is complete and
the product owner has approved an exact release-candidate version and
distribution channel. Neither condition is met on 2026-12-06. This record is a
read-only distribution preflight; it is not an artifact build, signing,
notarization submission, installation test, or release authorization.

No artifact was created, signed, notarized, stapled, uploaded, or published.
No tag, GitHub Release, update, rollback, Finder launcher invocation, account
change, policy installation, network change, or removal operation was run.

## Inspected source, release state, and build environment

The preflight inspected the clean canonical `main` checkout at
`5b155180d308eb03762c3174f91f662d3b996bbf`; `HEAD` and `origin/main` matched
at that revision before this documentation change. The commit is not a release
candidate approval, signed source provenance, or immutable distribution input.
The working release proposal remains `0.1.0-rc.1`; it has no tag or established
SemVer release history. The repository carries the MIT `LICENSE` and the
existing changelog, but no approved release notes, channel decision, or
provenance/attestation policy for a distributable.

The macOS host reported macOS 27.2.1 (26B131) on `arm64`. The available Apple
packaging and verification command paths include `codesign`, `pkgbuild`,
`productbuild`, `productsign`, `spctl`, `stapler`, and `xcrun`; availability is
not authorization or evidence of a completed workflow. The selected developer
directory is `/Library/Developer/CommandLineTools`; `xcodebuild -version`
fails because full Xcode is not selected. `security find-identity -p
codesigning` reported `0 valid identities found`. `xcrun notarytool --version`
reported 1.1.4, but no notary credentials, submission, log, or ownership
record was inspected or created.

The repository contains no `.pkg`, `.dmg`, `.app`, Xcode project/workspace,
production entitlement, provisioning profile, signing script, notarization
record, or prior release archive. Its sole Network Extension entitlement file
is `native/macos/ClaudeWatchEnforcement.entitlements.example.plist`; it is an
example, not an Apple grant or production signing input. The native inventory
also lacks the product-owned signed and entitled adapter required by Phases 15
through 19.

## Prerequisite and dependency matrix

| Gate | Verified current state | Distribution consequence |
| --- | --- | --- |
| Phase 16 | Deterministic reference model only; no authenticated IPC, host app, System Extension, entitlement, signing, or deployment. | Cannot be treated as a distributable product implementation. |
| Phase 17 | `BLOCKED`; no signed/entitled adapter, authorized lab, installed policy, or controlled traffic evidence. | Security-sensitive artifact validation cannot start. |
| Phase 18 | `BLOCKED`; no relevant Phase 17 pass and no active-worker live validation. | Lifecycle, failure, and recovery claims remain unproved. |
| Phase 19 | `BLOCKED`; no clean-install/update/removal evidence, Intel validation, soak/performance baseline, or independent review. | The macOS release verdict remains `NOT READY`. |
| Product decision | No recorded approval of the exact candidate version or distribution channel. | No artifact format, signing/notarization scope, release notes, or publishing action may be selected. |
| Signing and notarization | No valid local signing identity; full Xcode, production entitlements/profiles, notarization ownership, submission, result, and stapling evidence are absent. | No signed or notarized artifact can be claimed. |
| Artifact provenance | No immutable approved input, reproducible build record, checksum, attestation policy, or retained build evidence exists. | No artifact is traceable to a reviewed release commit. |

These are release gates, not defects that can safely be bypassed with an ad
hoc archive, an ad-hoc signature, a copied Finder launcher, or a source-checkout
fixture. No private keys, credential profiles, test captures, customer data, or
sensitive logs were read or stored during this preflight.

## Existing update, recovery, and removal boundary

The current Finder launcher is a source-checkout launcher, not a package
installer. Normal launch is offline. Its separate `--update` path requires a
clean canonical `main` checkout, a full operator-reviewed SHA, an exact fetched
`origin/main` match, a fast-forward, and an update lock; it stores the previous
revision at `refs/claude-watch/last-known-good`. The launcher fixture tests only
the contract in a disposable Git repository. They do not test a release
artifact, a real update, concurrent Finder launches, a corrupt package,
standard/admin accounts, crash/reboot recovery, or removal.

Current removal is limited to exiting the monitor and deleting a specifically
identified source checkout after preserving local work. The project currently
installs no daemon, launch agent, system extension, firewall rule, VPN profile,
packet capture, persistent policy, or telemetry. This is a source-checkout
boundary, not proof that a future packaged extension leaves no project-owned
artifacts or unrelated system state behind.

## Required artifact procedure after the gates pass

After written owner approval, select one least-privilege distribution channel
and document its exact artifact type, bundle identifiers, entitlement set,
Developer ID ownership, notarization account ownership, update authority, and
removal ownership. Use a clean clone detached at the approved full commit SHA;
record the repository URL, SHA, clean status, macOS/build, CPU architecture,
full Xcode/tool versions, build commands, dependency inputs, output paths, and
SHA-256 checksums. Keep raw credentials and sensitive logs outside the
repository in approved access-controlled storage.

For the selected artifact, retain the actual command output and independent
verification results for the applicable signing identity, hardened-runtime and
entitlements, `codesign --verify --deep --strict --verbose=4`, Gatekeeper
assessment, notarization submission ID/status/log, and stapling verification.
Do not substitute a same-host checksum, a source archive, an ad-hoc signature,
or successful command exit for provenance, release authentication, or a
notarization result. The final candidate must point to immutable evidence and
an approved attestation/provenance policy.

## Required isolated-account validation matrix

Every row below is **BLOCKED** because no approved artifact exists. No source checkout fixture is counted as artifact validation.

| Journey | Required evidence before PASS |
| --- | --- |
| Clean install and first launch/consent | Fresh standard-user account, exact artifact checksum/signature/notarization evidence, installer log, consent outcome, and project-owned artifact inventory. |
| Offline launch, missing dependency, and corrupt configuration | Isolated accounts with network disabled where relevant, controlled dependency/configuration fixtures, bounded error results, and no unrelated state change. |
| Unicode/space path and standard-user/admin boundary | Selected supported locales and paths, explicit elevation/denial evidence, and proof that no privilege is retained unnecessarily. |
| Pinned update and rejection cases | Approved artifact/update design plus clean, dirty, detached, unexpected-remote, mismatched/revoked input, interrupted/failed update, and concurrent-lock results. |
| Rollback and last-known-good recovery | Reversible, versioned package/update rollback with preserved user data; crash/reboot recovery and a separate recovery receipt. |
| Disable/remove and uninstall | Before/after inventory proving only exact project-owned files, receipts, extensions, policies, and logs are removed; unrelated files and network settings must remain unchanged. |

Any failed signing, notarization, provenance, security, recovery, removal, or
non-interference case blocks release readiness until the root cause is fixed
and the affected matrix is rerun on the final candidate.

## Acceptance verdict and next gate

All Phase 20 artifact-dependent acceptance criteria are **UNMET**: there is no
traceable signed/notarized artifact, no clean-install/removal evidence, no
artifact update/rollback/recovery evidence, and no final documentation match
to a real artifact. Existing installation and update documentation remains
accurate for the source-checkout path only.

The next action is not packaging work. First obtain the Phase 15 authorization
and signing/entitlement prerequisites, a relevant Phase 17 traffic-evidence
`PASS`, Phase 18 live validation, Phase 19 release evidence, an independent
review, and written approval of the candidate version and distribution channel.
Then create the smallest approved artifact and execute this record's build,
provenance, account-validation, recovery, and removal matrices against that
artifact. Until then, the macOS candidate is **NOT READY** for final approval.

## References

- [Phase 15 authorization and readiness](PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md)
- [Phase 16 reference model](PHASE_16_MACOS_ENFORCEMENT_REFERENCE_MODEL.md)
- [Phase 17 traffic-evidence boundary](PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md)
- [Phase 18 observability/lifecycle boundary](PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md)
- [Phase 19 macOS QA boundary](PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md)
- [Release gates](RELEASE.md)
- [Release candidate record](RELEASE_CANDIDATE.md)
- [Source-checkout installation guidance](INSTALLATION.md)
