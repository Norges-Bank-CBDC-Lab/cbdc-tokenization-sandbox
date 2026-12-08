# Dependabot rollup, 2026-12-08 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-12-08) | See the design |
| 2 Edits | Done (2026-12-08) | No package name added |
| 3 Gate | Done (2026-12-08) | Node 26.12.1 locally; CI runs the pinned 26.13.1 |
| 4 Runtime | Done (2026-12-08) | Images use the pinned Node 26.13.1 base |
| 5 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

- `npm ci` accepts the lockfile and leaves it unchanged; `npm audit` reports 0 vulnerabilities.
- NB Bond API: lint, format check, build, test type check, jest (40 suites, 309 tests). NB UI:
  format check, lint, vitest (27 files, 139 tests), build. `bid-encryption` and `bid-submitter`
  type check.
- `openapi.json` regenerates identical. The `bid-submitter` CLI help runs;
  `bid-encryption --help` prints its usage and exits 1, as before.
- Repository checks pass: hygiene, links, licences, node version, image pins, image hash inputs,
  Besu baseline.
- `npm ls --all` exits 1 both before and after, with the same problems apart from the new `vitest`
  version numbers.

## Not Verified

- The local sandbox cluster with Besu and the gateway was not started.
- The NB UI was not checked in a browser; its bumps are build and test tooling.

## Session Handoff

Change committed on `feature/dependabot-rollup-2026-12-08`. Next: PR against `development`, merge on
the operator's go-ahead. Dependabot should then close the five satisfied pull requests.
