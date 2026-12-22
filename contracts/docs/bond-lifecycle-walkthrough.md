# Bond Lifecycle Walkthrough

This is a minimal external integration walkthrough for the primary bond flow in
the sandbox:

deploy -> create auction -> encrypt and submit bids -> close and finalise ->
pay coupons (the final one repays principal and closes the bond)

The recommended integration surface is
[`BondManager`](../src/norges-bank/BondManager.sol). The other contracts in the
flow are still important, but most lifecycle actions are orchestrated through
that manager contract.

If you prefer a service-assisted operator path instead of calling the contracts
directly, see [`services/nb-bond-api/README.md`](../../services/nb-bond-api/README.md)
and [`services/nb-bond-api/DEVELOPMENT.md`](../../services/nb-bond-api/DEVELOPMENT.md).
That service can create auctions, close them, compute allocations off-chain,
submit finalisation, and pay coupons, where the final payment repays principal
and closes the bond. Dealer bid
submission still happens on-chain through the CLIs under `scripts/`.

## Before you start

- Use the full sandbox if you want the closest supported local setup:
  `./sandbox.sh start`
- Use the contracts-only path if Besu and the surrounding infra are already
  running:
  `cd contracts && ./contracts.sh start`
- Before running the contracts flow directly, generate the local fixture files:
  `node scripts/generate-local-sandbox-fixtures.mjs`
- Install the bid helper tools before trying to submit sealed bids:
  `cd scripts/bid-encryption && npm install`
  `cd scripts/bid-submitter && npm install`
- The generated local bidder keys live in
  `scripts/bid-submitter/examples/bids.keys.json`, and the runnable encrypt
  inputs live under `.tmp/bid-encryption/examples/`.

The walkthrough below assumes that the deployment and setup scripts have already
granted the expected roles and approvals for the bond stack. In the repo, those
steps are handled by:

- [`contracts/script/norges-bank/10_Bond.s.sol`](../script/norges-bank/10_Bond.s.sol)
- [`contracts/script/norges-bank/11_BondSetup.s.sol`](../script/norges-bank/11_BondSetup.s.sol)

## 1. Deploy the contracts

Recommended path:

```bash
cd contracts
./contracts.sh start --verify
```

This deploys the contract set used by the sandbox and optionally verifies the
deployments in Blockscout.

If you are working against a generic RPC outside the sandbox, use:

```bash
cd contracts
./run-scripts.sh <network-or-rpc-url> <chain-id>
```

After deployment, the contract addresses are registered in
[`GlobalRegistry`](../src/common/GlobalRegistry.sol). In the sandbox, the
deployment scripts register at least the core bond stack:

- `BondAuction`
- `BondManager`
- `BondToken`
- `BondDvP`
- `Wnok`

`BondManager` is deployed with the government reserve account, a WNOK holder
that receives issuance proceeds and pays buyback, coupon, and redemption cash.

## 2. Create the initial bond auction

From a wallet with `BOND_MANAGER_ROLE`, call:

```solidity
BondManager.deployBondWithAuction(
    isin,
    end,
    auctionPubKey,
    offering,
    maturityDurationYears
);
```

What this does:

- creates a new ISIN-backed partition in `BondToken`
- opens an initial RATE auction in `BondAuction`
- marks the ISIN as active in `BondManager`

Immediately after creation, resolve the current auction id:

```solidity
bytes32 auctionId = BondAuction.getAuctionId(isin);
```

You need that `auctionId` for bid signing, encryption, and submission.

NB Bond API equivalent:

- `POST /v1/bonds`, then `POST /v1/bonds/{isin}/auctions`

The second call returns the updated bond: the auction id is `auctions[].id`, the
sealing key is `auctions[].sealingPubKey`, and the contract addresses for the
dealer-side bid flow are under `contracts`.

## 3. Encrypt and submit bids

Use the bid encryption helper to produce contract-compatible ciphertext and
bidder signatures:

```bash
cd scripts/bid-encryption
npm run encrypt -- ../../.tmp/bid-encryption/examples/basic/seal.example.json ../../.tmp/bid-encryption/examples/basic/sealed.json \
  --chainId 2018 \
  --verifyingContract <bond-auction-address> \
  --auctionId <auction-id>
```

Then submit the sealed bids:

```bash
cd scripts/bid-submitter
npm run submit -- --sealed-bids ../../.tmp/bid-encryption/examples/basic/sealed.json \
  --keys ./examples/bids.keys.json \
  --bond-auction <bond-auction-address> \
  --auction-id <auction-id> \
  --rpc-url http://besu.cbdc-sandbox.local:8545
```

What the chain stores at this point:

- encrypted bid payloads
- `plaintextHash` values
- bidder addresses

What is still off-chain:

