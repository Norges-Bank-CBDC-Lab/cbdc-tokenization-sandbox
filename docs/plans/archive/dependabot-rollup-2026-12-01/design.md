# Dependabot rollup, 2026-12-01 — Design

**Status:** Approved (2026-12-01)
**Created:** 2026-12-01
**Intent:** [`intent.md`](intent.md)

## Per Package

| Package | Upstream change | Used by | Decision |
|---|---|---|---|
| `tsx` 4.23.15 (dev) | Four patch releases of loader fixes; same dependencies | the `dev` and `regen:openapi` scripts of NB Bond API and the two bid CLIs | Take |
| `@types/node` 26.6.11 (dev) | Type definitions only | type checks of NB Bond API and the two CLIs | Take, with `SANDBOX_TYPES_NODE_VERSION` |
| `zod-openapi` 6.0.3 (**runtime**) | One fix in how a discriminated union's mapping is built, for options whose discriminator may be undefined | builds the OpenAPI document that NB Bond API serves; the `Bid` union on `state` is such a union, with a required discriminator | Take: the regenerated document is identical |
| `@testing-library/jest-dom` 8.0.0 (dev, major) | Drops Vitest below 5 (the repository has 5.1.1); reshapes its Vitest type declarations | NB UI test setup; the tests are JavaScript | Take |
| `jsdom` 31.0.1 (dev, major) | New CSS engine, parsing that pauses at blocking scripts, `@napi-rs/canvas` replaces `canvas` as the optional backend | NB UI test environment | **Hold**: see below |

## Why the #403 Check Failed

`validate-node-version` requires `@types/node` to equal `SANDBOX_TYPES_NODE_VERSION` in
`common/node-version.env`. Dependabot edits the manifests and the lockfile only. It is not a type
error, a flaky job or the older base. 26.6.11 stays on the runtime's major and below its minor line,
as the check requires.

## Why jsdom 31 Is Held

Its lockfile change adds six packages that are not in the tree: `bcp-47` 2.1.2, `bcp-47-match` 2.0.3,
`is-alphabetical` 2.0.1, `is-alphanumerical` 2.0.1, `is-decimal` 2.0.1 and `parse5-parser-stream`
8.1.1 (all MIT). It removes 15 entries other than the incidental ones below, and moves `entities` to
9.0.0 and `parse5` to 8.1.1. The repository rule is that a new dependency needs explicit approval, so
the bump waits for it. On its own pull request, the NB UI job passed with jsdom 31 on Node 26.13.1
(27 test files, 139 tests, build); the repository uses no canvas feature.

## Lockfile Method

Only the four packages' entries were copied from the bot lockfiles, after comparing each integrity
value with the registry; the workspace entries keep exact pins. Each bot pull request also removes
four `@babel/plugin-syntax-*` entries that have nothing to do with its bump; they are left in place.

## Runtime Check for zod-openapi

The library's output is the OpenAPI document, built when the service starts and served at
`/v1/openapi.json`. `npm run regen:openapi` writes that same object, and the result equals the
committed `openapi.json` byte for byte, so no live sandbox run was made.
