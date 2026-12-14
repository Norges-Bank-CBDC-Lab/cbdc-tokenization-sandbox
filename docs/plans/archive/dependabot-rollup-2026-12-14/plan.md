# Dependabot rollup, 2026-12-14 — Plan

1. Evidence: read the five branches, the declared dependencies of each new version and `npm audit`.
2. Edits: exact pins in the workspace manifests, lockfile entries, header test.
3. Gate: `npm ci`, lint, format, tests and builds for both services, repository checks.
4. PR against `development`; merge on the operator's go-ahead.
