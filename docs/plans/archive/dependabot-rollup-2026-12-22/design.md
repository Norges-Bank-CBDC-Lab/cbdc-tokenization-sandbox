# Dependabot rollup, 2026-12-22 — Design

**Intent:** [`intent.md`](intent.md) · **Plan:** [`plan.md`](plan.md)

| Package | From | To | What changes for this repository |
|---|---|---|---|
| `vite` | 8.4.2 | 8.4.4 | Brings `rolldown` 1.5.1 and `@oxc-project/types` 0.163.0 |
| `tsx` | 4.23.15 | 4.23.16 | Bug fixes, among them the transform cache |
| `typescript-eslint` | 8.73.0 | 8.76.0 | New rule options and fixes; lint stays clean |
| `@types/node` | 26.6.11 | 26.6.12 | Types only; `SANDBOX_TYPES_NODE_VERSION` moves with it |
| `prettier` | 3.9.10 | 3.10.3 | Minor release; no file in either workspace is reformatted |
| `fastapi` | 0.167.0 | 0.168.1 | Adds context-manager dependencies, which the name service does not declare |
| `uvicorn` | 0.56.0 | 0.58.0 | See below |

`uvicorn` 0.57.0 adds `--timeout-lame-duck`, which is off unless set; the name service's
start command does not set it. 0.58.0 makes `--http auto` and `--loop auto` prefer `zttp`
and `zuvloop` when they are installed. Neither is part of `uvicorn[standard]`, so the server
keeps `httptools` and `uvloop`.

None of the target versions has a published advisory (checked 2026-12-22). The lockfile
gains no package name: only entries the new pins require are changed, and the other
movements of a full resolve are left out.

Newer releases not taken: `vite` 8.4.5, `typescript-eslint` 8.77.0 and `fastapi` 0.168.4.