- bid decryption
- clearing logic
- allocation assembly
- bidder proof assembly

If you are operating through the NB Bond API, dealers still use this exact
on-chain bid path. The API does not accept bids over HTTP.

## 4. Close and finalise the auction

After `end` has passed, close the auction from a wallet with
`BOND_MANAGER_ROLE`:

```solidity
BondManager.closeAuction(isin);
```

This returns the sealed bids through `BondAuction`, which your off-chain logic
must decrypt and process.

Your off-chain integration then needs to build:

- `IBondAuction.Allocation[]`
- `IBondAuction.BidVerification[]`

The relevant shapes are defined in
[`contracts/src/norges-bank/interfaces/IBondAuction.sol`](../src/norges-bank/interfaces/IBondAuction.sol):

```solidity
struct Allocation {
    string isin;
    address bidder;
    uint256 units;
    uint256 rate;
    AuctionType auctionType;
}

struct BidVerification {
    uint256 bidIndex;
    uint256 bidderNonce;
    bytes bidderSig;
}
```

Then finalise the auction:

```solidity
BondManager.finaliseAuction(isin, allocations, proofs);
```

For RATE auctions this will:

- finalise the sealed-bid auction
- mint the allocated bond units
- set coupon parameters on the partition
- run DvP settlement against `Wnok`

NB Bond API equivalents:

- `PATCH /v1/auctions/{auctionId}` with body `{"status": "closed"}`
- `PUT /v1/auctions/{auctionId}/finalisation`

The service owns the sealing keypair, unseals bids off-chain, computes the
allocation, and builds the proof tuples before sending
`BondManager.finaliseAuction(...)` on-chain.

For exact proof generation and allocation examples, use:

- [`contracts/test/integration/BondLifecycle.t.sol`](../test/integration/BondLifecycle.t.sol)
- [`contracts/test/norges-bank/BondManager.t.sol`](../test/norges-bank/BondManager.t.sol)
- [`contracts/test/utils/AuctionHelper.sol`](../test/utils/AuctionHelper.sol)

## 5. Pay coupons

After the coupon interval has elapsed, call:

```solidity
BondManager.payCoupon(isin, holders);
```

Important requirement:

- `holders` must cover the full current holder set for the ISIN partition,
  including `BondManager` itself when a failed allocation left unsold units on it.

The contract verifies that the processed balances match total supply before it
updates coupon state. If your holder list is incomplete, the payment flow
reverts instead of silently underpaying. Unsold units held by the manager earn
no coupon.

Repeat this step once per coupon period. The final period closes the bond in
the same transaction:

- each holder receives the final coupon plus the nominal value of their units,
  in WNOK from the government reserve account, and their units are burned
- unsold units held by the manager are burned without payment
- partition supply must reach zero, `BondToken` marks the partition matured,
  and `BondMatured(isin, paymentCount, principalPaid, couponPaid, unsoldBurned)`
  is emitted once

There is no separate redemption call.

NB Bond API equivalent:

- `POST /v1/bonds/{isin}/coupon-payments`

## Common variants

### Extension

To reopen an existing bond for additional issuance, use:

```solidity
BondManager.extendBondWithAuction(isin, end, auctionPubKey, additionalOffering);
```

This creates a PRICE auction rather than a RATE auction.

### Buyback

To retire outstanding supply early, use:

```solidity
BondManager.buybackWithAuction(isin, end, auctionPubKey, buybackSize);
```

This creates a BUYBACK auction and settles through the buyback path in
`BondDvP`.

## Practical integration notes

- `BondManager` is the intended orchestration entrypoint for the lifecycle
  above. Do not bypass it unless you deliberately want lower-level control.
- The off-chain auction operator is responsible for decrypting bids and
  computing allocations. The chain does not derive the clearing result on its
  own.
- `payCoupon()` depends on a complete holder list. That holder discovery is
  currently an off-chain integration concern.
- The local setup scripts also prepare cash-side allowlists and approvals. If
  those are missing, finalisation or coupon payment (including the closing
  payment) can fail at settlement time.

## Where to go deeper

- [`contracts-reference.md`](./contracts-reference.md) for the surrounding
  contract map
- [`contracts-security.md`](./contracts-security.md) for role and trust
  assumptions
- [`contracts-versioning.md`](./contracts-versioning.md) for ABI and interface
  stability expectations
- [`scripts/bid-encryption/README.md`](../../scripts/bid-encryption/README.md)
  for ciphertext generation
- [`scripts/bid-submitter/README.md`](../../scripts/bid-submitter/README.md)
  for on-chain bid submission
- [`services/nb-bond-api/DEVELOPMENT.md`](../../services/nb-bond-api/DEVELOPMENT.md)
  for the HTTP operator flow around auctions, coupon payment, and maturity
