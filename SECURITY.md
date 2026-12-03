# Security policy and current boundaries

## Current threat model

Claude Watch is a local, interactive helper. Its current mitigation is process termination based on a polling loop and heuristic VPN/time-zone observations. It is not designed to resist a compromised host, privileged attacker, DNS manipulation, process spoofing, process restart races, routing changes between polls, or untrusted repository content.

## Protection limitations

- Terminating a local process is not a firewall or network-level kill switch. Existing connections can transmit before or between polls, and other applications are outside scope.
- Process-name matching can include an unrelated similarly named process and cannot establish application identity. Phase 02 owns the remediation.
- VPN interface/profile/adapter checks can produce false positives and false negatives; they do not validate a default route, a tunnel endpoint, DNS, public IP, or application traffic path. Phase 04 owns routing verification; later phases own diagnostics and DNS/application validation.
- Time-zone state is not a security signal and changing it is privileged system state. A failed or cancelled change can leave the monitor in a blocked state but does not protect network traffic.
- The Finder launcher can clone and pull repository content before execution. It has no trusted revision or signature verification. Phase 12 owns its hardening. Do not execute its update or managed-clone paths for tests.

## Reporting a vulnerability

Do not open a public issue for a suspected security vulnerability. Contact the repository owner privately through the GitHub profile linked by the repository, include affected revision/platform, reproduction steps, impact, and a safe proof of concept. Do not include credentials, private addresses, or executable payloads. The project currently has no published response-time or bounty commitment.

## Safe testing

Use only the fixture tests in `tests/` for process, VPN, and termination scenarios. Do not start the interactive monitor or launcher when validating this repository. See [docs/TESTING.md](docs/TESTING.md).
