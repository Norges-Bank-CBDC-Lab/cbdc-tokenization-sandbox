# NGINX Gateway Fabric 2.9.1 — Intent

**Status:** Approved (2026-11-30)
**Created:** 2026-11-30
**Requested by:** sandbox operator

## Outcome

The sandbox's gateway runs NGINX Gateway Fabric 2.9.1 (nginx 1.31.10) with the Gateway API 1.7.0
CRDs, upgraded in place, with every route, the Blockscout proxy-buffer policy and the Besu RPC
listener working as before.

## Why This Change

NGF 2.8.1 ships nginx 1.31.7. nginx 1.31.9 and 1.31.10 fix nginx security advisories, among them
CVE-2026-123007 (HTTP/2 flow control) and CVE-2026-118899 (request bodies over TLS). 2.9.1 is 2.9.0
plus dependency updates (nginx 1.31.10, NGINX Agent 3.12.5). The gateway serves plain HTTP only, so
this is mainly about not shipping a version that image checks and advisories flag.

## Scope

### In Scope

- The chart version, the Gateway API and NGF CRDs that the deploy script installs from that
  version, and the NodePort Service version label.
- Pins by tag and index digest for the two NGF images, passed to the chart, and the matching check.
- The certificate-authority register, notes on the downgrade guard and on anything the upgrade
  shows, and gateway documentation.
- A live in-place upgrade and verification.

### Out of Scope

- New 2.9 features, gateway configuration changes, and copying the gateway images into the local
  registry.
- A downgrade run, a fresh cluster, and any non-local rollout.

## Acceptance Criteria

| Criterion | Risk addressed | Verification evidence |
|---|---|---|
| NGF pods ready on the pinned digests; nginx 1.31.10; Gateway API bundle v1.7.0 | The upgrade did not take | pod images and image IDs, `nginx -v`, CRD annotation |
| GatewayClass, Gateway, listeners, routes and the `ProxySettingsPolicy` accepted and programmed; `proxy_buffer_size 8k` on the Blockscout route | Configuration is not applied | conditions, `nginx -T` |
| The generated configuration changes only in non-functional lines | Silent behaviour change | `nginx -T` diff |
| NB UI, NB Bond API (event stream held for a minute), Blockscout pages and websocket, and RPC on 8545 work | Routing regression | probes, headless render |
| The gap is measured; `./sandbox.sh start` succeeds on top | Outage and script idempotence | 4 Hz probe, script output |
| The checks pass | Pin drift | script output |

## Constraints

- No new image or program beyond the new versions of the two gateway images.
- One PR against `development`. Public-repo rules apply.
