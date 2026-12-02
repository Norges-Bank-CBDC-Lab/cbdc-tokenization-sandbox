# ws 8.23.1 — Intent

**Status:** Approved (2026-12-02)
**Created:** 2026-12-02
**Requested by:** sandbox operator

## Outcome

The `ws` package in the dependency tree is 8.23.1, which fixes GHSA-37g9-w4hg-h9qr, with the NB Bond
API running on it and `npm audit` clean.

## Why This Change

GHSA-37g9-w4hg-h9qr (high, published 2026-12-01): a malicious peer can flood a `ws` endpoint with Ping
frames while it stops reading; the library buffers the automatic Pong replies until memory is
exhausted and the process is killed. It is fixed in 8.23.0. `ws` is a runtime dependency, reached
through `ethers`, so `npm audit --omit=dev` listed it (two high findings, `ws` and `ethers`) and the NB
Bond API image carries it. First-party code never opens a WebSocket.

## Scope

### In Scope

- The root `overrides` value for `ws` and its lockfile entry.
- A check on the running local sandbox.

### Out of Scope

- Any change to `ethers`, which is on its newest release.
- `jsdom` 31 (#401), which is not approved.

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| The lockfile changes only the `ws` entry; none is added or removed | Unreviewed dependency movement | structural diff, integrity compared with the registry |
| `npm audit` is clean, with and without dev dependencies | The advisory remains | audit before and after |
| `npm ci`, lint, format, type checks, tests, builds and `regen:openapi` pass | Regression from the bump | command output |
| The rebuilt NB Bond API runs on `ws` 8.23.1, answers its read endpoints as before, and ingestion follows new blocks with lag 0 | Runtime regression | running check |
| `ethers` opens a WebSocket through the new `ws` to a Besu node and receives a new-block event | Incompatibility between the two | smoke test in the pod |

## Constraints

- No new package. One PR against `development`. Public-repo rules apply.
