# NB UI nginx 1.30.8 — Intent

**Status:** Approved (2026-11-30)
**Created:** 2026-11-30
**Requested by:** sandbox operator

## Outcome

The NB UI image serves the bundle with nginx 1.30.8, with no change to its configuration, user, file
ownership or bundle.

## Why This Change

nginx 1.30.7 and 1.30.8 fix security issues, and image checks report the 1.30.6 in the NB UI image.
The runtime base `nginxinc/nginx-unprivileged` has no 1.30.7 or 1.30.8 image: its newest 1.30 push is
1.30.6, on 2026-10-19. Waiting for the base is no longer the plan.

## Scope

### In Scope

- A package-upgrade step in the runtime stage of `services/nb-ui/Dockerfile`: nginx and the modules
  the base ships, at exact versions from nginx.org's Alpine repository; Alpine packages with
  security fixes raised to minimum versions.
- Docs that describe the image, the certificate-authority register and the pin notes, and the
  out-of-date CodeQL entry in `docs/KNOWN_ISSUES.md`.

### Out of Scope

- Changing the base pin, the nginx configuration or the application.
- A move to the 1.31 line.
- Other pins that the weekly pin report lists.
- Any non-local rollout.

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| `nginx -v` reports 1.30.8 and `nginx -t` accepts the configuration, which is unchanged | The upgrade breaks or replaces the configuration | commands in the image and the pod, `nginx -T` comparison |
| The image runs as uid 101; the set of installed packages, the ownership and modes, and `/etc/nginx` contents match the base; the bundle is byte-identical | Silent drift of the runtime image | filesystem comparison of the old and new image |
| The build fails when a requested version is missing or the signing key differs | An unverified or partial upgrade ships | two negative builds |
| The new image rolls in the local sandbox and the nine NB UI pages render as before | Serving regression | headless render comparison |
| The package comparison shows no recorded Alpine fix missing | The upgrade misses a fix | secdb comparison before and after |
| UI lint, tests and build, and the repository checks pass | Repository drift | command output |

## Constraints

- No new package: the same packages as the base, at newer versions.
- One PR against `development`. Public-repo rules apply.
