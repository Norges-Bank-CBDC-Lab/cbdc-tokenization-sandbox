# NB UI nginx 1.30.8 — Implementation Plan

**Status:** Implemented — shipped in the same PR as the change; archived 2026-11-30
**Created:** 2026-11-30
**Scope:** `services/nb-ui/Dockerfile`, `common/images.yaml` (comment), `services/nb-ui/DEVELOPMENT.md`, `docs/ARCHITECTURE.md`, `docs/KNOWN_ISSUES.md`, `docs/THIRD_PARTY_NOTES.md`, `THIRD_PARTY_LICENSES.md`, `docs/DOCUMENTATION_INDEX.md`, `docs/plans/archive/nb-ui-nginx-1-30-8/`
**Intent:** [`intent.md`](intent.md) · **Design:** [`design.md`](design.md) · **Progress:** [`progress.md`](progress.md)

## Plan Order

```text
Phase 1  Fix list, base inspection, baseline render and package comparison
Phase 2  Upgrade step, image comparison, negative builds
Phase 3  Roll in the local sandbox, pages, docs and checks
Phase 4  Archive the folder, PR, merge on go-ahead
```

## Phase 1: Evidence

Read the nginx 1.30.7 and 1.30.8 changes against the effective configuration; list the base's
packages, keys and ownership; render the nine NB UI pages on the deployed 1.30.6 image; compare the
installed packages with Alpine's security database.

## Phase 2: Upgrade step

Add the step to the runtime stage. Compare the old and new image (files, owners, modes, `/etc/nginx`,
bundle, package names, image config). Build once with a missing version and once with a wrong key
checksum.

## Phase 3: Roll and checks

`./services/nb-ui/nb-ui.sh start`; `nginx -v` and `nginx -t` in the pod; render the nine pages again;
UI lint, tests and build; the repository checks. The NB UI image tag changes because the Dockerfile
is an input of its content hash.

## Phase 4: PR

Archive the folder, open the PR against `development`, merge only on the operator's go-ahead.

## Rollback

Revert the commit and run `./services/nb-ui/nb-ui.sh start`; the previous tag is still in the local
registry.

## Done Criteria

- [x] nginx 1.30.8 in the built and running image, configuration, owners and bundle unchanged.
- [x] Docs and register updated; checks pass.
- [ ] PR merged on go-ahead.
