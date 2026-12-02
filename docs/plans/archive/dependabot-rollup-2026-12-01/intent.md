# Dependabot rollup, 2026-12-01 — Intent

**Status:** Approved (2026-12-01)
**Created:** 2026-12-01
**Requested by:** sandbox operator

## Outcome

The safe bumps among the five open Dependabot pull requests (#400 to #404) land in one reviewed
change with a minimal lockfile diff.

## Scope

### In Scope

- `tsx` 4.23.11 to 4.23.15, `@types/node` 26.6.5 to 26.6.11 (with the types pin in
  `common/node-version.env`), `zod-openapi` 6.0.2 to 6.0.3 and `@testing-library/jest-dom` 7.0.1 to
  8.0.0.

### Out of Scope

- `jsdom` 30.1.3 to 31.0.1: it brings six new transitive packages, which need explicit approval.
- Advisories that `npm audit` reports on the unchanged branch (published on 2026-12-01).
- A live sandbox run: no runtime output changes (see the design).

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| The lockfile changes only the four packages and the workspace pins; no package added or removed | Unreviewed dependency movement | structural diff, integrity compared with the registry |
| `npm ci` accepts the lockfile without changing it | Inconsistent lockfile | command output |
| NB Bond API lint, format, build, tests and test type check; NB UI format, lint, tests and build; both CLI type checks pass | Regression from a bump | command output |
| `openapi.json` regenerates byte-identical | The `zod-openapi` change alters the served document | `git diff` |
| The repository checks pass | Pin and inventory drift | script output |

## Constraints

- No new package.
- One PR against `development`. Public-repo rules apply.
