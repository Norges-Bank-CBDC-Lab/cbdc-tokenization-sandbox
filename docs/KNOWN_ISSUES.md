# Known Issues

## Root `overrides` security pins go stale silently
- The root `package.json` `overrides` block pins transitive packages
  (currently `ws`, `undici`, `js-yaml`, `qs`, `minimatch`, `glob`, and
  `cross-spawn`, plus a scoped `minimatch` hold-back for `eslint-plugin-react`) as security floors.
  Nothing in CI flags when a newer patched
  version supersedes a pin, so the floors themselves become the reason
  Dependabot alerts stay open.
- `eslint-plugin-react` (nb-ui) is held on `minimatch` 3.1.5 and `brace-expansion`
  1.1.21 by a scoped override. Its newest release (7.37.5) calls `minimatch(...)` as a
  function, which `minimatch` 11 no longer exports, so five of its rules would
  throw on the forced version. The 3.1.5 copy is outside the advisory's range
  (GHSA-g3hv-75wg-m249 affects `minimatch` 7.0.0 up to 11.0.0, first patched in
  11.0.1), and `npm audit` reports 0 vulnerabilities with it in place (checked
  2026-12-02), so the hold-back is a compatibility pin, not an open advisory.
  Delete the scoped override and re-resolve once `eslint-plugin-react` ships a
  release that takes `minimatch` 11. The `deepmerge` 4.3.1 advisory
  (GHSA-gcqx-w48m-w2h4, low, via `jest-config`) has no upstream fix; `npm audit`
  does not report it today. The plan is
  `docs/plans/archive/npm-audit-minimatch-glob-2026-11/`.
- Treat every Dependabot alert against an overridden package as an
  override-bump task: update the pin in the `overrides` block and
  regenerate the affected lockfile entries via a scratch full-resolve
  with a surgical transplant (see
  `docs/plans/archive/dependency-security-pin-refresh-plan.md`).
- Never rely on a plain incremental `npm install` after changing an
  override: npm does not reliably re-apply changed overrides to an
  existing lockfile, and incremental installs have been observed to
  silently *un-apply* existing overrides. Verify with a structural
  lockfile diff (parse both lockfiles and compare entries) — the changed
  entry set must be exactly the intended packages.

