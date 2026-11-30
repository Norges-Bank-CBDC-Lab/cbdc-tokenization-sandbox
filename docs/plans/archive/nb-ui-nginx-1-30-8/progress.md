# NB UI nginx 1.30.8 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-11-30) | Fix list, base inspection, baseline render, package comparison |
| 2 Upgrade step | Done (2026-11-30) | Two corrections found by the image comparison, below |
| 3 Roll and checks | Done (2026-11-30) | Rolled in the local sandbox; checks pass |
| 4 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Found While Building

- The upgrade left `nginx.conf.apk-new` and `conf.d/default.conf.apk-new` in the image.
- It reset six entries under `/etc/nginx` from uid 101, group-writable, to `root:root`.

Both are corrected in the same layer; the comparison below is of the corrected image.

## Verified Claims

- In the built image and the running pod: nginx 1.30.8, the four modules at 1.30.8, `nginx -t`
  successful, uid 101. `nginx -T` output is identical to the base's.
- Old image (1.30.6) against new: 70 packages with the same names before and after; no owner, mode or
  type change; no content change under `/etc/nginx`; the 11 files of the web bundle are
  byte-identical; user, entrypoint, command, ports and stop signal unchanged. Files differ where
  expected: five library files replaced by newer versions, the three removed emSign roots (ECC G3,
  ECC C3 and C1) and their links, and `apk/world`, `ca-certificates.conf` and the CA bundle. The
  trust store goes from 121 to 118 certificates; "emSign Root CA - G1" stays. `docker image inspect`
  reports the image about 36 MB larger.
- Package comparison with Alpine's security database: base, 67 fixed CVE entries in 9 source
  packages; built image, none. No image scanner (trivy, grype) was available. nginx.org's advisory
  page lists no advisory that affects 1.30.8.
- A build that asks for `nginx=1.30.99-r1` stops with "unable to select packages"; a build with a
  wrong key checksum stops at the checksum.
- The runtime stage also builds for `linux/amd64` under emulation: nginx 1.30.8, `nginx -t`
  successful, uid 101, base ownership, no recorded Alpine fix missing. The full image was not built
  or run on an amd64 host.
- Rolled with `./services/nb-ui/nb-ui.sh start`; the pod is ready with no restarts and no error log
  lines. The nine NB UI pages rendered in a headless Chromium the same as on 1.30.6 (title, text
  length, table rows, links, heading), with no console error, exception, failed request or 4xx.
- UI lint, 139 tests in 27 files, and the build pass; the repository checks pass.

## Follow-ups

- Drop the upgrade step when the pinned base ships nginx 1.30.8 or later with these package versions.
- The weekly pin report lists Besu 26.11.3 as newer; not assessed here.

## Session Handoff

Change committed on `feature/nb-ui-nginx-1-30-8`. The local stack runs the new NB UI image. Next: PR
against `development`, merge on the operator's go-ahead.
