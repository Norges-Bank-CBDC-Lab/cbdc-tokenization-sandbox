# CBDC Sandbox Monoledger Architecture

This repository is a local development sandbox for a CBDC-oriented monoledger
prototype. It combines:

- a local Kubernetes environment (Kind) running Hyperledger Besu, Blockscout,
  and supporting services
- Solidity contracts managed with Foundry
- off-chain services and CLIs that drive the bond lifecycle and interact with
  the chain

It is explicitly a sandbox. Defaults favor repeatable local development,
observability, and operator workflows over hardening or production isolation.

## Goals And Non-Goals

Goals:

- provide a repeatable local environment for deploying contracts and exercising
  end-to-end workflows
- make the bond lifecycle operable through a privileged operator API and
  reference CLIs for bidder-side flows
- keep image and chart versions explicit for consistent local deployments
- prefer simplicity and debuggability over optimization

Non-goals:

- production-grade security posture, including full authentication,
  authorization, network isolation, and secret management
- highly available or multi-validator chain configuration
- fully automated OpenAPI generation for every generated component
- performance benchmarking or production tuning

## Repository Layout

- `infra/`: Kind bootstrap, Besu, gateway, and shared deployment plumbing
- `services/`: in-cluster applications such as Blockscout, NB Bond API, and
  NB UI
- `contracts/`: Solidity contracts, Foundry configuration, and deploy/verify
  helpers
- `scripts/`: reference CLIs and repository verification utilities
- `common/images.yaml`: shared non-Node image versions for local deployments
- `common/node-version.env`: shared Node.js toolchain and image version
- `common/versions.yaml`: pinned chart versions for local deployments
- `services/blockscout/values.yaml`: Blockscout backend/frontend image pins and
  local chart overrides
- `docs/`: architecture notes, diagrams, known issues, and reports

## Runtime Architecture

At runtime, `./sandbox.sh start` orchestrates the local sandbox in roughly this
order:

1. **Infra (`infra/infra.sh`)**
   - creates or reuses the Kind cluster (`cluster-cbdc-monoledger`)
   - deploys the gateway layer and routing resources
   - deploys a QBFT validator and a separate archive/RPC Besu node
2. **Explorer (`services/blockscout`)**
   - deploys Blockscout with local, sandbox-oriented values
   - deploys the Postgres dependency
   - deploys the BENS name service microservice
3. **Contracts (`contracts/contracts.sh`)**
   - deploys the core contracts to Besu
   - optionally verifies them in Blockscout
4. **Operator API (`services/nb-bond-api`)**
   - deploys the privileged service that drives issuer-side workflows and
     off-chain auction computation
5. **Operator frontend (`services/nb-ui`)**
   - deploys the React operator UI served by nginx

Ingress and routing are hostname-based through `*.cbdc-sandbox.local` host
entries:

- `besu.cbdc-sandbox.local:8545` for HTTP JSON-RPC to the archive/RPC node
- `blockscout.cbdc-sandbox.local` for the explorer
- `bond-api.cbdc-sandbox.local` for the NB Bond API
- `web.cbdc-sandbox.local` for the NB UI operator frontend

### Architecture Diagrams

The maintained diagram set separates concerns so deployment detail does not
obscure domain and trust relationships:

- [system context](diagrams/architecture/system-context.md)
- [runtime deployment](diagrams/architecture/runtime-deployment.md)
- [contract topology](diagrams/architecture/contract-topology.md)
- [NB Bond API internals](diagrams/architecture/nb-bond-api-components.md)
- [trust boundaries](diagrams/security/trust-boundaries.md)

See the [diagram catalog](diagrams/README.md) for data, lifecycle, sequence,
and operational views.

## Current Local Chain Baseline

The currently documented local chain baseline is:

- Besu 26.11.2 with one QBFT validator and one non-validator archive/RPC node
- Osaka active from genesis
- Solidity 0.8.36 and OpenZeppelin 5.6.1
- 1-second transaction blocks and a 5-minute idle empty-block period
- `zeroBaseFee: true` in the genesis config
- predeployed `GlobalRegistry` address baked into the local genesis

