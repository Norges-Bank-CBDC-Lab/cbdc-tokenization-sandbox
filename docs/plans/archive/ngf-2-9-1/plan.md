# NGINX Gateway Fabric 2.9.1 — Implementation Plan

**Status:** Implemented — shipped in the same PR as the change; archived 2026-11-30
**Created:** 2026-11-30
**Scope:** `common/versions.yaml`, `common/images.yaml`, `common/helpers.sh`, `infra/gateway/templates/nodeport-config.yaml`, `scripts/verification/check-image-pins.py`, `scripts/verification/README.md`, `infra/DEVELOPMENT.md`, `docs/KNOWN_ISSUES.md`, `docs/THIRD_PARTY_NOTES.md`, `docs/DOCUMENTATION_INDEX.md`, `docs/plans/archive/ngf-2-9-1/`
**Intent:** [`intent.md`](intent.md) · **Design:** [`design.md`](design.md) · **Progress:** [`progress.md`](progress.md)

## Plan Order

```text
Phase 1  Upstream notes, digests, CRD and chart comparison, dry runs, live baseline
Phase 2  Version, image pins, deploy flags, checker
Phase 3  In-place upgrade, verification, full sandbox start
Phase 4  Docs, archive, PR, merge on go-ahead
```

## Phase 3: Upgrade and verification

1. With a 4 Hz probe on all four hostnames, run `./infra/infra.sh start`.
2. Check pods, images, conditions, the policy, `nginx -T` against the baseline, every hostname, the
   event stream, the Blockscout pages and websocket, and RPC on 8545.
3. Run `./sandbox.sh start` on top.

Recovery: see "Gateway API 1.7.0 CRDs block a downgrade" in `docs/KNOWN_ISSUES.md`.

## Done Criteria

- [x] Gateway on 2.9.1 with pinned images; checks pass.
- [x] Live upgrade verified against every acceptance row, with one finding handled and documented.
- [ ] PR merged on go-ahead.
