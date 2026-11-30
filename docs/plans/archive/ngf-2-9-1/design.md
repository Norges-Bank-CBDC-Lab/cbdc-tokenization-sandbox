# NGINX Gateway Fabric 2.9.1 — Design

**Status:** Approved (2026-11-30)
**Created:** 2026-11-30
**Intent:** [`intent.md`](intent.md)

## Decision Summary

Move `charts.nginx_gateway_fabric` to 2.9.1. The deploy script already applies the Gateway API CRDs
and then NGF's own CRDs from that release before the chart upgrade, which is the order 2.9.0 asks
for. Pin the two images by tag and index digest and pass them to the chart as
`nginxGateway.image.*` and `nginx.image.*`.

## Current-State Evidence

| Finding | Evidence | Consequence |
|---|---|---|
| **Verified.** Index digests: control plane `sha256:7b4f9e1251d86c1d7c3633429f5d5a240ce697c560144357edb432ff743e702d`, data plane `sha256:ae4d54941cb6368eddb7e9500604d6ce0b4797f4d1c5e131051fcb53ebdde205`; both amd64 and arm64 | registry reads, 2026-11-30 | The pins |
| **Verified.** 2.9.0 requires Gateway API 1.7.0; 2.9.1 adds only dependency updates | upstream changelog | CRDs first |
| **Verified.** The 2.9.0 breaking changes concern session persistence, which this repository does not use | changelog, repository search | No manifest change |
| **Verified.** Gateway API 1.7.0 against 1.6.3 (standard channel): the HTTPRoute `retry` field, unique rule names for HTTPRoute and GRPCRoute, and reworded validation messages; served and storage versions unchanged; the `safe-upgrades` policy now refuses versions before 1.7.0 | rendered bundles compared | Existing objects stay valid; a downgrade needs the policy removed |
| **Verified.** NGF's own CRDs change additively (API-key authentication, `serviceMonitor`, `zoneSize: auto`, stream snippets, a payload-processor field); `ProxySettingsPolicy` is unchanged | CRD comparison | The sandbox policy stays valid |
| **Verified.** With chart defaults, the rendered non-CRD objects differ between 2.8.1 and 2.9.1 only in version strings | `helm template` diff | No chart behaviour change |
| **Verified.** The chart accepts `tag@digest` as an image tag, and the sandbox passed no chart values before | `helm template`, `helm get values` | Digest pinning needs only two image values each |
| **Verified.** Both CRD sets pass a server-side dry run against the running cluster | `kubectl apply --dry-run=server` | Safe to apply |
| **Verified.** The gateway images were not pinned by digest and are not in `registry-sync`: the cluster pulls them from ghcr.io by tag | `common/helpers.sh`, pod image IDs | Pinning is added; mirroring is left as it was |

## Why Pin Through Chart Values

The chart builds both image references from `repository` and `tag`, so the digest travels in the
tag. The control plane passes the data-plane reference to the pods it provisions. The pins live in
`common/images.yaml` like the other third-party images, so the pin report watches them, and the
checker ties their tags and the other copies of the version to `common/versions.yaml`.

## Rejected Alternatives

- **Version only, no digests.** Leaves the two gateway images as the unpinned third-party runtime
  images.
- **Mirroring the images into the local registry.** Changes the pull path; a separate decision.
- **A script step that restarts the controller after an upgrade.** A workaround for a status seen
  once, which no script reads; it is documented instead.

## Risks

- **Short outage** while the data plane is replaced.
- **Stale status** (seen here, upstream issue 6196): see `docs/KNOWN_ISSUES.md`.
- **Downgrade** needs the admission policy removed first.
- **Client-side apply limit** for the HTTPRoute CRD is close.
