#!/bin/bash
#
# Claude Watch Launcher for macOS
#
# Author:  Amirreza Shayesteh Far
# GitHub:  https://github.com/amirrezashf
# Website: https://amirrezaa.ir/
#
# Upstream project:
# https://github.com/omidkorat/claude-watch
#
# Purpose:
# - Double-click launcher for Claude Watch on macOS.
# - Runs only the checked-out canonical fork next to this launcher.
# - Never downloads, deletes, replaces, chmods, or updates code during launch.
# - Performs an explicitly requested, pinned fast-forward update, then exits.
#
# License:
# This launcher is intended to be distributed alongside the upstream
# claude-watch project and its MIT license.
#

set -u

# Resolve the directory containing this launcher, including paths with spaces.
# A symlink can change both repository identity and the code that is executed.
[ ! -L "$0" ] || {
    printf 'Error: the launcher must not be invoked through a symlink.\n' >&2
    exit 1
}
LAUNCHER_DIR="$(cd -- "$(dirname -- "$0")" >/dev/null 2>&1 && pwd -P)"
. "$LAUNCHER_DIR/lib/claude-watch-launcher.sh"

# ---------- Terminal presentation ----------

if [ -t 1 ]; then
    RESET=$'\033[0m'
    BOLD=$'\033[1m'
    DIM=$'\033[2m'
    GREEN=$'\033[32m'
    YELLOW=$'\033[33m'
    RED=$'\033[31m'
    CYAN=$'\033[36m'
else
    RESET=""
    BOLD=""
    DIM=""
    GREEN=""
    YELLOW=""
    RED=""
    CYAN=""
fi

[ -t 1 ] && clear

printf "%s%sClaude Watch%s\n" "$BOLD" "$CYAN" "$RESET"
printf "%smacOS launcher by Amirreza Shayesteh Far%s\n" "$DIM" "$RESET"
printf "%shttps://github.com/amirrezashf  •  https://amirrezaa.ir/%s\n\n" "$DIM" "$RESET"

pause_and_exit() {
    local code="${1:-1}"

    printf "\nPress any key to close..."
    IFS= read -r -n 1 _
    printf "\n"

    exit "$code"
}

die() {
    printf "\n%s%sError:%s %s\n" "$BOLD" "$RED" "$RESET" "$1" >&2
    pause_and_exit 1
}

warn() {
    printf "%s%sWarning:%s %s\n" "$BOLD" "$YELLOW" "$RESET" "$1"
}

ok() {
    printf "%s%s✓%s %s\n" "$BOLD" "$GREEN" "$RESET" "$1"
}

info() {
    printf "%s%s→%s %s\n" "$BOLD" "$CYAN" "$RESET" "$1"
}

# ---------- Requirements ----------

command -v git >/dev/null 2>&1 || die \
    "Git is not available.

Install Apple's Command Line Tools first:
xcode-select --install"

REPO_DIR="$LAUNCHER_DIR"
SCRIPT_PATH="$REPO_DIR/claude-watch.sh"

usage() {
    printf '%s\n' 'Usage: Claude Watch.command [--update <trusted-full-commit-sha> | --help | monitor arguments]'
    printf '%s\n' 'Normal launch is offline and never changes the repository.'
}

if [ "${1:-}" = "--help" ]; then
    usage
    exit 0
fi

if [ "${1:-}" = "--update" ]; then
    [ "$#" -eq 2 ] || die 'Update requires exactly one trusted, full 40-character commit SHA.'
    info 'Fetching the explicitly selected revision; the monitor will not be started.'
    claude_watch_launcher_update "$REPO_DIR" "$2" || die \
        'Update rejected. The repository must be clean, on canonical main, owned by you, and the fetched origin/main revision must exactly match the trusted SHA. The existing checkout was not replaced.'
    ok 'Pinned fast-forward update completed. Review the revision, then launch again separately.'
    exit 0
fi

claude_watch_launcher_validate_repository "$REPO_DIR" || die \
    'Repository validation failed. Expected a non-symlink, user-owned, non-group/world-writable checkout of https://github.com/amirrezashf/claude-watch.git on branch main, with the tracked launcher and entry point.'

if ! claude_watch_launcher_repository_is_clean "$REPO_DIR"; then
    warn 'Local changes are preserved. No update was attempted; this launcher will run the current local checkout.'
fi

info 'Using the validated repository containing this launcher.'

REVISION="$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null || printf 'unknown')"

printf "%sRevision:%s   %s\n" "$DIM" "$RESET" "$REVISION"
printf "%sLocation:%s   %s\n\n" "$DIM" "$RESET" "$REPO_DIR"

# ---------- Run ----------

cd "$REPO_DIR" || die \
    "Could not enter:
$REPO_DIR"

info "Starting Claude Watch..."
printf "\n"

# Replace the launcher process with the original script so Ctrl-C, arguments,
# and the script's own exit status remain clean and predictable.
exec "$SCRIPT_PATH" "$@"
