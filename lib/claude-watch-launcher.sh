#!/bin/bash
# Shared safety checks for the macOS Finder launcher. Keep this Bash 3.2 compatible.

CLAUDE_WATCH_CANONICAL_REPOSITORY_URL="https://github.com/amirrezashf/claude-watch.git"
CLAUDE_WATCH_CANONICAL_BRANCH="main"

claude_watch_launcher_stat() {
    local format="$1"
    local path="$2"

    if stat -f "$format" "$path" >/dev/null 2>&1; then
        stat -f "$format" "$path"
    else
        case "$format" in
            %u) stat -c '%u' "$path" ;;
            %Lp) stat -c '%a' "$path" ;;
            *) return 1 ;;
        esac
    fi
}

claude_watch_launcher_path_is_safe() {
    local path="$1"
    local owner mode

    [ -e "$path" ] || return 1
    [ ! -L "$path" ] || return 1

    owner="$(claude_watch_launcher_stat '%u' "$path")" || return 1
    [ "$owner" = "$(id -u)" ] || return 1

    mode="$(claude_watch_launcher_stat '%Lp' "$path")" || return 1
    case "$mode" in
        ''|*[!0-7]*) return 1 ;;
    esac
    [ $((8#$mode & 022)) -eq 0 ] || return 1
}

claude_watch_launcher_repository_is_clean() {
    local repo_dir="$1"

    git -C "$repo_dir" diff --quiet -- || return 1
    git -C "$repo_dir" diff --cached --quiet -- || return 1
    [ -z "$(git -C "$repo_dir" status --porcelain --untracked-files=all)" ]
}

claude_watch_launcher_validate_repository() {
    local repo_dir="$1"
    local top_level origin_urls origin_count current_branch

    [ -d "$repo_dir" ] || return 1
    repo_dir="$(cd "$repo_dir" >/dev/null 2>&1 && pwd -P)" || return 1
    [ -d "$repo_dir/.git" ] || return 1
    claude_watch_launcher_path_is_safe "$repo_dir" || return 1
    claude_watch_launcher_path_is_safe "$repo_dir/Claude Watch.command" || return 1
    claude_watch_launcher_path_is_safe "$repo_dir/claude-watch.sh" || return 1
    claude_watch_launcher_path_is_safe "$repo_dir/lib/claude-watch-launcher.sh" || return 1

    top_level="$(git -C "$repo_dir" rev-parse --show-toplevel 2>/dev/null)" || return 1
    [ "$top_level" = "$repo_dir" ] || return 1

    origin_urls="$(git -C "$repo_dir" config --get-all remote.origin.url 2>/dev/null)" || return 1
    origin_count="$(printf '%s\n' "$origin_urls" | wc -l | tr -d ' ')"
    [ "$origin_count" = "1" ] || return 1
    [ "$origin_urls" = "$CLAUDE_WATCH_CANONICAL_REPOSITORY_URL" ] || return 1

    current_branch="$(git -C "$repo_dir" symbolic-ref --quiet --short HEAD 2>/dev/null)" || return 1
    [ "$current_branch" = "$CLAUDE_WATCH_CANONICAL_BRANCH" ] || return 1

    git -C "$repo_dir" ls-files --error-unmatch -- \
        'Claude Watch.command' 'claude-watch.sh' 'lib/claude-watch-launcher.sh' >/dev/null 2>&1
}

claude_watch_launcher_revision_is_valid() {
    case "$1" in
        ????????-????-????-????-????????????) return 1 ;;
    esac
    printf '%s' "$1" | grep -Eq '^[0-9a-f]{40}$'
}

claude_watch_launcher_update() (
    local repo_dir="$1"
    local trusted_revision="$2"
    local git_dir lock_dir current_revision fetched_revision

    claude_watch_launcher_validate_repository "$repo_dir" || return 1
    claude_watch_launcher_repository_is_clean "$repo_dir" || return 1
    claude_watch_launcher_revision_is_valid "$trusted_revision" || return 1

    git_dir="$(git -C "$repo_dir" rev-parse --absolute-git-dir 2>/dev/null)" || return 1
    case "$git_dir" in
        "$repo_dir"/.git) ;;
        *) return 1 ;;
    esac
    lock_dir="$git_dir/claude-watch-update.lock"
    mkdir "$lock_dir" 2>/dev/null || return 1
    trap 'if [ -n "${lock_dir:-}" ]; then rmdir "$lock_dir" 2>/dev/null || true; fi' EXIT HUP INT TERM

    current_revision="$(git -C "$repo_dir" rev-parse --verify HEAD 2>/dev/null)" || return 1

    git -C "$repo_dir" fetch --no-tags --quiet origin "$CLAUDE_WATCH_CANONICAL_BRANCH" || return 1
    fetched_revision="$(git -C "$repo_dir" rev-parse --verify "refs/remotes/origin/$CLAUDE_WATCH_CANONICAL_BRANCH^{commit}" 2>/dev/null)" || return 1
    [ "$fetched_revision" = "$trusted_revision" ] || return 1
    git -C "$repo_dir" merge-base --is-ancestor HEAD "$fetched_revision" || return 1

    # Keep a Git-only recovery reference before an atomic fast-forward. It does
    # not touch the worktree and is retained if a later manual rollback is needed.
    git -C "$repo_dir" update-ref refs/claude-watch/last-known-good "$current_revision" || return 1
    GIT_MERGE_AUTOEDIT=no git -C "$repo_dir" merge --ff-only --no-edit "$fetched_revision"
)
