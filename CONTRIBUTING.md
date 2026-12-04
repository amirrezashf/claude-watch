# Contributing

Thank you for improving Claude Watch. This repository is a safety-sensitive
terminal monitor, so changes must preserve its fail-closed boundaries.

## Before changing code

1. Read [AGENTS.md](AGENTS.md), [Architecture](docs/ARCHITECTURE.md),
   [Security](SECURITY.md), and [Testing](docs/TESTING.md).
2. Work from a current branch of this fork. Do not modify the upstream
   repository.
3. Keep changes narrow. Do not add telemetry, privileged services, automatic
   updates, firewall rules, remote-code execution, or network enforcement
   without a separately approved design and security review.

## Development workflow

Use Bash 3.2-compatible syntax in the macOS path and Windows PowerShell 5.1
syntax in the Windows path. Put parsing and policy logic in deterministic
helpers; keep platform side effects in small wrappers that tests can replace.
Add fixtures before changing process enumeration, termination, route/VPN,
network, time-zone, or lifecycle behavior.

Run the applicable commands from [Testing](docs/TESTING.md). The normal
interactive monitor must not be used as a test: it can inspect local state,
start an observer, stop a verified Claude Desktop process, and request a
time-zone change. Windows execution is outside the current authorized scope;
do not add a Windows CI job or report Windows checks as run without an
authorized host.

## Documentation and review

Update `README.md`, `README.fa.md`, and the relevant document under `docs/`
whenever user-visible behavior, safety boundaries, configuration, compatibility,
or validation evidence changes. Mark untested capabilities as `NOT RUN`,
`BLOCKED`, or `UNAVAILABLE`; do not infer a security guarantee from fixture or
route evidence.

Use focused Conventional Commit messages where practical. Before opening a
pull request, review the staged diff for credentials, captures, logs, generated
files, and unrelated edits. Describe the changed behavior, security impact,
tests actually run, platform limits, and any deferred upstream changes.

## Reporting vulnerabilities

Do not open a public issue for a suspected vulnerability. Follow
[SECURITY.md](SECURITY.md).
