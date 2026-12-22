# Dependabot rollup, 2026-12-22 — Plan

1. Move the exact pins and `SANDBOX_TYPES_NODE_VERSION`.
2. Transplant the required lockfile entries from a scratch resolve.
3. Run the API, UI and CLI gates in the pinned Node.js image.
4. Build and start the local sandbox, and check the three rebuilt images.
5. Open the pull request; merging is the operator's call.
