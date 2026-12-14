# Dependabot rollup, 2026-12-08 — Implementation Plan

**Status:** Implemented — shipped in the same PR as the change; archived 2026-12-08
**Created:** 2026-12-08
**Scope:** `package-lock.json`, `services/nb-bond-api/package.json`, `services/nb-ui/package.json`, `docs/DOCUMENTATION_INDEX.md`, `docs/plans/archive/dependabot-rollup-2026-12-08/`
**Intent:** [`intent.md`](intent.md) · **Design:** [`design.md`](design.md) · **Progress:** [`progress.md`](progress.md)

## Plan Order

```text
Phase 1  Read the changes, usage and each bot lockfile diff
Phase 2  Edit pins, merge the lockfile entries
Phase 3  npm ci and the full local gate
Phase 4  Image build and ingestion run
Phase 5  Archive the folder, PR, merge on go-ahead
```

## Rollback

Revert the commit and rebuild the images. The ingestion database stays readable by the old version.

## Done Criteria

- [x] Five bumps in, no new package; gate and ingestion run pass.
- [ ] PR merged on go-ahead.
