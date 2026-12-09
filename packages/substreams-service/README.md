# 🌊 Substreams Service

The Substreams Service is a data service built on top of Graph Horizon for Substreams streaming. Providers provision stake to it, register, and collect query fees for the data they stream. Payments go through `GraphTallyCollector`: consumers (or a payer service acting for them) sign receipt aggregate vouchers (RAVs), and providers collect them from `PaymentsEscrow`.

The off-chain runtime (consumer sidecar, provider gateway, oracle) lives in [graphprotocol/substreams-data-service](https://github.com/graphprotocol/substreams-data-service).

## Status

This package is a skeleton. The contract is upgradeable, owned and pausable, and sets the provision token range at initialization. Registration, collection, service start/stop and slashing are not implemented yet and revert with `SubstreamsServiceNotImplemented`.

## Development

```bash
# Build the package and its workspace dependencies
pnpm build

# Run the Foundry tests
pnpm test:self
```
