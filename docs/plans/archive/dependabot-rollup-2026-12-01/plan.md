# Dependabot rollup, 2026-12-01 — Implementation Plan

**Status:** Implemented — shipped in the same PR as the change; archived 2026-12-01
**Created:** 2026-12-01
**Scope:** `package-lock.json`, `services/nb-bond-api/package.json`, `services/nb-ui/package.json`, `scripts/bid-encryption/package.json`, `scripts/bid-submitter/package.json`, `common/node-version.env`, `docs/DOCUMENTATION_INDEX.md`, `docs/plans/archive/dependabot-rollup-2026-12-01/`
**Intent:** [`intent.md`](intent.md) · **Design:** [`design.md`](design.md) · **Progress:** [`progress.md`](progress.md)

## Plan Order

```text
Phase 1  Read the changes, usage and each bot lockfile diff
Phase 2  Edit pins, copy the four lockfile entries
Phase 3  npm ci and the full local gate
Phase 4  Archive the folder, PR, merge on go-ahead
```

## Rollback

Revert the commit; no data or runtime state is involved.

## Done Criteria

- [x] Four bumps in, jsdom held with its reason; gate passes.
- [ ] PR merged on go-ahead.
