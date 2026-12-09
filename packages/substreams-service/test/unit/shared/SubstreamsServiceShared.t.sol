// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { IDataService } from "@graphprotocol/interfaces/contracts/data-service/IDataService.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";

import { HorizonStakingSharedTest } from "./HorizonStakingShared.t.sol";

abstract contract SubstreamsServiceSharedTest is HorizonStakingSharedTest {
    /*
     * MODIFIERS
     */

    modifier useProvider() {
        vm.startPrank(users.provider);
        _;
        vm.stopPrank();
    }

    modifier useProvision(uint256 tokens) {
        vm.assume(tokens >= MINIMUM_PROVISION_TOKENS);
        vm.assume(tokens < MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        _;
    }

    modifier useRegisteredProvider(uint256 tokens) {
        vm.assume(tokens >= MINIMUM_PROVISION_TOKENS);
        vm.assume(tokens < MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        _register(users.provider, abi.encode("url", "geoHash", address(0)));
        _;
    }

    modifier useService(uint256 tokens) {
        vm.assume(tokens >= MINIMUM_PROVISION_TOKENS);
        vm.assume(tokens < MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        _register(users.provider, abi.encode("url", "geoHash", address(0)));
        (, address msgSender, ) = vm.readCallers();
        resetPrank(users.dataServiceOperator);
        _startService(users.provider, _createServiceData(NETWORK));
        resetPrank(msgSender);
        _;
    }

    /*
     * ACTIONS
     */

    function _register(address _provider, bytes memory _data) internal {
        (string memory url, string memory geohash, address paymentsDestination) = abi.decode(
            _data,
            (string, string, address)
        );

        vm.expectEmit(address(substreamsService));
        emit IDataService.ServiceProviderRegistered(_provider, _data);

        // Register provider
        substreamsService.register(_provider, _data);

        // Check registered provider data
        (string memory providerUrl, string memory providerGeohash) = substreamsService.providers(_provider);
        assertEq(providerUrl, url);
        assertEq(providerGeohash, geohash);

        // Check payments destination
        assertEq(substreamsService.paymentsDestination(_provider), paymentsDestination);
    }

    function _startService(address _provider, bytes memory _data) internal {
        string memory network = _decodeNetwork(_data);

        vm.expectEmit(address(substreamsService));
        emit IDataService.ServiceStarted(_provider, _data);
        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.NetworkServiceStarted(_provider, keccak256(bytes(network)), network);

        // Start service
        substreamsService.startService(_provider, _data);
    }

    function _stopService(address _provider, bytes memory _data) internal {
        string memory network = _decodeNetwork(_data);

        vm.expectEmit(address(substreamsService));
        emit IDataService.ServiceStopped(_provider, _data);
        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.NetworkServiceStopped(_provider, keccak256(bytes(network)), network);

        // Stop service
        substreamsService.stopService(_provider, _data);
    }

    /*
     * HELPERS
     */

    function _createServiceData(string memory _network) internal pure returns (bytes memory) {
        return abi.encode(uint8(1), abi.encode(_network));
    }

    /*
     * PRIVATE FUNCTIONS
     */

    function _decodeNetwork(bytes memory _data) private pure returns (string memory) {
        (, bytes memory payload) = abi.decode(_data, (uint8, bytes));
        return abi.decode(payload, (string));
    }
}
