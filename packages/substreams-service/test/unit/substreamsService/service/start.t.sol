// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ProvisionManager } from "@graphprotocol/horizon/contracts/data-service/utilities/ProvisionManager.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { PausableUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceServiceStartTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Service_Start(uint256 tokens) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.dataServiceOperator);
        _startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_MultipleNetworks(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.dataServiceOperator);
        _startService(users.provider, _createServiceData(NETWORK));
        _startService(users.provider, _createServiceData("eip155:1"));
    }

    function test_SubstreamsService_Service_Start_MultipleProviders(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        address newProvider = createUser("newProvider");
        resetPrank(newProvider);
        _createProvision(newProvider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        _register(newProvider, abi.encode("url", "geoHash", address(0)));

        resetPrank(users.dataServiceOperator);
        _startService(users.provider, _createServiceData(NETWORK));
        _startService(newProvider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_RevertWhen_NotDataServiceOperator(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceNotDataServiceOperator.selector, users.provider)
        );
        substreamsService.startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_RevertWhen_Governor(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.governor);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceNotDataServiceOperator.selector, users.governor)
        );
        substreamsService.startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_RevertWhen_NotRegistered(
        uint256 tokens
    ) public useProvider useProvision(tokens) {
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceProviderNotRegistered.selector, users.provider)
        );
        substreamsService.startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_RevertWhen_InvalidProvision(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.governor);
        substreamsService.setMinimumProvisionTokens(tokens + 1);

        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerInvalidValue.selector,
                "tokens",
                tokens,
                tokens + 1,
                MAXIMUM_PROVISION_TOKENS
            )
        );
        substreamsService.startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_RevertWhen_AlreadyStarted(
        uint256 tokens
    ) public useProvider useService(tokens) {
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceAlreadyStarted.selector, users.provider, NETWORK)
        );
        substreamsService.startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Start_RevertIf_InvalidVersion(
        uint256 tokens,
        uint8 version
    ) public useProvider useRegisteredProvider(tokens) {
        vm.assume(version != 1);
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceInvalidServiceDataVersion.selector, version)
        );
        substreamsService.startService(users.provider, abi.encode(version, abi.encode(NETWORK)));
    }

    function test_SubstreamsService_Service_Start_RevertIf_EmptyNetwork(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceEmptyNetwork.selector));
        substreamsService.startService(users.provider, _createServiceData(""));
    }

    function test_SubstreamsService_Service_Start_RevertWhen_Paused(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        resetPrank(users.dataServiceOperator);
        vm.expectRevert(abi.encodeWithSelector(PausableUpgradeable.EnforcedPause.selector));
        substreamsService.startService(users.provider, _createServiceData(NETWORK));
    }
}
