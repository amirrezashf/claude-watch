# Phase 11 — Connection quality monitoring

## Status

**PARTIAL / active measurement BLOCKED.** The repository now has deterministic,
in-memory quality measurement models and terminal capability reporting on macOS
and Windows. It has no product-owned, validated `ENFORCED` adapter, so it sends
no ICMP echo, performs no DNS resolution, starts no worker, and retains no
measurement history. This is a deliberate enforcement-contract boundary, not a
zero-quality result.

## Measurement contract

Each potential result is scoped to exactly one numeric global destination, IP
family (`ipv4` or `ipv6`), `icmp-echo` method, and network generation. Results
are never combined across destinations, address families, methods, or network
generations. The bounded future defaults are IPv4 `1.1.1.1`, IPv6
`2606:4700:4700::1111`, four probes per batch (3–10 allowed), a minimum of
three transmitted samples, a 30-second minimum interval, 5-second batch
deadline, and 1-second per-probe deadline. Destinations are numeric global IP
addresses so a future ICMP batch does not need destination DNS resolution.

- RTT is the median of successful ICMP echo RTTs in milliseconds.
- Jitter is the mean absolute difference of successive successful RTTs in the
  same uninterrupted reply sequence, in milliseconds. A timeout, local error,
  or cancellation breaks the sequence.
- Packet loss is `timeouts / (replies + timeouts) * 100`. Local execution
  errors and cancelled samples are separately reported and excluded from both
  numerator and denominator.
- A batch with fewer than three transmitted probes, fewer than two successful
  replies, or no adjacent successful pair is `UNKNOWN`; unavailable values are
  rendered as unavailable, never `0`.
- Stability is an explainable rolling observation: `STABLE` requires a `GOOD`
  window with every transmitted probe answered; `VARIABLE` represents a `FAIR`
  window or partial reachability; `UNSTABLE` represents `POOR`; incomplete
  evidence is `UNKNOWN`. A class change needs two consecutive known rolling
  windows. `UNKNOWN` applies immediately and never retains a prior healthy
  display.

Thresholds are deliberately initial and configurable with
`CLAUDE_WATCH_QUALITY_GOOD_RTT_MS`, `CLAUDE_WATCH_QUALITY_GOOD_JITTER_MS`,
`CLAUDE_WATCH_QUALITY_GOOD_LOSS_PERCENT`,
`CLAUDE_WATCH_QUALITY_FAIR_RTT_MS`, `CLAUDE_WATCH_QUALITY_FAIR_JITTER_MS`, and
`CLAUDE_WATCH_QUALITY_FAIR_LOSS_PERCENT`: `GOOD` defaults to median RTT <=100
ms, jitter <=40 ms, and loss <=5%; `FAIR` defaults to <=200 ms, <=80 ms, and
<=20%; every other complete window is `POOR`.

## Configuration and privacy

`CLAUDE_WATCH_QUALITY_MONITORING` defaults to `disabled`; `enabled` only makes
the capability gate visible in this release. The other validated variables are
`CLAUDE_WATCH_QUALITY_INTERVAL_MS`, `CLAUDE_WATCH_QUALITY_TIMEOUT_MS`,
`CLAUDE_WATCH_QUALITY_PROBE_TIMEOUT_MS`, `CLAUDE_WATCH_QUALITY_SAMPLE_COUNT`,
`CLAUDE_WATCH_QUALITY_MINIMUM_SAMPLES`, `CLAUDE_WATCH_QUALITY_IPV4_DESTINATION`,
and `CLAUDE_WATCH_QUALITY_IPV6_DESTINATION`.

An ICMP recipient can observe the source address and timing of a future probe.
Before any active implementation, the operator must accept that disclosure and
the project must have a validated native enforcement adapter. Route inspection
alone is insufficient. The feature must never alter a firewall, VPN, route,
DNS, proxy, privilege, or process policy; `POOR` or `UNKNOWN` quality cannot
stop Claude, claim VPN disconnection, or relax protection.

## Lifecycle and current evidence

Network-generation changes and resume invalidate quality observations; a future
worker must use the Phase 03 single-flight schedule, cancellation, bounded
history, backoff, and generation checks before publishing a result. Late,
cancelled, malformed, localized, permission-denied, unsupported-tool, and
obsolete results must remain `UNKNOWN`/`UNAVAILABLE`, not packet loss.

The Bash fixture suite validates calculations, loss boundaries, local-error and
cancellation separation, insufficient evidence, threshold classification,
hysteresis, destination validation, and the mandatory enforcement gate. The
PowerShell fixture additions are present but NOT RUN because Windows execution
is outside the authorized project scope. No real ICMP, controlled-loss, VPN
transition, CPU/memory/request-rate, or route-coverage experiment was run.

## References

- [RFC 3393](https://www.rfc-editor.org/rfc/rfc3393.html) defines IP packet
  delay variation; this phase uses an explicitly documented RTT approximation,
  not a claim of one-way-delay measurement.
- [Test-Connection](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/test-connection?view=powershell-5.1)
  documents Windows ICMP echo and its count/timeout/family controls. A future
  PowerShell 5.1 worker must use only supported parameters and parse objects,
  never localized console text.
