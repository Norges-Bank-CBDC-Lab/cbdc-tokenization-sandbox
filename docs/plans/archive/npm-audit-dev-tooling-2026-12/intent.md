# npm audit, development tooling — Intent

**Status:** Approved (2026-12-02)
**Created:** 2026-12-02
**Requested by:** sandbox operator

## Outcome

The development-tooling advisories that `npm audit` and Dependabot report on `development`
(`minimatch`, `glob`, `cross-spawn`) are cleared with the smallest lockfile change, and no package
enters or leaves the dependency tree.

## Why This Change

On 2026-12-01 three advisories were published for packages that jest, eslint and
typescript-eslint pull in: `cross-spawn` below 7.1.0 (GHSA-ghv9-86vm-4v8m, critical, command
injection when spawning batch files on Windows), `glob` 13.0.5 to 14.0.5 (GHSA-qxr8-q827-836c,
`ignore` patterns lack a brace-expansion limit) and `minimatch` up to 11.0.7 (GHSA-cf2h-pxjq-68xw,
GHSA-c859-jr93-m5j4 and GHSA-hqmv-qgp3-jx75: quadratic compile time, an `escape()` mismatch and cache
growth). The repository floors `glob` and `minimatch` with root `overrides`; `cross-spawn` had none.
`npm audit --omit=dev` did not list any of them.

## Scope

### In Scope

- The three overrides and the lockfile entries they affect.

### Out of Scope

- The `ws` advisory (GHSA-37g9-w4hg-h9qr, high), which reaches the runtime dependency `ethers`; it
  needs its own change and a service check.
- `jsdom` 31 (#401), which is not approved.

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| The lockfile changes only the four affected entries; none is added or removed | Unreviewed dependency movement | structural diff, integrity compared with the registry |
| `npm audit` no longer lists the three packages, with and without dev dependencies | The advisories remain | audit before and after |
| `npm ci` accepts the lockfile unchanged; lint, format, type checks, tests, builds and `regen:openapi` pass | Regression from the bumps | command output |

## Constraints

- No new package. One PR against `development`. Public-repo rules apply.
