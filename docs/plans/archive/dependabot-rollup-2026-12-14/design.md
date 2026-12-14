# Dependabot rollup, 2026-12-14 — Design

The changed lockfile entries are copied from the Dependabot branches into the lockfile of
`development`, entry by entry. The incidental movements in those branches (removed
`@babel/plugin-syntax-*` entries) are left out.

## `helmet` 9

Breaking changes in 9.0.0: Node 22 or later (the repository runs 26); Content-Security-Policy
directive values must be a string, array or `Set`; a `Strict-Transport-Security` `max-age` of about
100 years or more is rejected; an empty `Referrer-Policy` is rejected; some invalid options now
throw. The NB Bond API calls `helmet()` with no options, so none applies and the defaults are
unchanged.

## Held

- `vite` 8.4.0 and later declare `napi-windows-process-start-time`, an optional Windows-only
  package that is not in the tree.
- `@babel/core` 8.1.5 declares `@types/convert-source-map`, which is not in the tree.

Neither update carries a security fix. See `docs/KNOWN_ISSUES.md`.
