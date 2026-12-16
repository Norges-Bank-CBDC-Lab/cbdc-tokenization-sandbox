# Dependabot rollup, 2026-12-16 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-12-16) | `fastapi`, `@babel/core` and `vite` held, see the design |
| 2 Edits | Done (2026-12-16) | No package name added |
| 3 Gate | Done (2026-12-16) | Node.js checks in the pinned `node:26.15.0` image |
| 4 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

- `npm ci` accepts the lockfile and leaves it unchanged; the ten changed entries match the
  registry's integrity values; `npm audit --omit=dev` reports 0.
- NB Bond API: lint, format check, build, jest (40 suites, 310 tests); `openapi.json` unchanged.
  NB UI: format check, lint, vitest (27 files, 139 tests), build. Both CLI type checks.
- Name service: the image built before and after gave the same status and body for 20 requests
  (every route, including invalid input) against a throwaway PostgreSQL.

## Found Along the Way

- `GET /api/v1/{chain_id}/addresses:lookup` without `address` answers 500, before and after: the
  query receives one argument more than it has parameters.
- `npm audit` reports a moderate `semver` advisory published 2026-12-15 in development
  dependencies. It is on `development` too and is not part of this change.

## Not Verified

- No local sandbox was started: the name service was not run behind the gateway or with the
  explorer, and no sign-in used `jose`.
- The NB UI was not checked in a browser.
