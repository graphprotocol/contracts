// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceProviderPaymentsDestinationTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Provider_SetPaymentsDestination(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        _setPaymentsDestination(users.paymentsDestination);
    }

    function test_SubstreamsService_Provider_SetPaymentsDestination_ToZero(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        _setPaymentsDestination(users.paymentsDestination);
        _setPaymentsDestination(address(0));
    }

    function test_SubstreamsService_Provider_SetPaymentsDestination_RevertIf_SubstreamsService(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        vm.expectRevert(
            abi.encodeWithSelector(
                ISubstreamsService.SubstreamsServiceInvalidPaymentsDestination.selector,
                address(substreamsService)
            )
        );
        substreamsService.setPaymentsDestination(address(substreamsService));
    }
}