The validator produces blocks and exposes only minimal operator RPC. Blockscout,
NB Bond API, Foundry, and the gateway use `besu-archive`, which runs FULL sync
with Forest storage. The single validator is deterministic but not Byzantine
fault tolerant; it is a local baseline, not a production validator topology.
The longer idle period is intentional for this low-TPS sandbox. It limits
empty history while allowing a transaction-bearing block on the normal
one-second period; consumers must nevertheless treat the latest block
timestamp—not wall clock—as authoritative for contract time gates.
Besu WebSocket is enabled on the archive process but is not exposed through the
gateway; maintainers must use a direct in-cluster connection or an explicit
`kubectl port-forward` when WebSocket access is needed.

## On-Chain Architecture

The contracts live under `contracts/` and are developed and deployed with
Foundry. Key components include:

- `GlobalRegistry` (`contracts/src/common/GlobalRegistry.sol`)
  - name-to-address registry for important contracts
  - predeployed in the Besu genesis so its address stays stable in the local
    sandbox
- bond lifecycle contracts under `contracts/src/norges-bank/`
  - `BondManager`: issuer-controlled entrypoint for creating bonds and auctions,
    finalising auctions with DvP settlement, and paying coupons and buybacks;
    the final coupon also repays principal, burns every unit, and closes the
    bond (ADR 0005); every cash leg settles in `Wnok` against one government
    reserve account fixed at deployment (`GOV_RESERVE`), see ADR 0004
  - `BondAuction`: sealed-bid auction contract that accepts encrypted bids and
    publishes allocations during finalisation
  - `BondToken`: partitioned bond token keyed by ISIN
  - `BondDvP`: settlement component that coordinates the cash leg against the
    bond leg
- cash-side token
  - `Wnok` (`contracts/src/norges-bank/Wnok.sol`): mock central-bank cash token
    used for every bond cash leg and for local settlement flows

> **Planned — decided, not yet implemented:** this ERC-1410-based security-token
> design is slated to migrate to canonical **ERC-3643 (T-REX)** — a shared on-chain
> identity registry plus modular compliance for both bonds and equities, retiring the
> partitioned `BondToken` and the ERC-20 `StockToken`; cash (`Wnok`) keeps its own
> allowlist. See `docs/decisions/0002-adopt-erc-3643-for-tokenized-securities.md` (ADR 0002).
> The description above remains the current state until that work lands.

Simplified trust model:

- the issuer or operator role (Norges Bank in the sandbox) controls
  `BondManager` operations
- dealers or bidders submit sealed bids directly to `BondAuction`
- bid unsealing and uniform-price allocation computation happen off-chain in
  the operator service; the operator selects the winning bids and the service
  recomputes the allocation over exactly that selection before finalising

Each `BondDvP.settle` call is atomic, but auction finalisation is not atomic
across all allocations. `BondManager` catches individual allocation failures,
emits `BondAllocationFailed`, and continues. A RATE/PRICE finalisation may
therefore leave unsold units on `BondManager` while the auction is already
`FINALISED`; they earn no coupon, and the final `payCoupon` burns them without
payment (ADR 0005).

## Off-Chain Architecture

### NB Bond API (`services/nb-bond-api`)

The NB Bond API is the privileged operator service. It:

- holds the issuer-side private key used to send privileged transactions to
  `BondManager`
- owns or generates the auction sealing keypair used to unseal bids
- recomputes auction allocations off-chain over the operator-selected winning
  bids (addressed by on-chain `bidIndex`), cross-checks the operator's expected
  clearing rate, and finalises auctions on-chain using bidder proofs
- maintains a local SQLite database with two kinds of tables: a disposable
  **projection** of chain events (rebuilt from chain on resync) and
  **system-of-record** tables the chain cannot reproduce — the sandbox
  bidder/bank keypairs and the `operation_attempts` operator audit trail
  (`GET /v1/operations`, rendered at System → Operations in the NB UI),
  which records every operator-initiated on-chain operation with its
  outcome, including reverts that were rejected at gas estimation and
  never reached the chain
- binds the SQLite database to the current chain ID and genesis hash before
  accepting an ingestion checkpoint, preventing Clique-era projections from
  being served after the same-chain-ID QBFT replacement
