---
'@graphprotocol/subgraph-service': minor
---

`L2GNS.publishNewVersion` now reverts when the upgrade mints no version signal ("GNS: Upgrade minted no signal") or prices the new version signal above `MAX_UPGRADE_SIGNAL_PRICE` (1e9 token wei per wei of signal) ("GNS: Upgrade signal price too high"), or loses more than `MAX_ROUNDING_ERROR` (0.1%) of the tokens moved to rounding ("GNS: Upgrade rounding error too high"), independent of `signalOutMin`.

`vSignalToNSignal` and `tokensToNSignal` now revert with "GNS: Subgraph has no version signal" when a subgraph has name signal but no version signal. This includes deprecated subgraphs whose curators have not withdrawn, which used to get a 1:1 quote. Curator balances bridged from L1 into such a subgraph are returned to the curator.

The 3-argument `publishNewVersion(uint256,bytes32,bytes32)` is removed from GNS; use the 4-argument L2GNS version with `signalOutMin`.
