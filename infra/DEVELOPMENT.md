# Infra Development

This document captures maintainer-facing notes for the local infrastructure
layer: Kind, the local registry workflow, Besu, and the gateway.

## Lifecycle Commands

From `infra/`:

- start infra and create the Kind cluster if needed: `./infra.sh start`
- stop Besu and the gateway (scaled to zero) and keep the chain, the cluster,
  and cached images: `./infra.sh stop`
- delete the Kind cluster and all sandbox state while retaining the separate
  local-registry container and its cached images: `./infra.sh delete`
- start the local registry container: `./infra.sh registry-start`
- push pinned images into the local registry: `./infra.sh registry-sync`

`stop` keeps the chain and the Kind node's own image cache; `delete` loses
both. The separate local-registry cache survives either command.

## Gateway Version Bumps

The NGINX Gateway Fabric chart version is pinned in `common/versions.yaml`
(`charts.nginx_gateway_fabric`), and the same version is the `app.kubernetes.io/version`
label in `infra/gateway/templates/nodeport-config.yaml`. The control-plane and
data-plane images are pinned by tag and index digest under
`nginx_gateway_fabric` in `common/images.yaml` (repeated as fallbacks in
`common/helpers.sh`) and passed to the chart as image values; the cluster pulls
them from ghcr.io. `check-image-pins.py` fails when their tags or the other
copies of the version differ from the chart version. On every `start`,
`deployApiGateway` applies two CRD sets at that release before the chart
upgrade: the Gateway API CRDs (client-side, from NGF's kustomize base) and
NGF's own `gateway.nginx.org` CRDs (server-side with `--force-conflicts`). Helm
installs a chart's CRDs only on first install, so the second apply is what
moves an existing cluster's NGF CRDs to a new release. Since Gateway API 1.7.0
an admission policy refuses older CRDs; see "Gateway API 1.7.0 CRDs block a
downgrade" in `docs/KNOWN_ISSUES.md` before going back, and the entry above it
if the `Gateway` reports `Programmed=False` after an upgrade.

## Local Registry Workflow

The sandbox uses a local registry for Kind to avoid image import drift and to
keep the startup path repeatable.

Current layout:

- host address: `localhost:5001`
- Kind-network address: `kind-registry:5000`
- registry image: pinned in `common/images.yaml`

Important behavior:

- `./infra.sh registry-start` creates or reuses the persistent registry
  container;
- a change to the registry pin recreates that container on the next
  `registry-start`, `registry-sync`, `build-images` or cluster start, then
  re-syncs the pinned images into the empty registry (repo-owned images rebuild
  on the next service start; the Blockscout images need
  `./sandbox.sh build-images`, which `start` asks for when they are missing);
- `./infra.sh registry-sync` pushes the image versions referenced by the
  sandbox;
- sandbox deploy/build image pins live in `common/images.yaml`, including
  Blockscout backend/frontend and shared base images; third-party images are
  pinned by tag and multi-arch index digest, and the node pulls the local
  registry copy by tag, so the digest governs only the upstream pull;
- chart versions are pinned separately in `common/versions.yaml`;
- deleting the Kind cluster does not delete the registry container.

Mount behavior worth keeping explicit:

- `infra/cluster/cluster-config.yaml` mounts
  `infra/cluster/containerd-certs.d` into the Kind node;
- the mount path is relative to `infra/`, because the sandbox helper invokes
  `kind create cluster` from that directory.

The Kind node image is pinned by digest in `infra/cluster/cluster-config.yaml`, and each
digest is built for one Kind release (the pin currently matches Kind v0.33.0, the version the
root `README.md` installs). `createKindCluster` skips an existing cluster, so a node-image
change reaches a machine only after `./sandbox.sh delete` and a fresh `./sandbox.sh start`.

If sandbox startup fails with missing digest or image-pull errors, run
`registry-start`, populate missing Blockscout source-built images with
`./sandbox.sh build-images`, and then run `registry-sync` before retrying.

Offline builds and `FORCE_IMAGE_PULL`:

- When a locally-built service (nb-ui, nb-bond-api, bens-microservice) needs a
  Dockerfile base image (e.g. `nginxinc/nginx-unprivileged:1.30.6-alpine`) that isn't in the host Docker
  cache, the build reuses the copy already in the local registry and retags it
  to the upstream ref — it does **not** pull from the internet. The Dockerfile
  `FROM` stays an upstream ref, so built images keep a portable lineage.
- The Node base is the exception: it is pinned as
  `node:<version>@sha256:<multi-arch index digest>` in
  `common/node-version.env`, and a digest ref cannot be a retag target. Once
  pulled it stays in the host cache, so builds keep working offline; after the
  Docker cache is wiped (prune, new machine) one upstream pull of the Node base
  is needed.
- `FORCE_IMAGE_PULL=true` forces base and third-party images to be re-pulled
  from upstream (requires network), bypassing the registry/local cache; the run
  prints a warning when it does so. This affects only the base/third-party
  image load path — it does **not** rebuild the repo-owned content-hash images
  (nb-ui, nb-bond-api, bens-microservice), which rebuild only when their source
  changes.

## Validate Besu Connectivity

To confirm that the local Besu JSON-RPC endpoint is reachable:

```console
curl -X POST \
  --data '{"jsonrpc":"2.0","id":"1","method":"eth_blockNumber","params":[]}' \
  http://besu.cbdc-sandbox.local:8545/ \
  -H "Content-Type: application/json"
```

## Current Besu Baseline

The currently supported local Besu baseline is:

- Besu 26.11.2 with QBFT consensus
- one validator using Bonsai and one non-validator archive/RPC node using
  `FULL` sync with Forest storage
- 1-second transaction blocks and a 300-second idle empty-block period
- London, Shanghai, Cancun, Prague, and Osaka active from genesis
- `zeroBaseFee: true` in the genesis config
- `evm_version = "osaka"` and Solidity 0.8.36 in `contracts/foundry.toml`
- sequenced transaction pools on both nodes for unfunded zero-fee accounts

The sole validator is not Byzantine fault tolerant. Applications and Blockscout
must use `besu-archive.besu:8545`; `besu-validator` is operator-only.
The public local hostname `besu.cbdc-sandbox.local:8545` also routes to the
archive/RPC service, never to the validator.

The five-minute idle period deliberately trades a latest-block timestamp that
can lag wall clock by up to roughly five minutes for substantially less empty
history. A pending transaction returns block production to the one-second
period and its mined block advances chain time. Code deciding whether a
time-gated contract action is currently valid must still use the latest chain
timestamp rather than `Date.now()`.

## GlobalRegistry Predeploy

`GlobalRegistry` is predeployed in the Besu genesis `alloc` so its address
stays stable across local runs.

Current references:

- local config value: `REGISTRY_ADDR` in `contracts/.env.example`, copied into
  `contracts/.env` for local use
- current address: `0x700b6A60ce7EaaEA56F065753d8dcB9653dbAD35`
- current owner: `PK_NORGES_BANK` address
  (`0xf4E18004902a34499bB6E5b23ff4CD99a864Dcd0`)
- current QBFT validator: `BESU_SIGNER_KEY` address
  (`0xc777bfE2C2398BEB62CD6897F913F1b64eE57EA6`)
- archive node identity: `BESU_ARCHIVE_KEY` (not a validator or transaction
  signing account)
- genesis source: `infra/besu/config/genesis.json`

If you change the registry bytecode or owner, update both the genesis `alloc`
entry, the QBFT validator in `extraData`, and the local contracts config so the
addresses stay in sync.

## Contract Deployment Caveats

Raw Foundry deploy commands against the local Besu node can require explicit
gas parameters even though the sandbox runs with zero base fee.

The deploy helper scripts already account for this in `contracts/deploy.sh`,
but if you run `forge create` manually, use the working local pattern:

```console
forge create \
  --rpc-url besu-local \
  --private-key <private-key> \
  src/norges-bank/Wnok.sol:Wnok \
  --broadcast \
  --gas-price 0 \
  --priority-gas-price 0 \
  --gas-limit 10000000 \
  --constructor-args <admin-address> "<token-name>" <token-symbol>
```

Common failure modes:

- `Upfront cost exceeds account balance`
  - the selected account does not have enough funds, or the gas parameters were
    not forced onto the zero-fee local path
- `Invalid opcode: 0x5f`
  - the chain or compiler configuration is mismatched with the active EVM
    milestone
- `Failed to estimate EIP1559 fees`
  - Besu and Foundry are not aligned on the fee model implied by the current
    genesis configuration

Recommendation:

- prefer the repository deploy scripts unless you are debugging the underlying
  Besu or Foundry interaction;
- if you run manual deploy commands, keep them aligned with the zero-fee local
  baseline above.

## Chain Replacement And Node Operations

The Clique-to-QBFT transition was a clean-chain replacement. A working copy
that still has the legacy `besu-pvc` must run `./sandbox.sh delete` before its
first upgraded start; the deploy helper rejects that PVC rather than attempting
to reuse incompatible chain data.

The archive and validator have separate PVCs and keys. Stopping the archive
must not stop block production; stopping the only validator stops new blocks
while archive history remains readable. Do not create additional replicas with
the same validator key. A beacon client is not used with QBFT.

Osaka limits an individual transaction to 16,777,216 gas even though the local
block gas limit is 60,000,000.

## Security

In the current sandbox setup, the Besu JSON-RPC HTTP endpoint is exposed
without authentication for local development:

- `http://besu.cbdc-sandbox.local:8545/`

Treat the infra layer as local-only. Do not expose it outside a trusted local
development environment.

Host ports 80 and 8545 bind `127.0.0.1` (`listenAddress` in
`infra/cluster/cluster-config.yaml`). An existing cluster keeps the binding it
was created with; `docker ps` shows it. For access from another machine, prefer
an SSH tunnel to these ports over publishing them on all interfaces.

Besu WebSocket (`ws://...:8546`) is not exposed through the gateway:
`infra/gateway/templates/gateway.yaml` defines no listener for port
8546 (the in-cluster Besu Service still serves it). If WebSocket access
is needed, use `kubectl port-forward` against the Besu service
directly, or wire the full path deliberately: a Gateway listener +
HTTPRoute pair, a nodePort entry in
`infra/gateway/templates/nodeport-config.yaml`, and a matching
`extraPortMappings` entry in `infra/cluster/cluster-config.yaml`
(applied only on cluster recreation).
