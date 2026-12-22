# @graphprotocol/address-book

## 1.6.0

### Minor Changes

- a4c3c06: Add the GraphCurationToken and SubgraphNFTDescriptor addresses for Arbitrum One and Arbitrum Sepolia to the horizon address book.
- 85c8054: Add the L1 deployment addresses (`@graphprotocol/address-book/legacy/addresses.json`) for Ethereum mainnet and Sepolia.

### Patch Changes

- 2686916: Update the Arbitrum One implementations of L2GNS, L2Curation and RewardsManager after their upgrade, and fix the outdated L2GNS and L2Curation implementation entries in the subgraph-service address book.

## 1.5.0

### Minor Changes

- 7ebfbd1: Add DataEdge addresses (`@graphprotocol/address-book/data-edge/addresses.json`): EBO, SAO and REO EventfulDataEdge deployments on Arbitrum One and Arbitrum Sepolia, plus the EBO DataEdge on Ethereum mainnet and EBO EventfulDataEdge on Sepolia.

## 1.4.0

### Minor Changes

- Mainnet upgrade on Arbitrum One: promote the fixed SubgraphService implementation (0x09a72545d2040dc6ac3686631daff113e492f8ea, rejects the SubgraphService itself as a payments destination) and the fixed L2GNS implementation (0xa3946606960eee45c9b855de8d3cd30b9c875c34, adds slippage protection to publishNewVersion).

## 1.3.0

### Minor Changes

- GIP-0088 mainnet activation on Arbitrum One: promote upgraded implementations for RewardsManager, SubgraphService, HorizonStaking, L2Curation, DisputeManager and PaymentsEscrow, and add the new IssuanceAllocator, Rewards Eligibility Oracle (A/B/Mock), DefaultAllocation, ReclaimedRewards, DirectAllocation implementation and RecurringCollector/RecurringAgreementManager addresses (Arbitrum One + Arbitrum Sepolia).

## 1.2.0

### Minor Changes

- Upgraded Rewards Manager and Subgraph Service with Rewards Eligibility Oracle and rewards reclaiming.

## 1.1.0

### Minor Changes

- Graph Horizon phase 3 mainnet deployment

## 1.0.1

### Patch Changes

- Fix L2Curation implementation address in subgraph service address book.

## 1.0.0

### Major Changes

- Deploy horizon to testnet

## 0.1.0

### Minor Changes

- Initial release of @graphprotocol/address-book

  This package provides contract addresses for The Graph Protocol:
  - Horizon protocol addresses
  - Subgraph Service addresses
  - Automatic symlink handling for publishing
