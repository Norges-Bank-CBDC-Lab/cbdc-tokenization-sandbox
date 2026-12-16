# Dependabot rollup, 2026-12-16 — Intent

Take the open Dependabot updates that are sound and add no new package, as one change:
`jose`, `jsdom`, `@testing-library/user-event`, `uvicorn`, `asyncpg`, `pydantic` and
`typing-extensions`. Leave out `fastapi`, `@babel/core` and `vite`, each of which would bring a
package the repository does not have.

Done when the API, UI and name service checks pass and the held updates are recorded in
`docs/KNOWN_ISSUES.md`.
