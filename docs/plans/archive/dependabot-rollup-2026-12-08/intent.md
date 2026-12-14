# Dependabot rollup, 2026-12-08 — Intent

**Status:** Approved (2026-12-08)
**Created:** 2026-12-08
**Requested by:** sandbox operator

## Outcome

The five open Dependabot pull requests (#418 to #422) land in one reviewed change with one lockfile.

## Scope

### In Scope

- `@vitejs/plugin-react` 6.3.0 to 6.3.1, `@babel/preset-env` 8.0.7 to 8.1.5, `better-sqlite3`
  13.0.3 to 13.2.0, `@testing-library/user-event` 14.6.8 to 14.6.14 and `vitest` 5.1.1 to 5.1.2.

### Out of Scope

- Any new package.
- Closing the Dependabot pull requests by hand.

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| No package name enters the dependency tree | Unapproved dependency | structural lockfile diff |
| Every new or changed lockfile entry matches the registry | Tampered or stale entry | integrity comparison |
| `npm ci` accepts the lockfile without changing it | Inconsistent lockfile | command output |
| Lint, format, build, type checks and all test suites pass | Regression from a bump | command output |
| The NB Bond API image builds, and its ingestion produces the same database content as before | The one runtime bump, a native module | image runs against a test chain |
| The repository checks pass | Pin and inventory drift | script output |

## Constraints

- One PR against `development`. Public-repo rules apply.
