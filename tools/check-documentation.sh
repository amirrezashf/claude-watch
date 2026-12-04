#!/bin/bash

# Lightweight, dependency-free checks for repository-owned documentation.
# Kept compatible with macOS Bash 3.2 and CI Bash.

set -eu

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$ROOT_DIR"

required_files='README.md CHANGELOG.md AGENTS.md CONTRIBUTING.md SECURITY.md docs/ARCHITECTURE.md docs/DEVELOPMENT.md docs/TESTING.md docs/CONFIGURATION.md docs/INSTALLATION.md docs/USER_GUIDE.md docs/TROUBLESHOOTING.md docs/COMPATIBILITY.md docs/ROADMAP.md docs/RELEASE.md docs/UPSTREAM_SYNC.md'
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
