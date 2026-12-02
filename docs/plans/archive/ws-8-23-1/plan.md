# ws 8.23.1 — Implementation Plan

**Status:** Implemented — shipped in the same PR as the change; archived 2026-12-02
**Created:** 2026-12-02
**Scope:** `package.json`, `package-lock.json`, `docs/DOCUMENTATION_INDEX.md`, `docs/plans/archive/ws-8-23-1/`
**Intent:** [`intent.md`](intent.md) · **Design:** [`design.md`](design.md) · **Progress:** [`progress.md`](progress.md)

## Plan Order

```text
Phase 1  Versions, notes, ethers pin
Phase 2  Scratch resolve as donor; edit the override; copy one entry
Phase 3  npm ci, the local gate, audit before and after
Phase 4  Roll the NB Bond API; read endpoints, ingestion, WebSocket smoke
Phase 5  Archive the folder, PR, merge on go-ahead
```

## Rollback

Revert the commit and run `./services/nb-bond-api/nb-bond-api.sh start`; the previous image tag stays in the local registry.

## Done Criteria

- [x] `ws` 8.23.1, one lockfile entry, audit clean, gate passes.
- [x] Running check passes.
- [ ] PR merged on go-ahead.
