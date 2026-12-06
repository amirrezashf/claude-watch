#!/bin/bash
# Deterministic launcher-contract tests. No network access or launcher execution.

set -u

TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$TEST_DIR/../.." && pwd)"
. "$PROJECT_DIR/lib/claude-watch-launcher.sh"

failures=0

assert_success() {
    "$@"
    if [ "$?" -ne 0 ]; then
        printf 'FAIL: expected success: %s\n' "$*" >&2
        failures=$((failures + 1))
    fi
}

assert_failure() {
    "$@"
    if [ "$?" -eq 0 ]; then
        printf 'FAIL: expected failure: %s\n' "$*" >&2
        failures=$((failures + 1))
    fi
}

assert_equals() {
    if [ "$1" != "$2" ]; then
        printf 'FAIL: expected %s, got %s: %s\n' "$1" "$2" "$3" >&2
        failures=$((failures + 1))
    fi
}

workspace="$(mktemp -d "${TMPDIR:-/tmp}/claude-watch-launcher-test.XXXXXX")" || exit 1
trap 'rm -rf "$workspace"' EXIT HUP INT TERM
repo="$workspace/Claude Watch repository"

git init -q "$repo" || exit 1
git -C "$repo" symbolic-ref HEAD refs/heads/main || exit 1
git -C "$repo" config user.name 'Claude Watch test' || exit 1
git -C "$repo" config user.email 'claude-watch-test@example.invalid' || exit 1
: > "$repo/Claude Watch.command"
: > "$repo/claude-watch.sh"
mkdir "$repo/lib" || exit 1
: > "$repo/lib/claude-watch-launcher.sh"
chmod 700 "$repo/Claude Watch.command" "$repo/claude-watch.sh" "$repo/lib/claude-watch-launcher.sh"
git -C "$repo" add 'Claude Watch.command' claude-watch.sh lib/claude-watch-launcher.sh || exit 1
git -C "$repo" commit -q -m 'fixture' || exit 1
git -C "$repo" remote add origin "$CLAUDE_WATCH_CANONICAL_REPOSITORY_URL" || exit 1
repo="$(cd "$repo" && pwd -P)" || exit 1

assert_success claude_watch_launcher_validate_repository "$repo"
assert_success claude_watch_launcher_revision_is_valid '0123456789abcdef0123456789abcdef01234567'
assert_failure claude_watch_launcher_revision_is_valid '01234567'
assert_failure claude_watch_launcher_revision_is_valid '0123456789abcdef0123456789abcdef0123456G'

chmod 720 "$repo/claude-watch.sh" || exit 1
assert_failure claude_watch_launcher_validate_repository "$repo"
chmod 700 "$repo/claude-watch.sh" || exit 1
assert_success claude_watch_launcher_validate_repository "$repo"

git -C "$repo" remote set-url origin 'https://github.com/example/other.git' || exit 1
assert_failure claude_watch_launcher_validate_repository "$repo"
git -C "$repo" remote set-url origin "$CLAUDE_WATCH_CANONICAL_REPOSITORY_URL" || exit 1

git -C "$repo" checkout -q --detach || exit 1
assert_failure claude_watch_launcher_validate_repository "$repo"
git -C "$repo" checkout -q main || exit 1

printf 'local change\n' >> "$repo/claude-watch.sh"
assert_success claude_watch_launcher_validate_repository "$repo"
assert_failure claude_watch_launcher_repository_is_clean "$repo"
git -C "$repo" checkout -q -- claude-watch.sh || exit 1
assert_success claude_watch_launcher_repository_is_clean "$repo"

ln -s "$repo/claude-watch.sh" "$repo/unsafe-link" || exit 1
assert_failure claude_watch_launcher_path_is_safe "$repo/unsafe-link"
rm "$repo/unsafe-link" || exit 1

# Exercise update state transitions without contacting a network. The wrapper
# makes only `git fetch` a no-op; every validation, ref, lock, and merge command
# remains the installed Git binary against this disposable repository.
old_revision="$(git -C "$repo" rev-parse HEAD)" || exit 1
printf 'next revision\n' >> "$repo/claude-watch.sh"
git -C "$repo" add claude-watch.sh || exit 1
git -C "$repo" commit -q -m 'next fixture' || exit 1
next_revision="$(git -C "$repo" rev-parse HEAD)" || exit 1
git -C "$repo" reset -q --hard "$old_revision" || exit 1
git -C "$repo" update-ref refs/remotes/origin/main "$next_revision" || exit 1

real_git="$(command -v git)" || exit 1
printf '%s\n' '#!/bin/sh' \
    'for argument in "$@"; do' \
    '    [ "$argument" = fetch ] && exit 0' \
    'done' \
    'exec "$CLAUDE_WATCH_TEST_REAL_GIT" "$@"' > "$workspace/git"
chmod 700 "$workspace/git" || exit 1
CLAUDE_WATCH_TEST_REAL_GIT="$real_git"
export CLAUDE_WATCH_TEST_REAL_GIT
PATH="$workspace:$PATH"
export PATH

assert_success claude_watch_launcher_update "$repo" "$next_revision"
assert_equals "$next_revision" "$(git -C "$repo" rev-parse HEAD)" 'pinned update fast-forwards to the requested revision'
assert_equals "$old_revision" "$(git -C "$repo" rev-parse refs/claude-watch/last-known-good)" 'last known good is retained'
[ ! -e "$repo/.git/claude-watch-update.lock" ] || {
    printf 'FAIL: update lock was not released\n' >&2
    failures=$((failures + 1))
}
assert_failure claude_watch_launcher_update "$repo" "$old_revision"
[ ! -e "$repo/.git/claude-watch-update.lock" ] || {
    printf 'FAIL: rejected update left a lock\n' >&2
    failures=$((failures + 1))
}

if [ "$failures" -ne 0 ]; then
    printf '%s launcher test(s) failed\n' "$failures" >&2
    exit 1
fi

printf 'Launcher contract tests passed.\n'
