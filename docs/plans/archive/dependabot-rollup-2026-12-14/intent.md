# Dependabot rollup, 2026-12-14 — Intent

**Status:** Approved (2026-12-14)
**Created:** 2026-12-14
**Requested by:** sandbox operator

## Outcome

The open Dependabot updates that add no package land in one reviewed change with one lockfile.

## Scope

### In Scope

- `helmet` 8.3.0 to 9.0.0, `globals` 17.14.0 to 17.15.0 and `@azure/msal-browser` 5.30.0 to
  5.31.1 (with `@azure/msal-common` 16.17.0 to 16.18.0).

### Out of Scope

- Any new package. `vite` 8.4.2 and `@babel/core` 8.1.5 each add one, so they are held.
- Closing the Dependabot pull requests by hand.

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| No package name enters the dependency tree | Unapproved dependency | structural lockfile diff |
| Every changed lockfile entry matches the registry | Tampered or stale entry | integrity comparison |
| `npm ci` accepts the lockfile without changing it | Inconsistent lockfile | command output |
| Lint, format, build and all test suites pass | Regression from a bump | command output |
| The NB Bond API sends the same response headers as before | `helmet` major version | header comparison and a test |
| The repository checks pass | Pin and inventory drift | script output |

## Constraints

- One PR against `development`. Public-repo rules apply.
