# Engineering and safety rules

- Preserve the Bash (`claude-watch.sh`), PowerShell (`claude-watch.ps1`), and Finder launcher entry points. Keep macOS Bash 3.2 and Windows PowerShell 5.1 compatibility.
- Windows execution and validation are out of scope unless the user explicitly reverses this decision. Do not schedule Windows CI jobs.
- Treat all process, VPN, route, adapter, and public-IP observations as evidence with stated limits. Do not advertise a kill switch, leak protection, or VPN verification without implemented and tested enforcement.
- Keep side effects behind small wrappers; add deterministic fixtures/mocks before changing process, network, time-zone, or termination behavior.
- Tests must never terminate real processes, change time zones or networking, invoke the launcher update/deletion paths, or require a live VPN.
- Do not add telemetry, privileged services, automatic updates, firewall rules, or remote-code execution without an approved phase and security review.
- Use least privilege, bounded execution, explicit error reporting, and minimal dependencies. Do not hide failures to make checks pass.
- Keep documentation aligned with actual validation. Mark unavailable platform checks as NOT RUN or BLOCKED.
- Do not commit, push, publish, merge upstream, or overwrite user changes without explicit authorization.
- When user-visible behavior changes, update both README versions and the relevant document in `docs/`; see `docs/DEVELOPMENT.md`, `docs/TESTING.md`, and `SECURITY.md` for detailed rules.
