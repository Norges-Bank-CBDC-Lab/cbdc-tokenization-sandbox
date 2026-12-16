# Dependabot rollup, 2026-12-16, `vite` and `@babel/core` — Plan

1. Transplant the lockfile entries and keep exact versions in `package.json`.
2. Run the API and UI gates in the pinned Node.js image, before and after.
3. Compare the built UI and open it in a browser.
4. Open the pull request; merging is the operator's call.
