# 🌊 Substreams Service

The Substreams Service is a data service built on top of Graph Horizon for Substreams streaming. Providers provision stake to it, register, and collect query fees for the data they stream. Payments go through `GraphTallyCollector`: consumers (or a payer service acting for them) sign receipt aggregate vouchers (RAVs), and providers collect them from `PaymentsEscrow`.

The off-chain runtime (consumer sidecar, provider gateway, oracle) lives in [graphprotocol/substreams-data-service](https://github.com/graphprotocol/substreams-data-service).

## Status

This package implements phase 1. The contract is upgradeable, owned and pausable. Providers register and collect query fees through `GraphTallyCollector`; the data service operator starts network services, and the operator or an authorized provider representative can stop them. The data service cut starts at zero and is configurable by the owner. Slashing is not supported and reverts with `SubstreamsServiceNotImplemented`.

## Development

```bash
# Build the package and its workspace dependencies
pnpm build

# Run the Foundry tests
pnpm test:self
```
