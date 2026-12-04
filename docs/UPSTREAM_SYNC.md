# Upstream synchronization record

Checked 2026-12-04 for Phase 14.

| Remote | Verified URL | Default branch |
| --- | --- | --- |
| `origin` | `https://github.com/amirrezashf/claude-watch.git` | `main` |
| `upstream` | `https://github.com/omidkorat/claude-watch.git` | `main` |

After a no-tags fetch, the merge base of `main` and `upstream/main` was
`c2e587e4d61a62b835640058f15cb2b1d7b5707f`. The fork was 27 commits ahead and
0 commits behind upstream. Therefore there were no upstream commits to import,
reject, or defer during this phase.

The fork-specific history adds the documented process-identity, observation,
launch-hardening, security-boundary, and validation work after that merge base.
Merging upstream automatically would add no value at this revision. Future
synchronization must fetch both verified remotes, recompute this relationship,
review each divergent upstream commit, preserve the fork's documented safety
contracts, and run affected regression checks before integration.
