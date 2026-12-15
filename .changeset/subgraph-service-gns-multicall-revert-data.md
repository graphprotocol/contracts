---
'@graphprotocol/subgraph-service': patch
---

GNS `multicall` now forwards a failing call's revert data unchanged (including panics and custom errors) and reverts with `FailedCall()` when the call reverts without data.
