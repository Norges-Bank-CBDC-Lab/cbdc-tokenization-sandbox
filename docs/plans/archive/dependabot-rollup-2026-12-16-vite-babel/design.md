# Dependabot rollup, 2026-12-16, `vite` and `@babel/core` — Design

| Update | Kind | Notes |
|---|---|---|
| `vite` 8.3.8 to 8.4.2 | development (NB UI build) | moves `rolldown` 1.2.19 to 1.4.0, `postcss` 8.5.32 to 8.5.35 and `source-map-js` 1.2.2 to 1.3.0 |
| `@babel/core` 8.1.2 to 8.1.7 | development (NB Bond API tests and lint) | moves the Babel 8 packages with it and `@types/jsesc` 2.5.1 to 3.0.3 |
| `semver` to 6.3.2 and 7.8.6 | development, transitive | GHSA-rfgr-cjwv-66j6 |
| nested `@babel/generator` 7.29.13 to 7.29.15 | development, transitive | GHSA-3fx7-qvcv-cffr; brings the nested `types`, `parser` and `helper-string-parser` to 7.29.15, which it requires |

The patch releases are the ones that carry the fixes, not the newest, which were days old.

Both new packages are MIT, development only and transitive, so the licence inventory, which lists
direct dependencies, does not change. `napi-windows-process-start-time` is optional, installs only
on Windows and carries two prebuilt native binaries.

The lockfile takes only the entries these updates need; the unrelated removals and moves in the
bot's lockfiles are not carried over.
