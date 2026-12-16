# Dependabot rollup, 2026-12-16, `vite` and `@babel/core` — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Edits | Done (2026-12-16) | Two approved package names added, no other |
| 2 Gate | Done (2026-12-16) | Node.js checks in the pinned `node:26.15.0` image, before and after |
| 3 Build and browser | Done (2026-12-16) | Both builds served locally with a stub API |
| 4 PR | Done (2026-12-16) | Merge is the operator's call |

## Verified Claims

- `npm ci` accepts the lockfile and leaves it unchanged. `npm audit` goes from one moderate
  finding (`semver`) to none; `npm audit --omit=dev` reports 0 before and after.
- NB Bond API: lint, format check, build, jest (40 suites, 310 tests); `openapi.json` unchanged.
  NB UI: format check, lint, vitest (27 files, 139 tests), build. Both CLI type checks.
- NB UI build: the same files, with identical CSS and HTML. In unminified builds the differences
  are the bundler's helpers and output style, and Vite now retries a stylesheet whose preload
  failed. No application code differs.
- Browser: every route and the new-bond dialog render the same before and after, the lazy chunks
  load with the same exports, and no script error is raised.

## Found Along the Way

- `npm ls --all` exits 1 with four `invalid` entries, before and after.
- `npm install --package-lock-only` prunes four `@babel/plugin-syntax-*` entries from the old
  lockfile as well; they are left as they are.

## Not Verified

- No local sandbox was started, so no page was checked with data from a running API.
