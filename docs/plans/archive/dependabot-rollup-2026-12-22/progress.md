# Dependabot rollup, 2026-12-22 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Edits | Done (2026-12-22) | Exact pins and the types pin |
| 2 Lockfile | Done (2026-12-22) | No package name added or removed |
| 3 Gate | Done (2026-12-22) | Node.js checks in the pinned `node:26.15.1` image |
| 4 Local stack | Done (2026-12-22) | Existing sandbox resumed; three images rebuilt |
| 5 PR | Done (2026-12-22) | Merge is the operator's call |

## Verified Claims

- `npm ci` accepts the lockfile. `npm audit` reports 0, with and without development
  dependencies.
- NB Bond API: lint, format check, build, jest (40 suites, 313 tests); `openapi.json`
  unchanged. NB UI: lint, format check, build, vitest (27 files, 139 tests). Both CLI type
  checks.
- NB UI build: the same files. Unminified, the differences are the bundler's inlining and
  call style.
- Name service: 22 installed packages in old and new; only `fastapi` and `uvicorn` differ.
  It runs `httptools` and `uvloop`, without `zttp` or `zuvloop`.
- Local stack: all pods ready; API health `ok` with no ingestion lag; `/v1/bonds`,
  `/v1/auctions`, `/v1/openapi.json` and the UI answer 200; malformed JSON answers 400 and
  an oversize body 413; the name service's protocols, lookup and batch-resolve routes answer
  200, and unknown names and addresses 404.

## Not Checked

- The NB UI in a browser, a bond or auction lifecycle, and an amd64 build.

## Found Along the Way

- With the sandbox stopped, `./infra/infra.sh registry-start` starts the registry and then
  fails, because it applies a ConfigMap to a cluster whose node is not running.
  `./sandbox.sh start` afterwards resumes the sandbox. Not changed here.
- `npm ls --all` exits 1 with the same eleven `invalid` entries before and after.
