# Dependabot rollup, 2026-12-16 — Design

| Update | Kind | Why it matters |
|---|---|---|
| `jose` 6.2.18 to 6.3.1 | runtime (NB Bond API token checks) | isolates the inputs of key resolvers |
| `jsdom` 31.0.1 to 31.2.0 | development (NB UI tests) | features and fixes; moves `bcp-47` and `bcp-47-match` a major |
| `@testing-library/user-event` 14.6.14 to 14.6.15 | development | one fix |
| `uvicorn` 0.47.0 to 0.56.0 | runtime (name service) | maintenance; drops Python 3.10, logs the request target as sent |
| `asyncpg` 0.31.0 to 0.32.0 | runtime (name service) | pool `min_size` changes meaning; the service opens single connections |
| `pydantic` 2.13.4 to 2.14.4 | runtime (name service) | fixes validation advisories in 2.14.0 and 2.14.2 |
| `typing-extensions` 4.15.0 to 4.16.0 | runtime (name service) | lets `anyio`, which is not pinned, resolve to 4.16.0 |

Held, because each adds a package: `fastapi` 0.167.0 (`opentelemetry-api`), `@babel/core` 8.1.7
(`@types/convert-source-map`), `vite` 8.4.2 (`napi-windows-process-start-time`). An intermediate
`fastapi` release without the new package (up to 0.141.1) does not contain the advisory fix, so it
was not substituted.

The lockfile takes only the entries these updates need; the unrelated removals in the bot's
lockfiles are not carried over.
