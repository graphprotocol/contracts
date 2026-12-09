// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceServiceStopTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Service_Stop_ByDataServiceOperator(
        uint256 tokens
    ) public useProvider useService(tokens) {
        resetPrank(users.dataServiceOperator);
        _stopService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_ByProvider(uint256 tokens) public useProvider useService(tokens) {
        _stopService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_ByOperator(uint256 tokens) public useProvider useService(tokens) {
        staking.setOperator(address(substreamsService), users.operator, true);
        resetPrank(users.operator);
        _stopService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_WhenPaused(uint256 tokens) public useProvider useService(tokens) {
        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        resetPrank(users.dataServiceOperator);
        _stopService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_AndStartAgain(uint256 tokens) public useProvider useService(tokens) {
        resetPrank(users.dataServiceOperator);
        _stopService(users.provider, _createServiceData(NETWORK));
        _startService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_Multicall(uint256 tokens) public useProvider useService(tokens) {
        resetPrank(users.dataServiceOperator);
        _startService(users.provider, _createServiceData("eip155:1"));

        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeCall(substreamsService.stopService, (users.provider, _createServiceData(NETWORK)));
        calls[1] = abi.encodeCall(substreamsService.stopService, (users.provider, _createServiceData("eip155:1")));
        substreamsService.multicall(calls);

        // Both services are stopped, so they can be started again
        _startService(users.provider, _createServiceData(NETWORK));
        _startService(users.provider, _createServiceData("eip155:1"));
    }

    function test_SubstreamsService_Service_Stop_RevertWhen_NotAuthorized(
        uint256 tokens
    ) public useProvider useService(tokens) {
        resetPrank(users.payer);
        vm.expectRevert(
            abi.encodeWithSelector(
                ISubstreamsService.SubstreamsServiceNotAuthorizedToStopService.selector,
                users.provider,
                users.payer
            )
        );
        substreamsService.stopService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_RevertWhen_NotStarted(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceNotStarted.selector, users.provider, NETWORK)
        );
        substreamsService.stopService(users.provider, _createServiceData(NETWORK));
    }

    function test_SubstreamsService_Service_Stop_RevertIf_InvalidVersion(
        uint256 tokens,
        uint8 version
    ) public useProvider useService(tokens) {
        vm.assume(version != 1);
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceInvalidServiceDataVersion.selector, version)
        );
        substreamsService.stopService(users.provider, abi.encode(version, abi.encode(NETWORK)));
    }
}
