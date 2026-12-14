# Dependabot rollup, 2026-12-14 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-12-14) | `vite` and `@babel/core` held, see the design |
| 2 Edits | Done (2026-12-14) | No package name added |
| 3 Gate | Done (2026-12-14) | Run in the pinned `node:26.15.0` image |
| 4 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

- `npm ci` accepts the lockfile and leaves it unchanged; `npm audit` reports 0 vulnerabilities.
- NB Bond API: lint, format check, build, jest (40 suites, 310 tests); `openapi.json` regenerates.
  NB UI: format check, lint, vitest (27 files, 139 tests), build.
- Response headers of the NB Bond API are the same with `helmet` 8.3.0 and 9.0.0 on a 200, a 400,
  a 404 and a CORS preflight (dates and per-request counters left out). A test now pins the
  security headers.

## Not Verified

- The local sandbox cluster was not started and no image was rebuilt.
- The NB UI was not checked in a browser, and sign-in with the authentication library was not run.