- exposes a `/v1` HTTP/OpenAPI surface designed as a **bulky resource tree**: a single
  `GET /v1/bonds` returns every bond with its nested auctions, bids,
  allocations, and holders. Bond/Auction reads come from one atomic SQLite
  projection checkpoint, exposed as `X-Projection-Block`. Mutations return the
  updated parent only after the shared ingestion coordinator reaches the mined
  receipt block; bounded lag returns `202 MutationAccepted` so clients do not
  retry a committed transaction. The full
  design — DTOs, endpoint catalog, ETag/md5 caching protocol, and two
  auth modes (`none`, `entra`) — is documented in
  [`docs/plans/archive/openapi-v2-plan.md`](plans/archive/openapi-v2-plan.md). This design deliberately
  decouples the API shape from UI feature evolution: pages slice from the
  cached tree client-side rather than driving new endpoints.

The service remains a modular monolith. `src/index.ts` is the process
composition root: it constructs the Express application, binds the configured
port, and starts ingestion. `src/app.ts` owns middleware and route composition
without listening or starting background work, which lets HTTP contract tests
construct the app with isolated database dependencies. Feature services bind
their infrastructure explicitly where extracted; banking is the first such
slice and no longer relies on a mutable module-global database handle. Auction
create/close/cancel/finalise orchestration lives in
`src/features/auctions/service.ts`; its Express handlers only validate/map the
HTTP request and response.

Bond and auction composers consume synchronous snapshot objects loaded under one
SQLite read transaction. Lifecycle, supply, holders, metadata, bids, and
allocations therefore represent one checkpoint and ordinary reads do not fan
out to Besu. The polling loop and post-mutation catch-up share one serialized
coordinator; projection rows and their checkpoint commit atomically before SSE
publication.

Zod contracts remain the OpenAPI source of truth. Feature schemas and OpenAPI
path fragments live under `src/contracts/`; `src/openapi/document.ts` only
assembles them with shared responses. `src/schemas.ts` remains a compatibility
export facade for existing handlers and tests.

Unknown `500` responses intentionally include the thrown message in RFC 7807
`detail`. This is a sandbox diagnostic choice, not a production-safe disclosure
policy. Required chain reads use an explicit `503` instead of returning a
successful collection with silently omitted resources.

Operational caveat:

- because bid unsealing is off-chain, the sealing private key must be treated
  as a secret
- if the service generates a new key on every boot, auctions cannot span
  restarts unless bidders used the current key

### Blockscout (`services/blockscout`)

Blockscout provides chain exploration and optional contract verification. In
this sandbox it is configured conservatively for local use:

- Postgres-backed local deployment
- sandbox-only values files and hostnames
- several heavier indexer paths reduced or disabled to keep local behavior more
  predictable
- backend/frontend built from the pinned upstream source tags into the local
  registry because release-tagged images are no longer published
- BENS microservice for name resolution, deployed whenever the Blockscout step
  is enabled

### Dealer And Bidder CLIs (`scripts/`)

The repository also includes reference tools for client-side workflows:

- `scripts/bid-encryption`: creates sealed bid payloads and related hashes or
  proofs that are compatible with on-chain submission
- `scripts/bid-submitter`: submits sealed bids to `BondAuction` via JSON-RPC

These CLIs are reference implementations for the sandbox, not production
tooling.

### NB UI (`services/nb-ui`)

The NB UI is a React + Vite browser-facing operator frontend, served by an
nginx container at `http://web.cbdc-sandbox.local/`. Pages: bond registry
(`#/bonds`), auction list and detail (`#/auctions`), coupon payout
(`#/coupon-payout`), the Global Registry (`#/registry`), the sandbox bidder
roster (`#/bidders`), and the Norges Bank operator surface against WNOK
(`#/central-bank`). The two latter pages are **sandbox-only** —
private keys for impersonable bidders and the CB operator are stored
in plaintext server-side, and a visible banner says so on every render.
The API returns a bidder's key only in local `none` auth mode, and never
for keys supplied by the environment; otherwise the Bidders page shows the
key as held by the server.
The UI is a thin client over the NB Bond API:

