# NB UI nginx 1.30.8 — Design

**Status:** Approved (2026-11-30)
**Created:** 2026-11-30
**Intent:** [`intent.md`](intent.md)

## Decision Summary

Keep the 1.30.6 base pinned by digest and upgrade packages in the runtime stage. nginx and its four
modules come from nginx.org's Alpine repository at exact versions (`1.30.8-r1`, njs
`1.30.8.1.0.2-r1`); nginx.org keeps earlier versions there. Packages from Alpine's repository get
minimum versions, because a stable Alpine branch keeps only the newest build, so an exact pin would
stop building at the next Alpine update.

## Key Verification

apk verifies the repository index and packages against the keys in `/etc/apk/keys`. The base ships
nginx.org's `nginx_signing.rsa.pub`; its SHA-256 (`ff7cf138…fec87`) equals that of the file at
`https://nginx.org/keys/nginx_signing.rsa.pub` (compared 2026-11-30), and the build checks it before
installing. The repository is passed on the command line, so no repository entry stays in the image.

## What the 1.30.7 and 1.30.8 Fixes Reach Here

The NB UI image serves static files over plain HTTP/1.1 on port 8080 behind the gateway. Its
effective configuration (`nginx -T`, the base's default) has one `server` with `root` and `index`,
and no TLS, HTTP/2, HTTP/3, `alias`, `try_files`, `rewrite`, `resolver`, proxying, `mail` or
`stream` block, and it loads no module. None of the fixes below is reachable in that configuration.
The binary includes the TLS, HTTP/2, HTTP/3, mail and stream code, so a deployment that adds
configuration could reach some of them.

| CVE (fixed in) | Needs | Here |
|---|---|---|
| CVE-2026-125283 (1.30.7) | `try_files` with `alias` | not configured |
| CVE-2026-123007, CVE-2026-123633 (1.30.7) | HTTP/2 | not enabled |
| CVE-2026-121810 (1.30.7) | HTTP/3 | not enabled |
| CVE-2026-123634 (1.30.7) | `resolver` | not configured |
| CVE-2026-113425 (1.30.7) | mail proxy | not configured |
| CVE-2026-120967, CVE-2026-123640 (1.30.7) | `stream` with TLS client certificates or `ssl_preread` | not configured |
| CVE-2026-118899 (1.30.7) | reading a request body over TLS | no TLS |
| CVE-2026-132779 (1.30.8) | `ssl_early_data` | no TLS |

1.30.8 also fixes high CPU use with TLS connections to backends; the image has none.

## Other Alpine Packages

On 2026-11-30 Alpine's security database listed fixes newer than the base's packages in nine source
packages: nginx, curl, libxml2, openssl, expat, libxslt, brotli, musl and zlib (67 CVE entries,
nginx included). The static server does not run curl or load the XSLT module, serves no compressed
or TLS traffic and parses no XML, but the packages are in the image and image checks report them, so
the same step raises them. `ca-certificates` is raised to 20261020, which drops "emSign ECC Root
CA - G3" and closes the NB UI row of the certificate register. Six packages with newer builds and no
recorded security fix stay as they are (alpine-release, apk-tools and libapk, c-ares, tzdata,
zstd-libs).

## Keeping the Image the Same Otherwise

The nginx upgrade writes the package's default configuration to `*.apk-new` beside the kept
unprivileged configuration, and resets six entries under `/etc/nginx` to `root:root`. The same layer
removes the two copies and restores the base's setting (`chown -R 101:0`, `chmod -R g+w`), which the
base applies so that an arbitrary uid in group 0 can write there.

## Rejected Alternatives

- **Wait for the base.** No 1.30.7 or 1.30.8 image has been published.
- **Move the base to 1.31.** A change of release line for a patch-level need.
- **`apk upgrade` of everything.** Unbounded and less reviewable than named minimum versions.
- **Exact pins for the Alpine packages.** The build would break at the next Alpine update.

## Risks

- **Build-time network.** The layer needs nginx.org and the Alpine mirror unless cached.
- **Reproducibility.** The Alpine minimums can resolve to newer builds later.
- **No update signal.** The weekly pin report does not look inside the image.
