// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

abstract contract Constants {
    uint256 internal constant MAX_TOKENS = 10_000_000_000 ether;
    uint256 internal constant MAX_PPM = 1_000_000;
    // Substreams Service
    uint256 internal constant MINIMUM_PROVISION_TOKENS = 1000 ether;
    uint256 internal constant MAXIMUM_PROVISION_TOKENS = type(uint256).max;
    string internal constant NETWORK = "eip155:42161";
    // Provision parameters, there is no slashing so they are not restricted
    uint32 internal constant MAX_VERIFIER_CUT = 0;
    uint64 internal constant THAWING_PERIOD = 0;
    // Staking
    uint64 internal constant MAX_WAIT_PERIOD = 28 days;
    // GraphEscrow parameters
    uint256 internal constant WITHDRAW_ESCROW_THAWING_PERIOD = 60;
    // GraphPayments parameters
    uint256 internal constant PROTOCOL_PAYMENT_CUT = 10000;
    // GraphTallyCollector parameters
    uint256 public constant REVOKE_SIGNER_THAWING_PERIOD = 7 days;
}
