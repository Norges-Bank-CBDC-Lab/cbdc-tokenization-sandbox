# Dependabot rollup, 2026-12-16 — Plan

1. Read each release's notes and advisories; compare resolved dependency sets before and after.
2. Transplant the lockfile entries, keep exact versions in `package.json`, edit the name service
   requirements.
3. Run the API and UI gates in the pinned Node.js image; compare the name service's responses
   before and after against a throwaway database.
4. Open the pull request; merging is the operator's call.