- the only network seam is `services/nb-ui/src/api/`; the rest of the UI does
  not call `fetch` directly
- `useApi` distinguishes initial loading from background refresh, retains the
  last successful data during revalidation, and exposes a non-blocking refresh
  error; live pages render that state without blanking their content
- integer-sensitive auction rules live in `src/domain/` and the stateful
  finalisation review is separated from the lifecycle presentation component
- all backend URLs come from runtime configuration (`/config.js`), so the
  same built bundle is re-pointable per deployment without a rebuild
- auth is pluggable: a `noneAuth` provider is the default (no `Authorization`
  header, no sign-in UI — matching the sandbox's trusted-local posture), and
  an `entraAuth` provider wraps MSAL Browser for environments that publish
  OIDC tenant / client config at runtime
- tenant / client / scope values for the Entra plugin are never committed —
  they are read from `window.__APP_CONFIG__` at startup
- in `entra` mode the UI also enforces role-based access from Entra App Roles:
  operators get full access including the Central Bank page, testers get the UI
  without it, and an unrecognised account sees an access-denied screen. The
  sandbox test-mode toggle is operator-only, and the API ignores the
  `testMode` flag from anyone else. The NB Bond API enforces the same roles
  server-side; `none` mode is ungated
- the operator pages include **Banking** (`#/tbd`) — per-bank tokenized bank
  deposits managed against the `/v1/banking/*` surface — alongside the Central
  Bank (WNOK) page; the top nav is grouped into dropdown categories

Deployment shape in the local sandbox: a multi-stage Dockerfile in
`services/nb-ui/` builds the React bundle inside the Node builder image
and copies the result into an `nginxinc/nginx-unprivileged` runtime
image, on top of which the build upgrades nginx and some Alpine packages. The lifecycle script (`./nb-ui.sh start`) builds the image,
tags it with a content hash of the build inputs, pushes to the local
Kind registry, and helm-installs the chart. The chart's only runtime
twist is a ConfigMap mount that overlays `/usr/share/nginx/html/config.js`
from chart values, so the same image is re-pointable per deployment
without rebuilding.

The three repo-owned images (`nb-ui`, `nb-bond-api`, `bens-microservice`)
share one content-hash build/check/push helper: a build is skipped when its
hash tag is already in the local registry. Dockerfile bases are reused from
the local registry instead of pulled from the internet when present, so
builds stay offline while the `FROM` ref stays upstream (keeping image
lineage portable). Old content-hash tags accumulate over time; inspect with
`./sandbox.sh image-report` and reclaim with `./sandbox.sh cleanup-images`
(host Docker cache) and `./sandbox.sh registry-reset` (the registry
container). See `docs/KNOWN_ISSUES.md` for the disk-growth notes.

## Key Workflows

### 1. Start the sandbox

Primary entrypoint:

- `./sandbox.sh start`

Recommended prerequisite on Kind, especially on Docker Desktop:

- `./infra/infra.sh registry-start`
- `./infra/infra.sh registry-sync`

### 2. Deploy and verify contracts

Contracts are deployed as part of `./sandbox.sh start` unless disabled, or
manually through the scripts under `contracts/`.

Verification is performed against Blockscout so the explorer can decode
transactions and logs by ABI.

### 3. Run a sealed-bid auction

At a high level:

1. The issuer creates an auction through the NB Bond API.
2. Dealers seal bids off-chain and submit them on-chain to `BondAuction`.
3. The issuer closes the auction through the NB Bond API.
4. The NB Bond API unseals bids and returns the proposed allocation for review.
5. The issuer selects the winning bids and approves; the NB Bond API recomputes
   the allocation and clearing rate over exactly that selection, cross-checks the
   issuer's expected clearing rate, and finalises the auction on-chain through
   `BondManager`, including DvP settlement.

For concrete sequences and state/data flows, see:

- [auction lifecycle](diagrams/processes/auction-lifecycle.md)
- [bond lifecycle](diagrams/processes/bond-lifecycle.md)
- [auction sequence](diagrams/processes/auction-sequence.md)
- [bid cryptography](diagrams/processes/bid-cryptography-flow.md)
- [coupon and maturity](diagrams/processes/coupon-redemption-sequence.md)
- [sandbox bank creation](diagrams/processes/bank-creation-sequence.md)
- [mutation and projection catch-up](diagrams/processes/mutation-projection-sequence.md)
- [live update flow](diagrams/processes/live-update-sequence.md)

## Configuration And Versioning

- sandbox deploy/build image tags are pinned in `common/images.yaml`, by tag and
  multi-arch index digest (`scripts/verification/check-image-pins.py` enforces it)
- Node.js toolchain is pinned in `common/node-version.env`; the Node Docker base
  is pinned there by tag and multi-arch index digest
- Blockscout backend/frontend source tags are pinned in `common/images.yaml`, and
  the base images of their source builds are pinned by digest in
  `services/blockscout/build-images.sh`;
  fallback refs for direct Helm use live in `services/blockscout/values.yaml`
- chart versions are centralized in `common/versions.yaml`
- deploy toggles are generated into `.env.sandbox` by
  `./sandbox.sh generate-config` and consumed by `./sandbox.sh start`
- local-only example files for contract and service config live under
  `contracts/` and `services/nb-bond-api/helm/`

## Trust Boundaries And Security Notes

This sandbox intentionally exposes several endpoints without authentication for
local development, including:

- Besu HTTP JSON-RPC through the gateway, plus unauthenticated archive-node
  WebSocket when accessed directly in-cluster or by port-forward
- Blockscout HTTP endpoints
- NB Bond API
- NB UI (no sign-in chrome when UI `runtimeConfig.authMode=none`, which is the
  default and is published to browser `AUTH_MODE`)

The gateway's host ports (80 and 8545) bind the loopback address when the
cluster is created, because the services behind them have no authentication.

Treat the entire environment as trusted-local only. Do not reuse keys,
credentials, or example values outside local development.

The NB UI ships a pluggable auth layer (`services/nb-ui/src/auth/`) that
defaults to no-auth locally and can be switched to OIDC (Entra / MSAL) per
deployment via runtime config without rebuilding the bundle. Tenant- and
client-specific values are intentionally **not** committed in this repo. In
`entra` mode both tiers additionally enforce role-based access from Entra App
Roles, with the NB Bond API as the authoritative boundary. Operators hold the
issuer actions (creating and disabling bonds; creating, closing, cancelling, and
finalising auctions; coupon payments), the Central Bank surface, and the admin
recovery actions; testers keep reads, bidding, and Banking. The UI hides
operator-only controls from testers to mirror the API, and refuses to start on
an unrecognised `AUTH_MODE`.

### Live updates

The NB Bond API exposes `GET /v1/events` as a notification-only
Server-Sent Events stream. It is mounted behind the same authentication and
recognised-role gate as protected reads: local `none` mode permits it, while
`entra` mode requires a valid bearer token with an operator or tester App
Role. Events contain only coarse resource keys such as `bonds` or
`operations`; they never contain transaction hashes, addresses, errors, or
domain payloads.

The UI owns one authenticated fetch stream per tab. A change notification
re-runs only matching mounted queries, preserving their ETags so the normal
API remains authoritative and may answer with fresh `200` data or `304 Not
Modified`. Every stream connection also performs one coarse reconciliation,
which recovers from missed events without a replay buffer. The `/v1/health`
poll remains independent: loss of the notification stream does not mean the
chain or API is down.

## Read Next

- `README.md` for local setup and sandbox lifecycle
- `infra/README.md` and `infra/DEVELOPMENT.md` for the infra baseline,
  registry behavior, and Besu caveats
- `services/README.md` and `services/DEVELOPMENT.md` for service-specific
  operational notes
- `contracts/README.md` for Foundry workflows
- `scripts/README.md` for bidder-side CLIs and repository verification tools
- `docs/diagrams/README.md` for the maintained architecture and process diagram catalog
- `docs/KNOWN_ISSUES.md` for active sandbox limitations
- `docs/DOCUMENTATION_INDEX.md` for the docs most likely to need follow-up when
  behavior changes
