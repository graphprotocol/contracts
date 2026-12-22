# @graphprotocol/subgraph-service

## 1.2.0

### Minor Changes

- ea25620: Add L2GNS, GNS, L2Curation, their storage contracts and Multicall, ported from the former `contracts` package to Solidity 0.8.35 with the same behaviour and storage layout, plus `InitializableV3`, a copy of OpenZeppelin 3.4.2's `Initializable` that keeps its storage slots. The artifacts are `@graphprotocol/subgraph-service/artifacts/contracts/l2/curation/L2Curation.sol/L2Curation.json` and `@graphprotocol/subgraph-service/artifacts/contracts/l2/discovery/L2GNS.sol/L2GNS.json`.
- d512e3d: `L2GNS.publishNewVersion` now reverts when the upgrade mints no version signal ("GNS: Upgrade minted no signal") or prices the new version signal above `MAX_UPGRADE_SIGNAL_PRICE` (1e9 token wei per wei of signal) ("GNS: Upgrade signal price too high"), or loses more than `MAX_ROUNDING_ERROR` (0.1%) of the tokens moved to rounding ("GNS: Upgrade rounding error too high"), independent of `signalOutMin`.

  `vSignalToNSignal` and `tokensToNSignal` now revert with "GNS: Subgraph has no version signal" when a subgraph has name signal but no version signal. This includes deprecated subgraphs whose curators have not withdrawn, which used to get a 1:1 quote. Curator balances bridged from L1 into such a subgraph are returned to the curator.

  The 3-argument `publishNewVersion(uint256,bytes32,bytes32)` is removed from GNS; use the 4-argument L2GNS version with `signalOutMin`.

### Patch Changes

- 209c308: GNS `multicall` now forwards a failing call's revert data unchanged (including panics and custom errors) and reverts with `FailedCall()` when the call reverts without data.

## 1.1.1

### Patch Changes

- remove return types from IGraphTokenLockWalletToolshed

## 1.1.0

### Minor Changes

- Graph Horizon phase 3 mainnet deployment

## 1.0.1

### Patch Changes

- Fix L2Curation implementation address in subgraph service address book.

## 1.0.0

### Major Changes

- Deploy horizon to testnet

## 0.5.0

### Minor Changes

- Updated indexer struct and function signature

## 0.4.1

### Patch Changes

- Ensure latest build is published to npm

## 0.4.0

### Minor Changes

- Extracted contract interfaces into its own package

## 0.3.5

### Patch Changes

- Add GNS to deployments

## 0.3.4

### Patch Changes

- chore: fix package visibility

## 0.3.3

### Patch Changes

- Fix missing public getter from toolshed interface

## 0.3.2

### Patch Changes

- Fix IServiceRegistry import in subgraph service toolshed deployment

## 0.3.1

### Patch Changes

- Use proper types for Curation contract, add epochLength to EpochManager import in Horizon.

## 0.3.0

### Minor Changes

- Publish types for contracts packages

## 0.2.1

### Patch Changes

- Pin ethers version

## 0.2.0

### Minor Changes

- Publish scratch testnet 2 address book

## 0.1.1

### Patch Changes

- Publish fork 1 deployment

## 0.1.0

### Minor Changes

- Publish initial dev versions
