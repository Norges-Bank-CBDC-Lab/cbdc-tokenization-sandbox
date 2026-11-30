# NGINX Gateway Fabric 2.9.1 — Progress

**Plan:** [`plan.md`](plan.md)

## Phase Log

| Phase | State | Notes |
|---|---|---|
| 1 Evidence | Done (2026-11-30) | See the design |
| 2 Changes | Done (2026-11-30) | The extended pin check also fails on a wrong version label (checked) |
| 3 Upgrade | Done (2026-11-30) | One finding: stale `Programmed=False` |
| 4 PR | In progress | Folder archived in the change commit; merge pending the operator's go-ahead |

## Verified Claims

Baseline: NGF 2.8.1 with nginx 1.31.7, Gateway API v1.6.3, all conditions true, every probe 200.

Upgrade with `./infra/infra.sh start` (CRDs, NGF CRDs, chart, gateway chart; Besu unchanged): the
script returned after 23 seconds; the data plane switched about a minute after the start, once the
new images were pulled. The probe saw four failed requests in all, each a single connection reset,
all within 1.5 seconds, none on port 8545 and no 502. The data plane was recreated
twice before settling.

After the upgrade:

- Pods ready on the pinned digests; nginx 1.31.10 (NGINX Agent 3.12.5); bundle v1.7.0.
- GatewayClass accepted and supported; all four routes accepted with resolved references; the
  `ProxySettingsPolicy` accepted and programmed; `proxy_buffer_size 8k` included in the six
  Blockscout locations.
- `nginx -T`: four non-functional differences (the EPP NJS import is gone,
  `variables_hash_bucket_size` is 1024 instead of 512, and two `map` blocks set an empty
  `$dynamic_cert_prefix`).
- NB UI, NB Bond API, Blockscout (also with `Accept: text/html`) and `eth_blockNumber` on 8545
  answer 200. The event stream stayed open for 70 seconds with heartbeats until the client closed
  it. Eleven Blockscout pages render with no console error, failed request or 4xx, and the home page
  received new-block messages over the websocket.
- `./sandbox.sh start` succeeded on top, with no failed probe and the same gateway pods; only the
  chart's certificate-generator hook ran again.

**Finding.** After the upgrade the `Gateway` and its listeners reported `Programmed=False` (they
had been true). The controller log shows the new data plane configured, then, six seconds later, the
old 2.8.1 pod reconnecting and being rejected for its image version. The status kept that result,
also after `./sandbox.sh start`. This matches upstream issue 6196. A controller restart set every
condition back to true, with no failed probe, the same data-plane pod and an unchanged
configuration.

Downgrade guard: a server-side dry run of the 1.6.3 bundle was refused for all ten CRDs; the live
CRDs stayed at v1.7.0.

Trust stores: control plane 148 certificates (Go 1.27.4), nginx image Alpine 3.24.4 with 118;
neither holds "emSign ECC Root CA - G3" or "AAA Certificate Services".

## Not Done

- A downgrade, a cluster created from nothing, an amd64 run.

## Follow-ups

- Mirror the two gateway images into the local registry (separate decision).
- Move the Gateway API CRDs to server-side apply before the client-side limit is reached.

## Session Handoff

Change committed on `feature/ngf-2-9-1`. The local stack runs NGF 2.9.1. Next: PR against
`development`, merge on the operator's go-ahead.
