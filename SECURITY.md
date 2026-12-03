# Security policy and current boundaries

## Current threat model

Claude Watch is a local, interactive helper. Its current mitigation is process termination based on a polling loop and heuristic VPN/time-zone observations. It is not designed to resist a compromised host, privileged attacker, DNS manipulation, process spoofing, process restart races, routing changes between polls, or untrusted repository content.

## Protection limitations

- Terminating a local process is not a firewall or network-level kill switch. Existing connections can transmit before or between polls, and other applications are outside scope.
- Phase 02 replaces macOS process-name authorization with an exact executable, verified bundle/signature, start-time, and parent-relation check. It deliberately excludes uncertain identities. It still cannot eliminate the small check-to-signal race or prove a process cannot respawn.
- The supported macOS path is only the locally verified official `/Applications/Claude.app` bundle. Moved, custom, ad-hoc-signed, or inaccessible Claude-shaped bundles are not terminated. This can leave a session running when metadata is unavailable; that is a deliberate safety trade-off.
- Claude Code/CLI and interpreter-hosted processes (including Node.js and shells) are unsupported. They are never selected from process arguments or working directories.
- Windows accepts only the exact root `Claude.exe` under a registered `Claude_pzs8sxrjxfjjc` AppX/MSIX install location, with readable path and creation metadata. Its helpers and other distributions are fail-closed. A Windows identity mismatch after the close request skips force termination; the remaining process is reported rather than guessed at.
- VPN interface/profile/adapter checks produce only a Phase 03 `CANDIDATE` observation and can produce false positives and false negatives. `VERIFIED` is not emitted yet. The policy fails closed for the existing Claude process-stop action when legacy evidence is absent, unknown, stale, or errored, but that action is not network enforcement. It does not validate or block a default route, tunnel endpoint, DNS, public IP, or application traffic path. Phase 04 owns routing verification; later phases own diagnostics and DNS/application validation.
- `internet`, `dns`, `routing`, `protection`, and `quality` state fields are deliberately `NOT_IMPLEMENTED` in Phase 03. The status display must not be interpreted as protection, leak prevention, or a kill switch.
- Time-zone state is not a security signal and changing it is privileged system state. A failed or cancelled change can leave the monitor in a blocked state but does not protect network traffic.
- The Finder launcher can clone and pull repository content before execution. It has no trusted revision or signature verification. Phase 12 owns its hardening. Do not execute its update or managed-clone paths for tests.

## Reporting a vulnerability

Do not open a public issue for a suspected security vulnerability. Contact the repository owner privately through the GitHub profile linked by the repository, include affected revision/platform, reproduction steps, impact, and a safe proof of concept. Do not include credentials, private addresses, or executable payloads. The project currently has no published response-time or bounty commitment.

## Safe testing

Use only the fixture tests in `tests/` for process, VPN, and termination scenarios. Do not start the interactive monitor or launcher when validating this repository. See [docs/TESTING.md](docs/TESTING.md).