## Third-party images still trust the compromised eMudhra CA root (October 2026)
- In October 2026 the private keys of eight eMudhra intermediate CAs became
  derivable from their public certificates
  ([Mozilla bug 2083449](https://bugzilla.mozilla.org/show_bug.cgi?id=2083449)).
  Mozilla removed **"emSign ECC Root CA - G3"** in NSS 3.131.1, and Sectigo revoked
  the intermediates' cross-signs from "AAA Certificate Services". Debian also
  distrusted that root. A trust store that still holds either root accepts
  certificates from the compromised intermediates.
- Register of the images this sandbox pins, updated with each pin change. The distrusted roots are
  "emSign ECC Root CA - G3" and "AAA Certificate Services". A deployment that rebuilds or
  mirrors these images should copy the rows by sandbox release.

| Image (repository:tag) | Component | Distrusted roots present | Trust store source | Outbound TLS relevance | Upstream fix | Status | Last checked | Origin |
|---|---|---|---|---|---|---|---|---|
| `kindest/node:v1.36.4` | Kind node (containerd, kubelet) | AAA Certificate Services; emSign ECC Root CA - G3 | Debian 13 ca-certificates 20250419 (the fixed build is 20250419+deb13u1); containerd 2.3.4 | yes: containerd pulls images that are not in the local registry | none yet (v1.36.4 is still the newest 1.36 node image, the pinned digest is unchanged, and Kind v0.33.0 is the newest Kind release; needs a node image built on the fixed Debian ca-certificates) | open | 2026-11-11, bundle read in image | sandbox |
| `ghcr.io/blockscout/smart-contract-verifier:v1.11.2` | Contract verifier | none | Ubuntu 24.04 ca-certificates 20260816ubuntu0.24.04.2, used through OpenSSL | yes: downloads Solidity compilers from `binaries.soliditylang.org` | v1.11.1 (published 2026-10-28; v1.11.0 held "emSign ECC Root CA - G3" on Ubuntu ca-certificates 20260601~24.04.1); v1.11.2 (published 2026-11-09) keeps the clean bundle | fixed (adopted v0.13.0, 2026-10-29) | 2026-11-09, bundle read in image | sandbox |
| `ghcr.io/blockscout/blockscout:v12.1.0` | Explorer backend (source-built; the build upgrades the Alpine CA packages and pins three exact Hex lock entries: cowboy, cowlib and jose) | none (castore 1.0.22, certifi 2.18.0 and the Alpine bundle hold 118 certificates each; the only emSign root left is "emSign Root CA - G1", which is not distrusted) | app bundle: castore 1.0.22 and certifi 2.18.0 (hackney 4.10.2); Alpine ca-certificates 20261020-r0 (the hexpm base for Alpine 3.24.4 already ships it; `build-images.sh` still upgrades the packages, so a newer Alpine build is taken) | yes: token metadata fetches can leave the cluster (market data is disabled) | none needed: v12.1.0 locks certifi 2.18.0 and hackney 4.10.2 itself (v12.0.4 locked certifi 2.17.0, so earlier recipes swapped those in) | fixed (adopted on development, 2026-12-02) | 2026-12-14, all three stores read by openssl in a local build of v12.1.0 on Erlang/OTP 29.2 (Alpine 3.24.4 base): 118 certificates each, none distrusted. 2026-12-02, the same count in the running pod | sandbox |
| `ghcr.io/blockscout/frontend:v2.13.0` | Explorer frontend (source-built with the Next.js 16.4.3 that upstream's lockfile carries, on Node 24.24.0; see the Blockscout source-build item below) | emSign ECC Root CA - G3 (embedded in the `@next/swc-linux-arm64-musl` binary under `/app/deploy/tools/sitemap-generator` only; Node's built-in roots and the OS bundle are clean) | app bundle: Node 24.24.0 built-in roots (118 certificates); Alpine ca-certificates-bundle 20261020-r0; the `@next/swc` 16.4.3 binary carries its own root list (the same package version as before) | no: in-cluster backend only; the SWC binary is not loaded at runtime (the `next-server` process maps only `node_datachannel.node`, and the startup sitemap tool maps no native module) | none yet (the `@next/swc` 16.4.6 binary, the newest, embeds the root as well) | open | 2026-12-10, Node roots (118) and OS bundle (118) re-read in a local build of v2.13.0 on Node 24.24.0 (neither distrusted root present; the root is still in the `@next/swc-linux-arm64-musl` 16.4.3 binary under the sitemap generator only); 2026-11-18, Node roots (118) and OS bundle (118) re-read in the built v2.13.0 image on Node 24.22.3 (neither distrusted root present); the full certificate of "emSign ECC Root CA - G3" is present in the `@next/swc-linux-arm64-musl` 16.4.3 binary under the sitemap generator and nowhere else, unchanged from the v2.12.1 image | sandbox |
| NGINX Gateway Fabric `2.9.2` (control plane and nginx data plane) | Gateway controller and proxy | none | Control plane: distroless Debian bundle (148 certificates; "emSign ECC Root CA - C3", "emSign Root CA - C1" and "emSign Root CA - G1" are present and are not distrusted) with Go 1.27.4. nginx image: Alpine 3.24.4 ca-certificates 20261020-r0 (118 certificates) | no: Kubernetes API and in-cluster upstreams only | v2.8.1 (published 2026-11-03; v2.8.0 held "AAA Certificate Services" in the control plane and "emSign ECC Root CA - G3" in the nginx image) | fixed (adopted v0.14.1, 2026-11-11; pin moved to 2.9.2, 2026-12-14) | 2026-12-14, bundle read in both 2.9.2 images (148 and 118 certificates; unchanged) | sandbox |
| `nginxinc/nginx-unprivileged:1.30.6-alpine`, as built into the NB UI image | NB UI runtime | none in the built image (the pinned base alone still holds emSign ECC Root CA - G3 in Alpine ca-certificates 20260909-r0) | Alpine ca-certificates 20261020-r0, upgraded by the NB UI build (118 certificates; the only emSign root left is "emSign Root CA - G1", which is not distrusted) | no: inbound only (serves static files) | the NB UI build upgrades the CA packages; Docker Hub has published no newer 1.30 base image since 2026-10-19 (see the pin state below) | fixed (NB UI build, 2026-11-30) | 2026-12-14, bundle read in a local build with nginx 1.30.9 (118 certificates, none distrusted). 2026-11-30, the base | sandbox |
| `crytic/slither-action` (Contracts CI) | Static analysis in CI (the action builds its image `FROM python:3.10`) | AAA Certificate Services; emSign ECC Root CA - G3 (system store of the `python:3.10` base) | Debian 13 ca-certificates 20250419 in `python:3.10` (pushed 2026-10-06); `solc-select` fetches through the pip-installed certifi, which was not read | yes: downloads `solc` (and `wget` installs in the action's entrypoint) | none yet (action v0.4.2 from 2026-01-16 is the newest release, and the `python:3.10` tag has not been rebuilt since 2026-10-06; Python 3.10 reached end of life in October 2026) | open | 2026-11-11, bundle read in the `python:3.10` image | sandbox |
| `busybox:1.38.0` | Blockscout migration init container (waits for Postgres with `nc -z`) | none | no CA store in the image (no `/etc/ssl`; the 1.37.0 image had none either) | no: inbound only (port probe, no TLS) | not affected (no CA store) | fixed (adopted v0.13.0, 2026-10-29) | 2026-10-29, image filesystem read | sandbox |
| `hyperledger/besu:26.11.2` | Chain nodes | none | JDK cacerts (Temurin 25.0.5.1, 116 certificates) on Ubuntu 24.04.5; none of the emSign or AAA roots is present (26.11.0 carried "emSign ECC Root CA - C3" and "emSign Root CA - C1", which are different roots) | no: inbound only | Besu 26.10.2 and later | fixed (adopted v0.11.0, 2026-10-27; pin moved to 26.11.2, 2026-11-24) | 2026-11-24, keytool listing of cacerts in image | sandbox |
| `registry:3.1.4` | Local image registry | none | Alpine 3.25.0 ca-certificates 20261020-r0 | no: inbound only (no pull-through proxy) | registry 3.1.4 | fixed (adopted v0.11.0, 2026-10-28; pin moved to 3.1.4, 2026-12-14) | 2026-12-14, bundle read in image (118 certificates) | sandbox |
| `python:3.14.11` | BENS builder and runtime base | none | Debian 13 ca-certificates 20250419+deb13u1; pip 26.3 with certifi 2026.10.23; `ssl` blocks the intermediates' keys | yes: pip downloads at build time | python 3.14.9 and later | fixed (adopted v0.10.0, 2026-10-22) | 2026-12-14, bundle and pip's certifi read in image (148 and 118 certificates) | sandbox |
| `node:26.15.1` | NB Bond API runtime base; NB Bond API and NB UI builder | none | Debian 13 ca-certificates 20250419+deb13u1; Node built-in roots from NSS 3.131.1 (118 roots) | yes: NB Bond API calls the Besu RPC in-cluster and the identity provider's key endpoint when sign-in is enabled; builders: build-time only | Node 26.12.1 | fixed (adopted v0.10.0, 2026-10-22; pin moved to 26.13.1, 2026-11-13, to 26.15.0, 2026-12-10, and to 26.15.1, 2026-12-18) | 2026-12-18, bundle and Node roots read in the 26.15.1 image (unchanged: ca-certificates 20250419+deb13u1, 148 certificates in the OS bundle, 118 Node roots, none distrusted) | sandbox |
| `postgres:18.7` | Explorer and BENS databases | none | no CA store in the image (no ca-certificates package; `/etc/ssl/certs` holds only the snake-oil certificate) | no: inbound only | not affected (no CA store) | fixed (adopted v0.10.0, 2026-10-21; pin moved to 18.7, 2026-11-24) | 2026-11-24, image filesystem read | sandbox |
| Foundry `v1.8.6` (Contracts CI) | Contract build and test toolchain | none | app bundle: rustls-webpki 0.103.16, webpki-roots 1.0.10 | build-time only | Foundry v1.8.6 | fixed (adopted v0.10.0, 2026-10-22) | 2026-10-22, carried over | sandbox |

- To re-check a bundle, count it as exposed only when it contains one of the
  affected roots:

  ```bash
  openssl storeutl -noout -text -certs <bundle.pem> \
    | grep -E 'Subject:.*(emSign (Root TLS|Root CS|ECC Root) CA - G3|AAA Certificate Services)'
  ```

  For an image, `docker create` it and `docker cp` its
  `/etc/ssl/certs/ca-certificates.crt` out, so nothing inside it runs. Language
  runtimes that ship their own list (Node's `tls.rootCertificates`, JDK `cacerts`,
  `castore`, `certifi`) need their own check.
- Follow-up: move each pin once its upstream fix is published, and remove this
  item when the table is empty.

## Order-book makers that fail settlement with an unknown reason stay resting
- `OrderBook` keeps a resting maker in place when `DvP.settle` fails with
  `FailureReason.Unknown` (a revert the settlement contract cannot attribute
  to the buyer or the seller, e.g. an allowlist change on the wNOK side).
  Matching now stops after a price level has been walked in full and the
  taker's remainder rests, so a stuck maker no longer makes crossing orders
  revert out of gas.
- The stuck maker itself is not evicted: the book can sit crossed (a bid at
  or above the best ask that never trades) until the maker's broker revokes
  it or the underlying condition clears. Issuance orders created by
  `initializeSellOrders` carry `broker == address(0)` and cannot be revoked
  by anyone, so such an order stays at its price level until it becomes
  settleable again. Follow-up: an `ORDER_ADMIN_ROLE` purge for
  broker-less issuance orders, and a decision on whether repeated unknown
  failures should evict the maker.

## Clusters created before 2026-12-14 publish ports on all interfaces
- Host ports 80 and 8545 bind `127.0.0.1` since 2026-12-14, and Kind fixes the
  binding when it creates the node. An older cluster keeps `0.0.0.0` until
  `./sandbox.sh delete` and `./sandbox.sh start`, which discards the local
  chain, explorer and API data. Stop it, or keep it off untrusted networks,
  until then.
- The loopback binding does not narrow what answers on 8545: the routed Besu
  node enables the `ADMIN`, `DEBUG`, `TRACE` and `TXPOOL` APIs with any host
  name and CORS origin allowed, so a web page open in a browser on the same
  machine may reach it. Narrowing that list is not done; which methods the
  explorer and the scripts need has not been checked.

## Sandbox must be stopped before Docker quits or the host reboots
- If Docker Desktop quits, or the host reboots, while the sandbox runs, Docker
  gives the Kind node container its default 10 seconds and then kills it. Pods
  get no clean shutdown. In one observed case Blockscout's PostgreSQL lost a
  freshly written checkpoint file, then refused to start with
  `PANIC: replication checkpoint has wrong magic 0`, and Blockscout stayed down
  until the file was moved aside. The recovery procedure is in
  [`services/blockscout/debugging.md`](../services/blockscout/debugging.md#postgresql-does-not-start-after-an-unclean-shutdown).
- Run `./sandbox.sh stop` first. It stops the Kind node with
  `SANDBOX_STOP_TIMEOUT_SECONDS` (default 330) and keeps all state; `./sandbox.sh start`
  resumes it. A stop takes about 90 seconds: the workloads, PostgreSQL and etcd
  included, exit within seconds, and the rest is systemd inside the Kind node
  image waiting its 90-second timeout for `kube-apiserver` and the containerd
  shims, which hold no state.
- Blocks mined while Blockscout was down are filled in by its catch-up indexer
  once it runs again, so an outage like this one leaves no permanent gap in
  the explorer.

## `*.cbdc-sandbox.local` lookups can take 5 seconds on macOS
- The hosts entries map the four sandbox names to `127.0.0.1` only. On some
  macOS setups the system resolver still sends the AAAA (IPv6) query for a
  `.local` name to multicast DNS, which has no answer and gives up after 5
  seconds. Every new lookup then takes 5 seconds in every client that uses the
  system resolver (observed with `curl`, `cast`, Node.js `fetch` and Python);
  the IPv4 lookup itself is instant. `scutil --dns` shows the `local` domain
  routed to mDNS on an affected machine.
- `waitForApiGateway` asks `curl` for IPv4 only (`-4`), so its readiness probe
  no longer spends its whole 5-second budget on the lookup. Without that, the
  "Testing gateway..." step never finishes on an affected machine even though
  the gateway answers.
- Other tools you run by hand against these names pay the delay on each new
  connection. Use an IPv4-only option where the tool has one (`curl -4`), or
  `kubectl port-forward` against the specific service (see the README).

## CodeQL `js/clear-text-logging` reports on `nb-bond-api` log lines
- Six code-scanning alerts (8 to 13), first reported on 2026-11-23 by a CodeQL
  scan of `development` (CodeQL 2.27.5), were dismissed as false positives on
  2026-11-24. No code-scanning alert was open on 2026-11-30.
- Each said a log line "logs sensitive data returned by process environment as
  clear text": the `auth mode` line in `services/nb-bond-api/src/auth.ts`, the
  listening-port line in `index.ts`, and four block-range and poll-interval
  lines in `ingestion.ts`. The logged values are the auth mode name, the port,
  the poll interval and block numbers; none is a credential. The lines had not
  changed, so the reports most likely came from a changed query or data-flow
  model (not confirmed).
- A change to those lines or a new query version can raise new alerts; check
  what the line logs before dismissing one.

## Gateway can report `Programmed=False` after the move to NGINX Gateway Fabric 2.9.1
- Seen on this sandbox's in-place upgrade from 2.8.1 to 2.9.1 on 2026-11-30.
  Traffic worked on every hostname, but the `Gateway` and all four listeners
  stayed `Programmed=False` with "nginx image version mismatch". The new data
  plane had been configured; six seconds later the old, still terminating 2.8.1
  pod reconnected to the new controller, was rejected, and that result stayed in
  the status.
- It did not clear in the following seven minutes, nor on another
  `./sandbox.sh start`. Restarting the controller cleared it, with no failed
  request and without replacing the data-plane pod:

  ```bash
  kubectl --context kind-cluster-cbdc-monoledger -n nginx-gateway rollout restart deploy/ngf-nginx-gateway-fabric
  ```

- [Upstream issue 6196](https://github.com/nginx/nginx-gateway-fabric/issues/6196)
  describes the same stale status and was open on 2026-11-30. It was seen once
  here, so it may not happen on every upgrade. The in-place upgrade to 2.9.2
  (v0.15.0) has not been run, so the same status may appear there. The sandbox
  scripts do not read this condition. Check it with
  `kubectl --context kind-cluster-cbdc-monoledger -n nginx-gateway get gateway gateway -o yaml`.

## Gateway API 1.7.0 CRDs block a downgrade
- The Gateway API 1.7.0 bundle, installed with NGINX Gateway Fabric 2.9, ships a
  `safe-upgrades` `ValidatingAdmissionPolicy` that refuses CRDs of version 1.6
  or older. On the upgraded sandbox, a server-side dry run of the 1.6.3 bundle
  that 2.8.1 installs was refused for all ten CRDs.
- To go back to 2.8.1, delete the policy and its binding first, then revert the
  version and image pins and run `./infra/infra.sh start`:

  ```bash
  kubectl --context kind-cluster-cbdc-monoledger delete validatingadmissionpolicybinding safe-upgrades.gateway.networking.k8s.io
  ```

  ```bash
  kubectl --context kind-cluster-cbdc-monoledger delete validatingadmissionpolicy safe-upgrades.gateway.networking.k8s.io
  ```

  The downgrade itself has not been exercised. A clean cluster
  (`./sandbox.sh delete`, then `start`) has no policy to remove.
- The deploy script applies the Gateway API CRDs client-side. In the 1.7.0
  bundle the `HTTPRoute` CRD is about 251 KB as JSON, close to the 262,144-byte
  annotation limit that client-side apply runs into; the apply succeeds today.
  If a later bundle is rejected as too long, apply it server-side.

## Local QBFT topology has one validator
- The default sandbox has one QBFT validator, so it has immediate deterministic
  finality but no Byzantine fault tolerance.
- Use at least four independently keyed validators for meaningful QBFT fault
  testing. Do not scale the StatefulSet while sharing its key.

## Legacy Clique installations require a clean QBFT reset
- Clique data, Blockscout data, and application projections cannot be reused by
  the QBFT genesis even though chain ID 2018 is retained.
- The repository migration has completed, but a working copy that still owns
  the legacy `besu-pvc` must run `./sandbox.sh delete` before its first upgraded
  start. The deploy helper intentionally rejects that PVC instead of risking a
  mixed chain identity.

## Besu 26.11.2 data cannot be opened by 26.11.0 without an override
- Besu 26.11.2 checks the version that last started with a data directory
  against its own. A node pinned back to 26.11.0 on data that 26.11.2 last
  started refuses to start while the compatibility check is on. A separate test reported that setting
  `BESU_VERSION_COMPATIBILITY_PROTECTION=false` (or the
  `--version-compatibility-protection=false` option) lets 26.11.0 start and
  re-stamp the directory. This sandbox did not exercise the downgrade; the option
  is listed in the 26.11.2 image's `besu --help`.
- A rollback of the pin therefore needs that override on both nodes for the
  first start, or a clean chain start (`./sandbox.sh delete`). No chart value
  sets it today.

## Foundry + Besu fee settings
- Some deployments require explicit gas settings to avoid
  `upfront cost exceeds account balance`.
- Example working flags are documented in `infra/DEVELOPMENT.md`.
- Both Besu roles must retain the sequenced transaction pool; the layered pool
  can strand zero-fee transactions from the sandbox's unfunded signing roles.

## Foundry signature cache warning (sandbox)
- In constrained environments, Foundry may warn about failing to write
  `~/.foundry/cache/signatures`.
- This does not affect compilation results; ensure the cache directory is
  writable if you want a clean warning-free build.

## nb-ui: Entra silent renewal is refresh-token-based (no redirect-bridge); runtime-unverified locally
- Superseded design (was: "MSAL v5 needs a redirect-bridge for silent token
  refresh"). `acquireTokenSilent` renews access tokens with the refresh token
  MSAL caches for SPAs — a plain network call, no hidden iframes — so no COOP
  redirect-bridge page is needed while a session is valid. Iframe-based silent
  auth was additionally ruled out because third-party-cookie blocking breaks it
  in modern browsers.
- When the refresh token is spent (Entra issues SPAs a fixed ~24 h refresh
  token), `acquireTokenSilent` fails with an interaction-required error; the
  auth layer then flips to a "session expired" state and the auth gate renders
  the login page (`services/nb-ui/src/components/LoginPage.jsx`) instead of
  letting API calls 401 silently.
- The Entra auth path (`services/nb-ui/src/auth/entraAuth.js`) remains dormant
  in the local sandbox (`AUTH_MODE=none`) and cannot be exercised here, so
  silent renewal is build/lint/test-verified but runtime-unverified until a
  non-local deployment running `entra` mode exercises the timed renewal.
- The `@azure/msal-browser` 5.30.0 and `jose` 6.2.18 updates (v0.14.4) were
  exercised only as far as the local sandbox allows: the built MSAL chunk
  initialises in a browser on a secure origin (`localhost`; the plain-HTTP
  sandbox hostname is refused by the library), and `jose` verified locally
  signed tokens with issuer and audience checks. A real sign-in, token
  acquisition and an API call carrying that token have not been run.
- `@azure/msal-browser` 5.31.1 (v0.15.0) was built and unit-tested only; it was
  not loaded in a browser.
- `jose` 6.3.1 (v0.15.1) was built and unit-tested only; no sign-in and no
  token check against a running API has been run with it.

## Closed and finalised auctions cannot be reopened
- `BondAuction` has no closed→open transition and the NB Bond API has no
  reopen endpoint. The NB UI no longer offers a reopen action (removed in
  #225).
- Planned follow-up: none scheduled. Reopening would need an on-chain
  transition in `BondAuction` and a matching API route.
- Related: a *finalised* auction is terminal on-chain (no un-finalise and no
  closed→open transition). Correcting a bad outcome — e.g. a fat-finger bid
  that set the wrong clearing rate — means running a fresh auction for the
  bond, not mutating the finalised one.

## Auction `status: open` doesn't flip when end-time passes (chain semantic)
- `BondAuction.AuctionStatus` only transitions from `BIDDING` to
  `CLOSED` when `closeAuction()` is explicitly called. The end-time
  passing alone doesn't change the status — auctions sit in a
  "limbo": chain refuses new bids (`submitBid` requires
  `block.timestamp <= metadata.end`), but the on-chain status still
  reads `open`.
- This is correct chain behaviour and matches the asymmetric-timing
  follow-up tracked further down — the two windows (bid-accept and
  close-permitted) don't overlap. The UI, however, must reflect the
  time edge so it doesn't offer the operator an un-bidable auction.
- Fixed in the UI by `selectBidAcceptingAuctions(bonds)` (selectors)
  + `isAuctionExpired(auction)` predicate. `PlaceBidModal` shows
  expired-but-open auctions in the dropdown disabled with an inline
  "ended X ago" note; `AuctionDetailPage` hides the "Place bid"
  button on expired auctions; `BiddersPage` disables the per-row
  Place bid button when nothing is biddable. Test mode bypasses the
  UI filter so the operator can confirm the chain-level revert path.
- No backend change needed — the API's pre-check on
  `POST /v1/bidders/{address}/bids` already returns
  `409 bidding window has closed` for expired auctions; the UI fix
  prevents the operator from triggering it by accident.

## nb-bond-api request-path chain reads bubble up as opaque 500s
- Triggered by a briefly unreachable Besu RPC. A request that needs a live
  chain call (auction create, close, finalise, central-bank transaction,
  bidder bid submission) fails with `500 Internal Server Error` and the raw
  error text in `detail`, such as `RPC unavailable: request timeout (…)`.
  Reads of bonds and auctions come from the local projection and answer
  `503 Service Unavailable` when it is incomplete.
- The operator can't tell from a 500 whether the contract reverted (a real
  domain error worth understanding) or the chain is simply unreachable (a
  wait-and-retry condition). The UI surfaces it as a toast, which is
  unhelpful.
- Planned follow-up: in the error middleware
  (`services/nb-bond-api/src/http.ts`), map `RpcUnavailableError` (exported by
  `chain.ts`) and the connection and timeout errors from ethers to `503` with a
  `detail` that says to wait for the Besu pod and retry. The middleware already
  maps `DependencyUnavailableError` to `503`. The frontend's `httpClient.js`
  maps `detail` into the toast body, so the change lands without UI work.

## nb-bond-api answers 500 to a request body it cannot read
- A `POST` with malformed JSON gets `500 Internal Server Error` with the parser
  message in `detail`, and a body over the JSON parser's 100 kB limit gets the
  same status. The expected answers are `400` and `413`. Each one is also logged
  as an unhandled error (checked 2026-12-22).
- The error middleware (`services/nb-bond-api/src/http.ts`) does not read the
  status that the body parser sets on its errors.
- No state changes: the request is rejected before it reaches a route.
- Planned follow-up: pass the parser's 4xx status through the middleware and
  add a test.

## Auction close timing is chain-enforced — no operator discretion
- `BondAuction.closeAuction` reverts with `InBidPhase()` (selector
  `0xeec5b85e`) when `block.timestamp <= metadata.end`. Once an auction
  is created, no one — not even the issuer admin — can close it before
  the scheduled end time, even with a legitimate operational reason
  (data error, network event, regulatory pause, etc.).
- The Test-mode toggle in the operator UI (`services/nb-ui/`) lets the
  operator bypass the API-side end-time pre-check, but the chain
  itself still rejects the close transaction. This is acceptable in
  the sandbox but limits the testbed when bidders / auctioneer
  workflows need to be exercised end-to-end without waiting on
  wall-clock time.
- Update (shipped): closing an auction *after* its scheduled end now
  works reliably. The former Clique chain could leave its clock stale
  indefinitely because it minted blocks only on transactions. QBFT bounds the
  idle lag with a five-minute empty-block period, but `eth_estimateGas` can
  still simulate a close against a latest block from before the scheduled end.
  The API therefore retries the close once with an explicit gas-limit fallback
  (`NB_BOND_API_CLOSE_GAS_LIMIT`) to skip that stale estimation; the mined
  block is stamped at wall-clock > end and the contract accepts it. A
  genuine before-end close (e.g. Test-mode) now returns a clear `409`
  (the `InBidPhase` revert is decoded). This does **not** relax the chain
  rule above — closing *before* `metadata.end` is still rejected on-chain;
  that remains the asymmetric-timing follow-up below. The fallback is required
  by the accepted five-minute idle policy; remove it only together with a
  deliberate timing-policy or contract change and focused timing tests.
- Planned follow-up — asymmetric timing model:
  - Keep the chain check on `submitBid` (`block.timestamp <=
    metadata.end`) so bidders retain a hard-enforced submit deadline.
  - Drop the timing check on `closeAuction`. The operator can close
    any time after BIDDING begins.
  - Require an on-chain `reason` argument when closing before
    `metadata.end` and emit `AuctionClosedEarly(auctionId,
    scheduledEnd, actualClose, reason)` for audit.
  - UI: confirmation modal asks for a reason when closing early;
    surfaces an informational warning when closing past schedule but
    proceeds without one.
- Touches `BondAuction.sol`, `IBondAuction.sol`, `BondManager`,
  `nb-bond-api` ingestion + schemas, `nb-ui` `AuctionLifecyclePanel`,
  and tests across all four layers. Warrants its own implementation plan
  under `docs/plans/` before implementation.

## BondAuction has no `cancelBid` — bids are final once sealed
- `contracts/src/norges-bank/BondAuction.sol` does not expose a
  `cancelBid` / `withdrawBid` function. Once `submitBid()` succeeds in
  the `BIDDING` phase, the bid stays on-chain until the auction
  closes — neither the bidder nor the operator can withdraw it.
- The Bidders page (`services/nb-ui/#/bidders`) reflects this: there
  is no "remove bid" affordance, and the API hard-blocks bidder
  deletion while the bidder has unrevealed bids on an open auction
  (409 with the offending auction id in `errors[]`).
- Planned follow-up: if real-world auction semantics require revision
  before close, add `cancelBid(bytes32 auctionId, uint256 bidIndex)`
  guarded by `msg.sender == bid.bidder` and the `BIDDING` phase, with
  a `BidCancelled` event picked up by ingestion. Tracked in
  [`docs/plans/archive/bidders-and-central-bank-plan.md`](plans/archive/bidders-and-central-bank-plan.md).

## Central Bank operator is not on its own WNOK allowlist by default
- The local WNOK deploy (`contracts/script/norges-bank/07_WnokSetup.s.sol`
  + `11_BondSetup.s.sol`) allowlists Nordea, DNB, and the relevant
  protocol contracts, but does **not** add the Norges Bank operator
  account itself. As a result, `POST /v1/central-bank/wnok/transfer`
  from CB reverts on-chain with `originator not on allowlist` until
  the operator explicitly adds the CB to its own allowlist.
- The Central Bank page (`services/nb-ui/#/central-bank`) detects this
  and surfaces a hint on both the action card and the transfer modal.
- Planned follow-up: decide whether the deploy script should self-add
  the CB to the allowlist by default. For now the explicit step is
  retained because it mirrors the "CB normally only mints, doesn't
  hold" pattern.

## Blockscout backend/frontend images must be source-built — upstream stopped publishing release images
- Upstream Blockscout no longer publishes release-tagged container images to
  any public registry. `ghcr.io/blockscout/blockscout` effectively stops at
  the v9.0.2 era (its `latest` was built 2025-08-14),
  `ghcr.io/blockscout/frontend` stops at v2.3.5 (`latest` built 2025-10-14),
  and Docker Hub publication ended in April 2025. Release tags that were
  pullable earlier (including the previously pinned `v10.0.8` / `v2.7.3`)
  have since been removed from ghcr; only rolling `master` / `main` /
  `prerelease-*` tags are still updated there. Re-checked on 2026-10-27 for
  the `v12.0.3` / `v2.12.1` pins: no release tag past `9.0.2` / `v2.3.5`.
- The backend/frontend pins in `common/images.yaml` therefore name upstream
  refs that cannot be pulled. They are satisfied locally by
  `./sandbox.sh build-images`, which clones the pinned release tags, builds
  both images from source, and pushes them to the local kind registry under a
  content-hash tag (`<tag>-<hash>`; the hash covers `build-images.sh` and the
  pinned refs, as nb-ui, nb-bond-api and bens-microservice do). `./sandbox.sh
  start` deploys exactly that tag and, if the registry does not hold it, stops
  with the command to run before it creates or changes anything.
- On a fresh machine, after `./sandbox.sh registry-reset`, and after upgrading
  to a release that changes the Blockscout build, run
  `./sandbox.sh build-images` before `./sandbox.sh start`. Because the tag
  follows the content, an in-place upgrade needs no clean-up: the new tag is
  pulled by the node and the pods roll, with the database and chain data
  untouched. A repeat run with nothing changed builds, pushes and restarts
  nothing. Old tags stay in the registry until `registry-reset`. The
  smart-contract-verifier image is still published upstream
  (`ghcr.io/blockscout/smart-contract-verifier`) and pulls normally.
- Consequence for any non-local reuse of this stack: that deployment must
  build the two Blockscout images itself (for its own target CPU platform)
  and host them in its own registry.
- The frontend build resolves no dependency version at build time: upstream's
  Dockerfile installs with `pnpm install --frozen-lockfile` from the tag's
  `pnpm-lock.yaml`, and `build-images.sh` stops if that install line is not
  exactly that. The tag `v2.12.1` locked Next.js 16.3.5, which is affected by the
  Next.js advisories fixed in 16.3.6 to 16.4.1 (among them
  [GHSA-2464-fhr4-w9xw](https://github.com/advisories/GHSA-2464-fhr4-w9xw) and
  [GHSA-673q-mjm6-r5xr](https://github.com/advisories/GHSA-673q-mjm6-r5xr)), so
  that build added `pnpm add -w next@16.4.3` on top of the frozen install. From
  `v2.13.0` the lock carries Next.js 16.4.3 itself, the step is gone, and the
  script instead reads every `next@<version>` entry of the cloned lockfile and
  stops the build when one is older than the minimum it names (16.4.3), so a
  future tag cannot bring an affected Next.js back unnoticed. Raise the minimum
  when a newer Next.js advisory is fixed.
- Frontend `v2.13.0` replaced `v2.12.1` on 2026-11-18 for two reasons found in a
  headless Chromium render of every page type (HTTP 200 alone did not show
  either). First, in the sandbox the `v2.12.1` pages returned 200 but stayed
  empty: the body had no content and the browser logged an inline script that
  violated the page's own `script-src` Content-Security-Policy. That build ran
  Next.js 16.4.3, which `build-images.sh` had added on top of `v2.12.1`'s own
  lock (16.3.5; see the previous bullet). The `v2.13.0` release notes describe
  a matching cause: Next.js 16.4 turns on a Turbopack shared runtime that, in a
  production build, emits an inline bootstrap script with neither hash nor
  nonce, which a strict `script-src` blocks; `v2.13.0` switches it off. So this
  was most likely a property of the sandbox's build (Next.js 16.4.3 with the
  policy enforced), not of every `v2.12.1` deployment: the same upstream
  version has been seen rendering normally in another deployment served over
  HTTPS. Not established: that the blocked script was that bootstrap script (the
  browser message was not traced to a script), and whether a regular browser
  shows the same (only the headless render was run, on a plain-HTTP hostname).
  Every page type renders on `v2.13.0` in the sandbox. Second, `v2.13.0` sends a
  3.2 KB `Content-Security-Policy` header, which with the other response
  headers is 4097 bytes on an HTML request, one byte over NGINX's default 4 KB
  `proxy_buffer_size`. The gateway then answered 502
  ("upstream sent too big header") to every browser page request while a request
  without an HTML `Accept` header still worked. `services/blockscout/templates/
  proxy-settings-policy.yaml` raises the buffer to 8k for the Blockscout route.
  The header grows with the length of the app hostname, so any other reverse
  proxy or ingress in front of the frontend must accept response headers larger
  than 4 KB. With `NEXT_PUBLIC_COLOR_THEME_DEFAULT` unset the explorer follows
  the operating system's colour scheme in both versions (`v2.13.0` calls it
  "Auto (System)"), so no theme variable is set.
- No automated check shows that the explorer renders. A request for any page
  returned 200 while the `v2.12.1` pages in the sandbox were empty, so a plain
  HTTP probe cannot catch that class of fault. The adoption of `v2.13.0` was
  checked with a headless browser run by hand; no such check is kept in the
  repository, and adding one would need a browser-automation dependency, which
  needs approval first.
- Correction: the v0.14.1 release notes and the register called the frontend row
  `fixed`; that overstated it. The Node base and the OS bundle are clean, but the
  `@next/swc` binary that the image ships for the sitemap generator embeds its own
  copy of the root list, including "emSign ECC Root CA - G3" (matched by public key
  and by full certificate DER in `@next/swc-linux-arm64-musl` 16.4.3 and 16.4.6). It
  is not loaded by the running server or the startup sitemap tool, so the row stays
  `open` until a Next.js release drops the root.
  The v2.13.0 lockfile locks `@next/swc` 16.4.3 as well, so adopting that tag changed
  nothing here; the 2026-11-18 re-read of the built image confirms it.
- `build-images.sh` also patches three trust-store inputs in the cloned Dockerfiles
  and stops if their text is not found exactly as expected: the backend's
  runtime stage installs with `apk add --upgrade ... ca-certificates
  ca-certificates-bundle`, so the Alpine bundle matches what Alpine 3.24
  publishes (the hexpm base for Alpine 3.24.4 already carries 20261020-r0, so the
  step is a no-op today and keeps the bundle current if Alpine publishes a newer
  one); the backend's deps
  stage swaps three exact, checksummed `mix.lock` entries (cowboy 2.21.0,
  cowlib 2.22.0, jose 1.11.13) into upstream's lock by package name and runs
  `mix deps.get`, which fetches exactly those releases. Through v12.0.4 the
  recipe pinned six more (hackney 4.10.2, certifi 2.18.0, h2 0.15.1, quic 2.6.1,
  ssl_verify_fun 1.1.9, webtransport 0.5.5); upstream's v12.1.0 lock carries
  exactly those entries, so they were dropped, and the build stops if a pinned
  entry is already in upstream's lock. It
  stops if upstream's lock no longer has exactly one entry for a pinned package,
  if the lock after `mix deps.get` differs from the pins, if any other package's
  lock line changed, or if Hex has retired a pinned release with the reason
  `security` or `invalid` (or a reason the script does not recognise). A release
  retired as `deprecated`, `renamed` or `other`, and an audit service that gives
  no report, print a loud warning and the build continues. Every frontend stage
  moves from `node:24.21.0-alpine` to `node:24.24.0-alpine` (pinned by index
  digest), whose built-in root
  list no longer holds "emSign ECC Root CA - G3". All three steps need network access
  at build time, as the rest of the source build already does. Remove each one
  once upstream's base image carries the newer bundle or Node release, or its
  lockfile reaches cowboy 2.21.0, cowlib 2.22.0 and jose 1.11.13 or later.
- The backend dependency pins do not move by themselves, and this matters most
  for `certifi`: the build never takes a newer `certifi`, so a later change to
  the root list reaches the sandbox only when someone re-pins. The pins replace a
  floating `mix deps.update`, which took the newest release at build time; that
  moved hackney, certifi, h2, quic, idna and webtransport between 2026-11-10 and
  2026-11-15, so fresh builds of v0.14.2 and of development before the change
  that introduced the pins failed their own lock assertions. Images that were
  already built, and machines whose registry already held the content tag, were
  not affected. Because the pins are inside `build-images.sh`, which the
  content hash covers, a pin change always moves the image tags. After
  building the backend the script also lists newer releases of the pinned
  packages (`mix hex.outdated`) and repeats the retirement check next to the
  advisory listing; the summary is informational and never fails the build.
  Re-pin when a pinned package gets an advisory (the `mix hex.audit` listing
  shows it), when `certifi` changes its default root list, or when the
  Blockscout pin moves. To re-pin, start a throwaway container from the backend
  deps stage, add `{:name, "== x.y.z", override: true}` entries for the packages
  to the umbrella `mix.exs`, run `mix deps.get` against upstream's lock, copy the
  changed lock lines into `backend_lock_pins` in `build-images.sh`, and soak the
  resulting image before releasing it.
- The backend lockfile also carries Hex package advisories. The three pins
  clear eleven of them (cowboy 2.20.0, cowlib 2.21.0 and jose 1.11.12 are the
  affected versions they replace, all inside upstream's own version
  constraints); upstream's v12.1.0 lock itself clears the hackney, ssl_verify_fun
  and phoenix_html ones. After `build-images.sh` builds the backend it lists what
  is left with `mix hex.audit`; the listing is informational and never fails the
  build. What remains for v12.1.0 (38 advisories in 17 packages, read from the
  build on 2026-12-14):
  - Waiting on upstream: ecto 3.13.6 (high; fixed in 3.14.3, which needs
    decimal 3, while upstream constrains decimal to `~> 2.0` and its `number`
    dependency allows only decimal 1 or 2), decimal 2.4.1 (two medium; fixed in
    3.x), plug_crypto 1.2.5 (medium; fixed in 2.2.1, which needs a newer Phoenix
    than upstream's exact 1.6.17 pin), and phoenix 1.6.17 (three high; two fixed
    in 1.6.18 and one, memory use when decoding socket messages, published
    2026-12-10 and fixed in 1.6.19, but upstream pins 1.6.17 exactly).
  - Published 2026-11-17 to 2026-11-24, after the v12.0.4 adoption, and present
    in the v12.0.4 lock as well: db_connection 2.10.2 (high; fixed in 2.10.3),
    ex_aws 2.7.0 (four: two high, two medium; fixed in 2.8.0) and ex_aws_s3 2.5.9
    (eight: one high, four medium, three low; fixed in 2.6.0), phoenix_live_view
    1.2.13 (medium; fixed in 1.2.14, which upstream's development branch already
    locks), plug 1.20.3 (medium; fixed in 1.20.4) and idna 7.1.0 (medium; fixed in
    8.0.0). ex_aws and ex_aws_s3 are used only by the NFT media handler's S3
    upload, and the sandbox values configure no S3 or AWS setting. These are not
    pinned here: each would be a new pin outside this recipe's scope, and the next
    upstream release is likely to carry some of them.
  - Published 2026-12-07 to 2026-12-12 and not pinned here: mint 1.11.0 (six,
    among them one critical and one high; fixed in 1.12.0), hpax 1.1.0 (three
    medium; fixed in 1.1.1), nimble_csv 1.3.0 (high; fixed in 1.3.1),
    phoenix_live_view 1.2.13 (a second one; fixed in 1.2.16) and absinthe_relay
    1.6.0 (high; fixed only in 2.0.0). The critical mint one needs an
    end-entity certificate in the trust store, and the image's stores hold
    public CA roots only. Whether upstream's version constraints allow the other
    fixed versions has not been checked.
  - No fixed version exists: cloak 1.1.4 (high) and cloak_ecto 1.3.0 (medium).
    Only the explorer's account features use them, and the sandbox does not
    configure those.
  - Reported but not in the release image: brotli 0.3.2 (high).

  Dependabot and the repository scans do not see these, because upstream's
  `mix.lock` is cloned at build time and is not in this repository. Re-check the
  list when the Blockscout pin moves, and drop a pin
  once upstream's lockfile reaches the fixed version.
- The hash covers `build-images.sh`, which names every build base by tag and
  index digest (`node:24.24.0-alpine` for the frontend stages, the hexpm Elixir
  Alpine image for both backend stages), so a base that moves under its tag is
  not picked up silently: the pin changes only by an edit that moves the hash.
  The pinned digests are the ones the v0.14.3 images were built from (the
  built images' layers start with exactly those base layers), except where a
  pin has moved since: the backend stages are on Erlang/OTP 29.2 (Alpine
  3.24.4) since 2026-12-14, while upstream's Dockerfile names 29.1.2. Both digest pins
  stop the build when upstream's `FROM` lines change, which is the reminder to
  re-read the base on a new Blockscout tag. The `apk add --upgrade` steps inside
  the stages still resolve at build time, by design (they bring the CA bundle
  forward).
- Follow-up: watch upstream for a restored publication channel and switch
  back to pulled images when release tags reappear.

## Blockscout v12.1.0: internal-transactions list status and newest-block lookups
- The global `/api/v2/internal-transactions` list returns `meta.status` 2 ("Some
  internal transactions within this block range have not yet been processed")
  where v12.0.4 returned 1. v12.1.0 checks the pending blocks up to the chain head
  on the first page, and the sandbox disables the internal-transactions fetcher
  (`INDEXER_DISABLE_INTERNAL_TRANSACTIONS_FETCHER`), so every block with
  transactions stays pending (402 pending block operations before the upgrade,
  407 after five new transaction blocks). Per-transaction internal-transaction
  responses were identical on both versions. How the explorer's own list page
  renders the status was not seen in a browser.
- Right after a restart, `/api/v2/blocks/<number>` for the newest block answered
  404 until the next block was imported, while the same block resolved by hash.
  This was seen once on v12.1.0 and not compared on v12.0.4, so it may not be
  new. A check that looks up the newest block by number straight after a restart
  can hit it; waiting for the next block clears it.
- Follow-up: re-check both on the next Blockscout pin move, and drop the entry
  when the status is no longer 2 or the explorer is confirmed to render it
  harmlessly.

## Third-party images are pinned by tag and digest

- The Blockscout backend is built on a newer Erlang than upstream names
  (`backend_base_from` in `build-images.sh`): Erlang/OTP 29.2 (2026-12-09)
  fixes advisories in TLS, certificate handling, packet parsing, the compiler
  and the JIT that 29.1.2 has. The backend serves plain HTTP and reaches its
  in-cluster services without TLS, so the TLS and certificate ones concern only
  its outbound HTTPS. Drop `backend_base_from` once upstream names 29.2 or
  later. The backend image needs a rebuild to pick the base up.

- Every third-party image in `common/images.yaml` (Besu, Postgres, the Python
  base of BENS, the smart-contract verifier, the nginx base of the NB UI, the
  local registry, the two NGINX Gateway Fabric images), the Node base in `common/node-version.env`, the Kind node
  image, and the Blockscout build bases in `services/blockscout/build-images.sh`
  is pinned as `<repo>:<tag>@sha256:<multi-arch index digest>`, so amd64 and
  arm64 hosts resolve the same content and a re-pushed tag changes nothing
  until the pin is edited. The two Blockscout source-built refs name upstream
  release tags, not images, and stay tag-only.
  `python3 scripts/verification/check-image-pins.py` (CI: `validate-image-pins`)
  fails on a missing or malformed digest, on a Dockerfile base or image `ARG`
  default without one, and on any file that repeats a reference from
  `common/images.yaml` with a different value. The header of `common/images.yaml`
  says how to bump a pin.
- The digest governs the upstream pull only. The Kind node pulls
  `localhost:5001/<repo>:<tag>-kind` by tag from the local registry, and that
  tag is kept. A digest refresh under an unchanged tag is therefore not picked
  up by a registry or node that already holds the tag; bump the tag where the
  publisher offers one, otherwise run `./infra/infra.sh registry-reset`.
- The pins were taken from the content the sandbox was running, not from the
  newest build of each tag. One tag had moved by then: `registry:3.1.2` was
  re-pushed after the sandbox registry was created, and the pin keeps the
  earlier content (the one the CA-bundle register row was read from). Changing
  to the newer content recreates the registry container, which empties the
  registry (the base images re-sync, the repo-owned and Blockscout images
  rebuild); the registry is only recreated when the image content differs from
  the pin, not when the same content is spelled with a digest.
- Pins do not update themselves, and Dependabot cannot read these files.
  `python3 scripts/verification/report-image-pin-updates.py` lists pins whose
  tag now points at a different digest and newer tags in the same line; a weekly
  workflow (`image-pin-report`) runs it and writes the job summary. It never
  fails a build and opens no pull requests.
- State on 2026-12-14, from `report-image-pin-updates.py` and the publishers'
  release pages. Registry 3.1.4, NGINX Gateway Fabric 2.9.2 and Python 3.14.11
  were adopted on 2026-12-14, and the NB UI build takes nginx 1.30.9 (next
  item). Newer releases not taken: Besu 26.11.3 (assessed 2026-12-02; its only
  change over 26.11.2 schedules a fork on the Hoodi test network; the Besu
  advisories published on 2026-12-14 are all fixed in 26.11.2) and Blockscout
  frontend v2.13.1 (published 2026-11-30; its one change widens a
  Content-Security-Policy for an analytics host the sandbox does not use).
  Newer lines not taken: Python 3.15 (BENS) and Kind node v1.37.0. Node.js
  moved to 26.15.0 and the frontend build base to `node:24.24.0-alpine` on
  2026-12-10, and to 26.15.1 on 2026-12-18. Besu moved to 26.11.2 on
  2026-11-24, skipping 26.11.1, whose only
  change 26.11.2 carries, and PostgreSQL moved to 18.7 the same day. The NB UI
  nginx base pin stays on 1.30.6: Docker Hub, where the pin points, has
  published no newer `nginxinc/nginx-unprivileged` image in the 1.30 line since
  2026-10-19. The same publisher's `nginx-unprivileged:1.30.9-alpine` is on
  `ghcr.io/nginx`; it has not been adopted or tested, and the pin report does
  not see it. `postgres:18.7` shows as moved (its tag resolves to a new digest);
  the pin is unchanged, and the move was not examined.
- **Node.js 26.15.1 is a security update** (released 2026-12-17). It fixes
  [CVE-2026-143945](https://nodejs.org/en/blog/vulnerability/december-2026-json-parse-vulnerability),
  rated critical: `JSON.parse` on certain malformed documents corrupts memory,
  which can crash the process or run code, in every earlier 26.x release. The
  NB Bond API parses JSON from its clients and from the node it reads, so the
  pin moved on 2026-12-18. The NB Bond API and NB UI images need a rebuild to
  pick it up. Node.js 24 is not affected, so the Blockscout frontend build base
  stays on `node:24.24.0-alpine`. The new pin is on `development` and not yet in
  a release: v0.15.1 builds both images on 26.15.0.
- **FastAPI 0.168.1 is left for the next dependency round** (assessed
  2026-12-16, at 0.168.0; 0.168.1 changes only documentation). 0.168.0 lets a
  dependency be decorated with `@contextmanager` or `@asynccontextmanager`; it
  has no security fix, the same requirements as 0.167.0, and the name service
  declares no FastAPI dependencies. The name service stays on 0.167.0.
- **Kubernetes 1.36.8 is not taken.** It fixes CVE-2026-124275 (remote code
  execution in the API server through a CustomResourceDefinition) and
  CVE-2026-126533 (token disclosure by the garbage collector), both of which
  need an authenticated cluster user. The Kind node runs 1.36.4, and no
  `kindest/node` 1.36.8 image is published (checked 2026-12-14).
- Assessment of the security releases of 2026-12-08 and 2026-12-09 (read from
  the publishers' release notes and advisories and from this repository's
  files; nothing was run, and no pin was changed).
  - **Node.js 26.15.0, 24.24.0 and 22.24.0** (2026-12-09) fix 17 listed issues
    (four rated high, twelve medium, one low). None applies to how the sandbox
    uses Node.js: they concern HTTP/2 servers, TLS servers with client
    certificates or SNI contexts, TLS clients that pass a bracketed IPv6 address
    or a per-request identity check, HTTPS servers that refuse clients with
    `socket.destroy()`, PEM public-key parsing, proxy settings, and the
    permission model. The NB Bond API and the Blockscout frontend serve plain
    HTTP and use none of these; the NB UI runs Node.js only at build time. The
    release also updates llhttp (which parses every inbound HTTP request),
    OpenSSL, undici and zstd, and the announcement gives no details for those,
    so they are the reason to move the pins even though no listed issue applies.
    The Docker Hub images `node:26.15.0` and `node:24.24.0-alpine` were
    published on 2026-12-09, and the pins moved to them on 2026-12-10
    (`common/node-version.env` and `services/blockscout/build-images.sh`). The
    NB Bond API, NB UI and Blockscout frontend images need a rebuild to pick
    them up.
  - **npm inside the Node.js base image.** The NB Bond API runtime image is
    built on the full Node.js image. That image carries npm
    (`/usr/local/lib/node_modules/npm`, about 19 MB) with its own bundled
    packages, plus Debian packages the service never uses (git, mercurial,
    compilers), and image scanners report all of them. The service does
    not run npm: the image starts `node` directly. `node:26.15.0` (and
    26.15.1) bundles npm 11.21.3 with brace-expansion 5.0.12, undici 6.29.1
    and ip-address 10.7.5
    (the 26.13.1 base had 5.0.9, 6.28.0 and 10.5.0), which clears the findings
    on those three, but also tar 7.5.22: the advisories published against tar
    from 2026-12-02 are all fixed only in tar 8.0.0 and later, which npm does
    not bundle yet. Debian 13 still has no fix for the open Linux-PAM issues,
    and its glibc security update (2.41-12+deb13u6) is not in the base image
    yet. The NB Bond API runtime stage removes npm (v0.15.1), so the
    running container does not hold it or its bundled packages. Removing files
    in a later layer does not take them out of the base layers, so a scanner
    that reads every layer can still report them. Moving the runtime stage to a
    slim base is not done.
  - **Registry 3.1.3 and 3.1.4** (2026-12-03 and 2026-12-08) fix four high-rated
    issues. Two concern pull-through cache mode (forged token realms, requests
    to internal addresses), which the sandbox registry does not use. The
    others are unauthenticated resource exhaustion: request-body parsing before
    authentication, which runs only on a registry with authentication enabled
    and is reachable on this one only through the anonymous upload route, and
    missing header-read timeouts. The sandbox registry has no authentication,
    listens on the host loopback address and on the Kind network only, and
    already accepts anonymous pushes, so the issues add little exposure here.
    The pin moved to 3.1.4 on 2026-12-14, which recreates the registry
    container (see above).
  - **NGINX Gateway Fabric 2.9.2** (2026-12-09) fixes five CVEs in
    configuration handling: regular-expression path matches, request mirrors,
    authentication filters, `NginxProxy` patches and the agent connection
    identifier. The sandbox routes use `PathPrefix` matches only, define no
    mirrors, authentication filters or `NginxProxy` patches, and run one
    Gateway, so none applies. The pin moved to 2.9.2 on 2026-12-14. Its nginx
    data plane is 1.31.11 (2.9.1 carried 1.31.10), which also has the nginx
    fixes of 2026-12-09.
- The NB UI image upgrades packages on top of its pinned base (since
  2026-11-30). `services/nb-ui/Dockerfile` installs nginx 1.30.9 (1.30.8 until
  2026-12-14) and the four
  nginx modules the base ships from nginx.org's Alpine repository at exact
  versions, checked against the nginx.org signing key that the base carries,
  and raises the Alpine packages that have security fixes to minimum versions.
  - The build needs network access to nginx.org and the Alpine mirror unless
    Docker already caches that layer. It fails if a version is not available.
  - The Alpine part is not reproducible byte for byte: a minimum version
    resolves to the newest build of the package (on 2026-11-30 the zlib minimum
    1.3.2-r1 installed 1.4-r0).
  - The image is about 36 MB larger, because the replaced files stay in the
    base's layers. The running container sees only the new files, but the image
    still carries the base's nginx 1.30.6 binaries and old libraries in an
    earlier layer (read from a built image on 2026-12-04), so a scanner that
    reads every layer can still report them. A base that already ships the fixed
    versions, or a final stage that flattens the layers, removes them.
  - Nothing reports a later fix in these packages; the pin report compares only
    the base tag. Drop the step when the pinned base ships nginx 1.30.9 or later
    and these package versions.
  - No image scanner was available. The installed packages were compared with
    Alpine's security database instead: on 2026-11-30 it listed 67 fixed CVE
    entries in 9 source packages for the base, nginx among them, and none for
    the built image. That comparison covers only fixes Alpine has recorded, not
    unfixed vulnerabilities, and not the application bundle.
- No CI check is a required status check: the branch rulesets require a pull
  request but list no required checks, so `validate-image-pins`, like the other
  validate jobs, blocks a merge only because a reviewer reads its result.
  Making it required is a repository setting, not a code change.
- GitHub Actions are pinned by commit. All but `foundry-rs/foundry-toolchain`
  and `crytic/slither-action` name the release in a comment that Dependabot
  keeps up to date. Not pinned by digest: the optional local tools
  `contracts/slither.sh` (`trailofbits/eth-security-toolbox:latest`, amd64-only)
  and `services/blockscout/bens-microservice/regen-openapi.sh`
  (`openapitools/openapi-generator-cli`, no tag); and the system images inside
  the Kind node, which the pinned node image carries.
- Offline builds: a digest reference cannot be a retag target, so the NB UI,
  NB Bond API and BENS builds cannot reuse the local registry's copy of their
  bases the way a tag-only reference could. After a host Docker cache wipe, one
  upstream pull by digest brings each base back; until then those builds need
  the network. The NB UI build also needs it for its package upgrade (above).
  The sandbox's own pods still pull from the local registry only, except the
  gateway's: the cluster pulls the two NGINX Gateway Fabric images from ghcr.io,
  so a fresh cluster needs the network for them. `registry-sync` does not copy
  them.

## Blockscout does not show BENS names
- Blockscout returns `ens_domain_name: null` for transaction parties that
  BENS resolves. BENS answers `addresses:batch-resolve-names` correctly, and
  Blockscout calls it on reads, but the names do not reach Blockscout's API
  responses. On 2026-10-27 the local sandbox's `GET /api/v2/transactions`
  returned no name for any party of 50 transactions; BENS-side resolution was
  not re-checked then.
- Found during the catch-up indexer work and believed to predate it
  ([`docs/plans/archive/blockscout-catchup-indexer/progress.md`](plans/archive/blockscout-catchup-indexer/progress.md),
  "Follow-ups Found Along the Way").
- Planned follow-up: investigate where the names are dropped between BENS and
  the Blockscout API.

## BENS returns 500 briefly on a fresh Blockscout namespace
- On a newly created `blockscout` namespace the indexer can call BENS before
  BENS has created its `mapping` table, so BENS answers `500` for the first
  few seconds. The catch-up indexer work observed two such responses.
- Evidence:
  [`docs/plans/archive/blockscout-catchup-indexer/progress.md`](plans/archive/blockscout-catchup-indexer/progress.md),
  "Follow-ups Found Along the Way".
- Planned follow-up: investigate whether BENS should create the table before
  it reports ready, or the indexer should retry.

## BENS `addresses:lookup` answers 500 without an address
- `GET /api/v1/{chain_id}/addresses:lookup` without `address` answers `500`.
  `lookup_address` in
  `services/blockscout/bens-microservice/src/openapi_server/impl/domains_extractor.py`
  passes three query arguments also when the query has two parameters. With an
  address it answers normally.
- Seen on 2026-12-16, the same before and after that day's package updates.
- Planned follow-up: pass the address only when the query filters on it.

## sandbox.sh build-images is Blockscout-only today
- `./sandbox.sh build-images` only wraps
  `services/blockscout/build-images.sh`, which clones upstream Blockscout
  and builds the backend + frontend images from source — since upstream
  stopped publishing release images (see the item above), this is the
  required path for the Blockscout images, not just a testing fallback.
  The other Dockerfile-based local services
  (`services/nb-ui`, `services/nb-bond-api`) build their images inside
  their own `<svc>.sh start`.
- `./sandbox.sh build-images` builds both images and then stops before it
  pushes them when the Kind cluster exists but is stopped. `ensureKindRegistry`
  (`common/helpers.sh`) applies the `local-registry-hosting` ConfigMap with
  `kubectl apply` whenever `kind get clusters` lists the cluster, and a stopped
  cluster is still listed, so the apply fails and `set -e` ends the script.
  `start` needs those images, so a stopped sandbox cannot be rebuilt and
  started in that order; start the cluster first, or run `registry-start` and
  push by hand. A possible fix, not made: apply the ConfigMap only when the
  API answers (`kubectl --context=kind-<cluster> get --raw=/readyz`), since
  cluster creation runs `ensureKindRegistry` again once the API is up.
- Planned follow-up: decide whether `./sandbox.sh build-images` should
  remain a Blockscout-only escape hatch, or grow to drive every
  per-service Docker build in one command (parallel `nb-ui.sh start
  --build-only`-style invocations). The right answer depends on how often
  developers want a "rebuild every image without deploying" path.

## Local registry and Docker image cache grow unbounded
- Each content-hash build of `nb-ui`, `nb-bond-api`, or `bens-microservice`
  produces a new image id on the host and a new tag + blobs in the
  `kind-registry` container. Nothing prunes them automatically.
- `<repo>:<tag>` and `localhost:5001/<repo>:<tag>` are **aliases of the same
  image id** — that pair is *not* the waste. The real growth is the
  accumulation of old unique content-hash image ids on the host, plus
  un-garbage-collected blobs in the registry container (registry deletes are
  disabled by default and the container has no volume, so it also survives
  `kind delete cluster`).
- Inspect with `./sandbox.sh image-report` (read-only: running pod images,
  registry tags per service, and which tag is the current build / deployed).
- Reclaim host disk with `./sandbox.sh cleanup-images` — keeps the current +
  2 newest tags per service and the deployed tag, and never removes shared
  base images. Add `--keep N` to change the retention or `--prune-build-cache`
  to also clear the global Docker build cache (affects all projects).
- Reclaim registry space with `./sandbox.sh registry-reset` — recreates the
  registry container and re-syncs base images; repo-owned images rebuild on
  the next start. This is preferred over enabling registry delete + GC for a
  disposable local registry.
- The content hash is not the same on two checkouts of one commit. Each hash
  is taken over a `shasum` listing, which prints the file's path, so the
  absolute path of the checkout is part of the hashed text. This holds for all
  four hashes (`blockscoutSourceBuildHash`, `nbUIBundleHash`,
  `nbBondApiBundleHash` and `bensImageHash` in `common/helpers.sh`): a fresh
  clone at another path computes different tag digits and builds its own tags.
  That is harmless on one machine, but it means a digit string quoted from one
  checkout (in release notes, for example) is not reproducible elsewhere, and
  moving or re-cloning the repository rebuilds every image once. Hashing the
  file content alone, or a path relative to the repository root, would remove
  the dependence; this has not been done, and changing it would move every tag
  once.

## Babel 8 for `nb-bond-api` runs beside Babel 7 inside jest and ESLint
- `nb-bond-api` runs `@babel/core` 8 and `@babel/preset-env` 8 through
  `babel-jest` (dev only: it transforms the compiled `.js` / `.mjs` test inputs,
  including the ESM `@noble/secp256k1`). Babel 8 needs Node `^22.18.0 || >=24.11.0`,
  which the Node 26 pin in `common/node-version.env` satisfies. The two packages
  are coupled: `@babel/preset-env` 8 peer-requires core 8.
- The root `package.json` pins `@babel/core` 8.1.7 as a dev dependency on purpose.
  Without it npm hoists jest's own `@babel/core` 7 to the root, `babel-jest`
  resolves that copy, and the Babel 8 preset would load under core 7. With it,
  `babel-jest` and the workspace share the root core 8. An `overrides` entry on
  `babel-jest` does not work: it cascades into `@jest/transform`, which would then
  run on core 8 without being supported there.
- Jest 30's internals (`@jest/transform`, `jest-config`, `jest-snapshot`,
  `istanbul-lib-instrument`) and `eslint-plugin-react-hooks` depend on
  `@babel/core` 7 directly, so each keeps a nested Babel 7 copy. That is the
  expected duplicate tree. It collapses when those packages support Babel 8;
  then the root dev dependency can go.
- `npm ls` does not report the tree as clean: `npm ls @babel/core --all` exits 1.
  The `@babel/plugin-syntax-*` packages that jest brings through
  `babel-preset-current-node-syntax` are hoisted beside the root core 8 but
  peer-require core 7. `npm ci` accepts the lockfile and the tests pass.
  `npm ls --all` also marks other packages `invalid`; those have not been
  examined (checked 2026-12-22 with npm 11.21.3).

## Open advisories that have no Dependabot alert (2026-12-22)
- `anyio`
  ([GHSA-g36m-r6gw-cj73](https://github.com/agronholm/anyio/security-advisories/GHSA-g36m-r6gw-cj73),
  high): 4.16.0, the version in the name service image, is in range and no fixed
  release exists. It concerns `run_process` with a path-like command, which the
  name service does not call.
- Planned follow-up: move `anyio` when a fixed release appears.

## Every bond holder must be on the WNOK allowlist or the whole coupon payment reverts
- `BondManager.payCoupon` settles every holder in one transaction and does not
  catch cash-leg failures. A single holder that is not on the WNOK allowlist
  (removed after bidding, or an address that received units by transfer)
  makes every coupon payment, including the closing one, revert with
  `SettlementFailure(AllowlistViolation)`; the bond stays `outstanding`.
- Units held by `BondManager` itself (a failed allocation) are exempt: they
  earn no coupon and are burned at maturity without payment.
- Sandbox workaround: add the holder to the WNOK allowlist from the Central
  Bank page, then retry the payment. The 409 detail names the refused address.
- Planned follow-up: decide whether the auction and transfer paths should
  refuse to deliver units to an address that cannot receive WNOK, so this
  state cannot arise.

## BondManager fixes the government reserve account at deployment (`GOV_RESERVE`)
- `BondManager` stores the government reserve account as an `immutable`,
  `GOV_RESERVE` (`contracts/src/norges-bank/BondManager.sol`). It is the WNOK
  account that receives issuance proceeds and pays buyback, coupon, and
  redemption cash (ADR 0004). In the local sandbox it is the fixture reserve
  key (`PK_GOV_RESERVE`), passed by `contracts/script/norges-bank/10_Bond.s.sol`.
- Because it is `immutable`, changing the reserve account requires redeploying
  `BondManager` and re-wiring the bond stack. This is fine for the sandbox, but
  "which account pays the state's obligations" is a governance concern that may
  deserve mutable, role-gated state.
- Planned follow-up: decide whether the designation becomes mutable (admin
  setter with its own ADR) or moves to the settlement layer introduced by
  [`docs/plans/closed-loop-settlement-and-omnibus-custody-plan.md`](plans/closed-loop-settlement-and-omnibus-custody-plan.md).
  The operator Central Bank page surfaces the current account and its WNOK
  balance by reading `BondManager.GOV_RESERVE()`.
