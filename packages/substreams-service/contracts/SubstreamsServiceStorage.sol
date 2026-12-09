// SPDX-License-Identifier: GPL-3.0-or-later

pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";

/**
 * @title SubstreamsServiceV1Storage
 * @author The Graph Foundation
 * @notice This contract holds all the storage variables for the Substreams Service contract
 * @dev New storage variables must be appended in a new versioned storage contract to keep the
 * layout upgrade safe.
 *
 * @custom:security-contact Please email security+contracts@thegraph.com if you find any
 * bugs. We may have an active bug bounty program.
 */
abstract contract SubstreamsServiceV1Storage is ISubstreamsService {
    /// @notice Providers registered in the data service
    mapping(address serviceProvider => ISubstreamsService.Provider details) public override providers;

    /// @notice Destination of provider payments
    mapping(address serviceProvider => address destination) public override paymentsDestination;

    /// @notice The data service operator
    address public override dataServiceOperator;

    /// @notice The cut of query fees taken by the data service, in PPM
    uint256 public override dataServiceCut;

    /// @notice Active services, keyed by provider and the keccak256 hash of the CAIP-2 network id
    mapping(address serviceProvider => mapping(bytes32 networkKey => bool active)) internal _services;
}
