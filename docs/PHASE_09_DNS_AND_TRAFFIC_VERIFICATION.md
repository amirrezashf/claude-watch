# Phase 09 — DNS and application traffic verification

## Status

**PARTIAL.** The repository now has deterministic evidence models and a
read-only, privacy-minimizing configuration observation. It has no validated
DNS-flow or per-application flow-attribution capability. macOS live flow
verification is **BLOCKED** by the cancelled native enforcement delivery and
missing isolated traffic proof. Windows execution and validation are **NOT
RUN** because that platform is outside the authorized scope.

## Evidence model

| Evidence | Meaning | Result |
| --- | --- | --- |
| DNS configuration | Resolver/interface/search/local-stub counters only | `CANDIDATE` or `ABSENT`; never a leak verdict |
| Authorized observer reports unauthorized DNS flow | Resolver flow violates the approved policy | `ERROR: confirmed-unauthorized-dns-flow` |
| Authorized observer reports approved split DNS | Explicit split-DNS exception was used | `VERIFIED: approved-split-dns-exception` |
| Missing or incomplete DNS-flow attribution | No trustworthy flow verdict | `UNAVAILABLE` or `UNKNOWN` |
| Authorized observer reports application egress outside the selected tunnel | Confirmed application-path violation | `ERROR: confirmed-unauthorized-application-egress` |
| Authorized observer reports an attributed selected-tunnel application flow | Limited observed-path result | `VERIFIED: app-flow-on-selected-tunnel` |
| Delegated, proxy, QUIC, or system-mediated path without attribution | Path cannot be assigned safely | `UNKNOWN` |

`VERIFIED` in this table describes only the reported, bounded observation. It
does not prove all DNS/application traffic was protected or that no other leak
exists. A configured public resolver is not automatically unauthorized, and an
approved split-DNS resolver is not a leak.

## Current implementation and privacy

macOS invokes `scutil --dns` read-only and immediately reduces output to
counts. Windows has an equivalent `Get-DnsClientServerAddress` count-only
provider. No resolver IP, search suffix, queried name, destination, payload,
or flow metadata is rendered or persisted. DNS health from Phase 05 remains a
separate diagnostic result.

No live DNS or application-flow collector runs. The monitor does not invoke
packet capture, `lsof`, `nettop`, `Get-NetTCPConnection`,
`Get-NetUDPEndpoint`, an active DNS probe, an HTTP probe, or a remote receiver.
This avoids collecting unrelated traffic and avoids using a route-only path to
generate evidence. The pure active-probe gate requires fresh `VERIFIED` VPN
and routing observations plus actual `ENFORCED` adapter status; the current
adapter state is `UNAVAILABLE`.

## Validation

| Platform | Result | Evidence |
| --- | --- | --- |
| macOS Bash 3.2-compatible fixtures | PASS | `bash ./tests/bash/test-core.sh`; configuration parsing and classifier cases only |
| macOS isolated-lab preflight fixture | PASS | `bash ./tests/bash/test-phase09-lab-readiness.sh`; checks declared laboratory inputs without capture or network activity |
| macOS enforcement preflight | BLOCKED | `bash ./tools/check-macos-enforcement-readiness.sh`: full Xcode, a native provider project, and a content-filter entitlement manifest are missing |
| macOS live DNS/application flow validation | BLOCKED | No product-owned enforcement/attribution adapter or authorized isolated traffic environment |
| Windows fixtures | NOT RUN | Windows execution is outside current scope |
| Windows live validation | BLOCKED | No authorized Windows environment or validated WFP/flow observer |

## Future acceptance evidence

A capability cannot be marked complete without an approved isolated
environment, owned or authorized DNS/traffic destinations, known positive
controls, simultaneous physical/tunnel visibility, application identity
attribution, IPv4/IPv6 TCP/UDP/QUIC coverage where supported, delegated
resolver/proxy handling, receiver-side evidence when applicable, generation
invalidation, and cleanup proof. Never disable live user protection to create
a leak case.

## Official references

- [Apple DNS settings and encrypted DNS](https://developer.apple.com/documentation/networkextension/dns-settings)
- [Apple tunnel DNS settings](https://developer.apple.com/documentation/networkextension/netunnelnetworksettings/dnssettings)
- [Microsoft Get-DnsClientServerAddress](https://learn.microsoft.com/powershell/module/dnsclient/get-dnsclientserveraddress)
- [Microsoft Get-NetTCPConnection](https://learn.microsoft.com/powershell/module/nettcpip/get-nettcpconnection)
- [RFC 8484: DNS over HTTPS](https://www.rfc-editor.org/rfc/rfc8484)
- [RFC 7858: DNS over TLS](https://www.rfc-editor.org/info/rfc7858/)
