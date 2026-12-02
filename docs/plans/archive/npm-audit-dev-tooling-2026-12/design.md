# npm audit, development tooling — Design

**Status:** Approved (2026-12-02)
**Created:** 2026-12-02
**Intent:** [`intent.md`](intent.md)

## Decision Summary

Raise the two existing overrides and add one: `minimatch` 11.0.4 to 11.0.10, `glob` 14.0.3 to
14.0.7, and `cross-spawn` to 7.1.2. Each is the newest release of its current line, so nothing moves
to a new major (`glob` 15 and `cross-spawn` 8 exist and are not taken).

## Evidence

| Package | Patched in | Pulled in by | Fix |
|---|---|---|---|
| `minimatch` | 11.0.7 (high), 11.0.8 (both moderate) | eslint, `@typescript-eslint/typescript-estree`, `glob`, `test-exclude` | override to 11.0.10 |
| `glob` | 14.0.6 | `@jest/reporters`, `jest-config`, `jest-runtime`, `test-exclude` | override to 14.0.7 |
| `cross-spawn` | 7.1.0 | eslint, `execa` | new override, 7.1.2; the parents ask for `^7.0.x` |

The declared dependencies of the new versions equal those of the old ones, except that `minimatch`
11.0.10 asks for `@isaacs/nonrecursive-glob-match` `^1.1.0` (the tree had 1.0.3) and `glob` 14.0.7 asks
for `minimatch` `^11.0.5`. Both resolve to packages already in the tree, so no package is added.

## Lockfile Method

npm does not re-apply a changed override to an existing lockfile. A scratch copy was resolved from
scratch with `--legacy-peer-deps` and used as a donor; only the four entries were copied from it,
after comparing each integrity value with the registry. The donor also moved `brace-expansion` and
`path-scurry` within their ranges; those are incidental and were left.

## Not in This Change

The `ws` advisory. The root override pins 8.21.0 because `ethers` declares that exact version; first-party
code never opens a WebSocket, but the package is in the NB Bond API image. The fix is a new override
value (8.23.1) and a runtime service check.
