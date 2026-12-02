# ws 8.23.1 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-12-02) | See the design |
| 2 Edits | Done (2026-12-02) | One lockfile entry; none added or removed |
| 3 Gate | Done (2026-12-02) | Node 26.12.1 locally; CI runs the pinned 26.13.1 |
| 4 Running check | Done (2026-12-02) | About two minutes of machine time |
| 5 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

- `npm audit` before: 2 findings (high; `ws` and `ethers`), the same with and without dev dependencies.
  After: 0 in both.
- The lockfile diff is `ws` 8.21.0 to 8.23.1 (`version`, `resolved`, `integrity`); the integrity value
  matches the registry. `npm ci` accepts the lockfile unchanged.
- NB Bond API: lint, format check, build, test type check, 293 tests. NB UI: format check, lint, 139
  tests, build. Both CLIs type check. `openapi.json` regenerates identical. The repository checks pass.
- Running check, local sandbox, NB Bond API rebuilt (image tag `063e5a138adb`, build and roll 44
  seconds) and rolled in place: the pod runs `ws` 8.23.1 on Node 26.13.1 with no restart and no error
  or warning log line. Before the roll, the same pod type ran `ws` 8.21.0.
- Ten read endpoints answer 200 with bodies byte-identical to the baseline taken before the roll
  (bonds, auctions, bidders, central bank and its allowlist, banks, TBD tokens, registry, operations,
  the OpenAPI document). Health: head and last processed block equal, lag 0, no failures, after three
  new blocks.
- A script inside the pod used `ethers`' `WebSocketProvider` (through `ws`) against Besu's in-cluster
  WebSocket port: chain 2018, a block read, and a new-block event received, on 8.21.0 before and on
  8.23.1 after.

## Not Done

- No hostile-peer test of the fixed behaviour; the fix is taken from the upstream release.
- No full re-ingestion from block 0, and the first-party code does not use WebSockets.

## Session Handoff

Change committed on `feature/ws-8-23-1`. The local sandbox runs the new NB Bond API image. Next: PR
against `development`, merge on the operator's go-ahead.
