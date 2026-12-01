# Dependabot rollup, 2026-12-01 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-12-01) | See the design |
| 2 Edits | Done (2026-12-01) | No package added or removed |
| 3 Gate | Done (2026-12-01) | Node 26.12.1 locally; CI runs the pinned 26.13.1 |
| 4 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

- `npm ci` accepts the lockfile and leaves it unchanged.
- NB Bond API: lint, format check, build, test type check, jest (39 suites, 293 tests). NB UI: format
  check, lint, vitest (27 files, 139 tests), build. `bid-encryption` and `bid-submitter` type check.
- `openapi.json` regenerates identical. The `bid-submitter` CLI help runs through `tsx`;
  `bid-encryption --help` prints its usage and exits 1, as on the unchanged branch.
- Repository checks pass: hygiene, links, licences, node version, image pins, image hash inputs,
  Besu baseline.
- `npm ls --all` and `npm audit` exit 1 both with and without this change: the same 258 `npm ls`
  lines, and the same audit report.

## Found, Not Changed

- `npm audit` reports 11 findings (10 moderate, 1 critical) from two advisories published on
  2026-12-01: `cross-spawn` below 7.1.0 (GHSA-ghv9-86vm-4v8m, Windows command injection) and `glob`
  13.0.5 to 14.0.5 (GHSA-qxr8-q827-836c, the root override pins 14.0.3). `npm audit --omit=dev`
  reports none. They need their own change.

## Session Handoff

Change committed on `feature/dependabot-rollup-2026-12-01`. Next: PR against `development`, merge on
the operator's go-ahead. Dependabot should then close the four satisfied pull requests; #401 stays.
