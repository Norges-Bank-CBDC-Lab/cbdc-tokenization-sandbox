# Dependabot rollup, 2026-12-08 — Design

**Status:** Approved (2026-12-08)
**Created:** 2026-12-08
**Intent:** [`intent.md`](intent.md)

## Per Package

| Package | Upstream change | Used by | Decision |
|---|---|---|---|
| `better-sqlite3` 13.2.0 (**runtime**) | SQLite 3.53.4 to 3.54.1; musl detection reads `/proc/self/maps`; a locally compiled binary now loads before the shipped one; `unsafeMode()` throws on a closed database. 13.1.0 was marked not viable for a Windows Arm64 build failure, fixed in 13.1.1 | NB Bond API ingestion database | Take, after the runtime check below |
| `@babel/preset-env` 8.1.5 (dev) | 8.1.0 adds parser and transform support for several proposals; 8.1.1 to 8.1.5 are fixes. Drops its `babel-plugin-polyfill-corejs3` and `core-js-compat` dependencies | jest transform of NB Bond API; the config passes only `targets` | Take |
| `@vitejs/plugin-react` 6.3.1 (dev) | One hot-reload fix for a Vite 8.4 file-serving setting | NB UI build and dev server | Take |
| `@testing-library/user-event` 14.6.14 (dev) | Six patch releases, mostly implicit form submission and input values | NB UI tests | Take |
| `vitest` 5.1.2 (dev) | Fixes and performance | NB UI tests | Take |

## Lockfile Method

The entries that each bot lockfile changes were merged into the tracked lockfile, and every new or
changed entry's integrity was compared with the registry. The workspace entries keep exact pins.

- Six entries go: the `core-js` polyfill chain that the Babel preset no longer needs
  (`babel-plugin-polyfill-corejs3`, `core-js-compat`, `@babel/helper-define-polyfill-provider` and
  its nested helper, `lodash.debounce`), and the nested copy of `@vitejs/plugin-react`, which moves
  to the root.
- Transitive moves besides the Babel packages: `regjsparser` 0.14.1 to 1.0.1 (through
  `regexpu-core` 6.5.5), `@rolldown/pluginutils` 1.0.1 to 1.1.1, and the two `@vitest` packages.
- No licence changes. The root `@babel/core` pin stays at 8.1.2.
- Each bot pull request also removes four `@babel/plugin-syntax-*` entries that have nothing to do
  with its bump; they are left in place.

## Runtime Check for better-sqlite3

The NB Bond API image was built from its Dockerfile before and after the change and run against a
throwaway Foundry test chain with the sandbox contracts, not the local sandbox cluster.

1. The old image ingested a bond auction with two bids, through finalisation.
2. The new image opened that database and ingested three coupon payments up to maturity.
3. A resync from block 0, and fresh databases filled by the old and the new image, gave identical
   rows in every table that is rebuilt from the chain.
4. The old image read the database that the new image had written, so a revert needs no data step.
5. A `linux/amd64` build loaded the `linux-x64` binary and produced the same rows as `arm64`.
