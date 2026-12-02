# npm audit, development tooling — Implementation Plan

**Status:** Implemented — shipped in the same PR as the change; archived 2026-12-02
**Created:** 2026-12-02
**Scope:** `package.json`, `package-lock.json`, `docs/KNOWN_ISSUES.md`, `docs/DOCUMENTATION_INDEX.md`, `docs/plans/archive/npm-audit-dev-tooling-2026-12/`
**Intent:** [`intent.md`](intent.md) · **Design:** [`design.md`](design.md) · **Progress:** [`progress.md`](progress.md)

## Plan Order

```text
Phase 1  Patched versions, parents, declared dependencies of the new versions
Phase 2  Scratch resolve as donor; edit overrides; copy four entries
Phase 3  npm ci, the local gate, audit before and after
Phase 4  Archive the folder, PR, merge on go-ahead
```

## Rollback

Revert the commit.

## Done Criteria

- [x] Three advisories cleared, four entries changed, none added or removed; gate passes.
- [ ] PR merged on go-ahead.
