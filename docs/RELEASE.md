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
