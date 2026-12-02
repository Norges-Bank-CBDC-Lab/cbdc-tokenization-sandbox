# npm audit, development tooling — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-12-02) | See the design |
| 2 Edits | Done (2026-12-02) | Four lockfile entries; none added or removed |
| 3 Gate | Done (2026-12-02) | Node 26.12.1 locally; CI runs the pinned 26.13.1 |
| 4 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

`npm audit` before: 20 findings (8 moderate, 11 high, 1 critical) from six advisories. After: 2 (high),
both from the `ws` advisory through `ethers`. Without dev dependencies: 2 before and 2 after, the same
`ws` advisory.

The lockfile diff is `minimatch` 11.0.4 to 11.0.10, `glob` 14.0.3 to 14.0.7, `cross-spawn` 7.0.6 to
7.1.2 and `@isaacs/nonrecursive-glob-match` 1.0.3 to 1.1.0; integrity values match the registry.
`npm ci` accepts the lockfile unchanged. NB Bond API: lint, format check, build, test type check, 293
tests. NB UI: format check, lint, 139 tests, build. Both CLIs type check. `openapi.json` regenerates
identical. The repository checks pass. `npm ls --all` exits 1 before and after with the same 258
lines, apart from the version in the existing override-mismatch lines for `minimatch`.

## Not Done

- The `ws` advisory (a runtime dependency).
- No sandbox run: the changed packages are not in the NB Bond API runtime image's code paths (dev
  tooling only); the image tags still move because the lockfile is a hash input.

## Session Handoff

Change committed on `feature/npm-audit-fixes-2026-12-02`. Next: PR against `development`, merge on the
operator's go-ahead.
