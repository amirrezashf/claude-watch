#!/bin/bash

# Lightweight, dependency-free checks for repository-owned documentation.
# Kept compatible with macOS Bash 3.2 and CI Bash.

set -eu

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT_DIR"

required_files='README.md CHANGELOG.md AGENTS.md CONTRIBUTING.md SECURITY.md docs/ARCHITECTURE.md docs/DEVELOPMENT.md docs/TESTING.md docs/CONFIGURATION.md docs/INSTALLATION.md docs/USER_GUIDE.md docs/TROUBLESHOOTING.md docs/COMPATIBILITY.md docs/ROADMAP.md docs/RELEASE.md docs/UPSTREAM_SYNC.md docs/PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md docs/PHASE_16_MACOS_ENFORCEMENT_REFERENCE_MODEL.md docs/PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md docs/PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md docs/PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md docs/PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md docs/PHASE_21_FINAL_MACOS_RELEASE_GATE.md'
for required_file in $required_files; do
    [ -s "$required_file" ] || {
        printf 'Missing or empty required documentation: %s\n' "$required_file" >&2
        exit 1
    }
done

active_bilingual_files='README.md CONTRIBUTING.md SECURITY.md docs/ARCHITECTURE.md docs/DEVELOPMENT.md docs/TESTING.md docs/CONFIGURATION.md docs/INSTALLATION.md docs/USER_GUIDE.md docs/TROUBLESHOOTING.md docs/COMPATIBILITY.md docs/ROADMAP.md docs/RELEASE.md docs/UPSTREAM_SYNC.md'
for bilingual_file in $active_bilingual_files; do
    grep -Fq '<div dir="rtl">' "$bilingual_file" || {
        printf 'Missing right-to-left section: %s\n' "$bilingual_file" >&2
        exit 1
    }
    grep -Fq '## فارسی' "$bilingual_file" || {
        printf 'Missing Persian heading: %s\n' "$bilingual_file" >&2
        exit 1
    }
done

grep -Fq '## English' README.md
grep -Fq 'README.md' CONTRIBUTING.md

# Phase 15 is a safety boundary, not a release claim. Keep the authorization
# gate matrix and truthful runtime status present in the checked-in record.
phase15_file='docs/PHASE_15_MACOS_ENFORCEMENT_AUTHORIZATION.md'
for phase15_token in 'Authorization gate matrix' 'Implementation status: BLOCKED' 'runtime state remains `UNAVAILABLE`'; do
    grep -Fq "$phase15_token" "$phase15_file" || {
        printf 'Missing Phase 15 readiness safeguard in %s: %s\n' "$phase15_file" "$phase15_token" >&2
        exit 1
    }
done

# Phase 17 must preserve the absence of live evidence as a release boundary.
phase17_file='docs/PHASE_17_CONTROLLED_MACOS_TRAFFIC_ENFORCEMENT.md'
for phase17_token in '**BLOCKED.**' 'Supported protected configurations: none.' 'runtime protection status remains `UNAVAILABLE`'; do
    grep -Fq "$phase17_token" "$phase17_file" || {
        printf 'Missing Phase 17 traffic-evidence safeguard in %s: %s\n' "$phase17_file" "$phase17_token" >&2
        exit 1
    }
done

# Phase 18 cannot turn capability gates into a route-only exception. Preserve
# the Phase 17 prerequisite and the no-active-worker boundary.
phase18_file='docs/PHASE_18_ACTIVE_OBSERVABILITY_AND_FULL_LIFECYCLE_VALIDATION.md'
for phase18_token in '**BLOCKED.**' 'Phase 17 `PASS`' 'No worker was enabled or changed in this phase.'; do
    grep -Fq "$phase18_token" "$phase18_file" || {
        printf 'Missing Phase 18 observability safeguard in %s: %s\n' "$phase18_file" "$phase18_token" >&2
        exit 1
    }
done

# Phase 19 may not convert local deterministic coverage into a macOS release
# claim. Retain the explicit real-lab, soak, Intel, and independent-review
# boundaries until their evidence is available.
phase19_file='docs/PHASE_19_MACOS_COMPATIBILITY_RELIABILITY_PERFORMANCE_SECURITY_QA.md'
for phase19_token in '**BLOCKED.**' 'No 24-hour soak was run.' 'Independent external security review: NOT RUN.' 'Intel macOS: NOT TESTED'; do
    grep -Fq "$phase19_token" "$phase19_file" || {
        printf 'Missing Phase 19 release-evidence safeguard in %s: %s\n' "$phase19_file" "$phase19_token" >&2
        exit 1
    }
done

# Phase 20 cannot convert source-checkout fixtures or packaging-tool presence
# into distribution evidence. Keep its no-artifact and prerequisite boundary
# explicit until an approved final candidate supplies real evidence.
phase20_file='docs/PHASE_20_MACOS_DISTRIBUTION_INSTALLATION_UPDATE_RECOVERY_REMOVAL.md'
for phase20_token in '**BLOCKED.**' 'No artifact was created, signed, notarized, stapled, uploaded, or published.' 'No source checkout fixture is counted as artifact validation.' 'All Phase 20 artifact-dependent acceptance criteria are **UNMET**'; do
    grep -Fq "$phase20_token" "$phase20_file" || {
        printf 'Missing Phase 20 distribution safeguard in %s: %s\n' "$phase20_file" "$phase20_token" >&2
        exit 1
    }
done

# Phase 21 is fail-closed: a successful portable suite or a clean source tree
# cannot become release authorization or macOS support without every prior gate.
phase21_file='docs/PHASE_21_FINAL_MACOS_RELEASE_GATE.md'
for phase21_token in '**NOT READY.**' 'Publication authorization: absent.' 'Supported macOS release set: none.' 'Windows remains outside this release decision.'; do
    grep -Fq "$phase21_token" "$phase21_file" || {
        printf 'Missing Phase 21 final-release safeguard in %s: %s\n' "$phase21_file" "$phase21_token" >&2
        exit 1
    }
done

# Every local Markdown link in a Markdown document must name an existing file.
for markdown_file in README.md CHANGELOG.md CONTRIBUTING.md SECURITY.md docs/*.md; do
    grep -oE '\]\((\.\./)?[A-Za-z0-9_./-]+\.md([#][A-Za-z0-9_-]+)?\)' "$markdown_file" 2>/dev/null |
        sed -E 's/^\]\(//; s/\)$//; s/#.*$//' |
        while IFS= read -r target; do
            [ -z "$target" ] && continue
            test -f "$(dirname "$markdown_file")/$target" || {
                printf 'Broken local documentation link in %s: %s\n' "$markdown_file" "$target" >&2
                exit 1
            }
        done
done

printf 'Documentation checks passed.\n'
