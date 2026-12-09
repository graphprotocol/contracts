// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";
import { OwnableUpgradeable } from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract SubstreamsServiceGovernanceDataServiceOperatorTest is SubstreamsServiceTest {
    /*
     * ACTIONS
     */

    function _setDataServiceOperator(address _dataServiceOperator) internal {
        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.DataServiceOperatorSet(_dataServiceOperator);
        substreamsService.setDataServiceOperator(_dataServiceOperator);
        assertEq(substreamsService.dataServiceOperator(), _dataServiceOperator);
    }

    /*
     * TESTS
     */

    function test_Governance_SetDataServiceOperator(address dataServiceOperator) public useGovernor {
        _setDataServiceOperator(dataServiceOperator);
    }

    function test_Governance_SetDataServiceOperator_ReplacesPrevious(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        address newDataServiceOperator = createUser("newDataServiceOperator");
        resetPrank(users.governor);
        _setDataServiceOperator(newDataServiceOperator);

        // The previous data service operator can no longer start services
        resetPrank(users.dataServiceOperator);
        vm.expectRevert(
            abi.encodeWithSelector(
                ISubstreamsService.SubstreamsServiceNotDataServiceOperator.selector,
                users.dataServiceOperator
            )
        );
        substreamsService.startService(users.provider, _createServiceData(NETWORK));

        resetPrank(newDataServiceOperator);
        _startService(users.provider, _createServiceData(NETWORK));
    }

    function test_Governance_SetDataServiceOperator_RevertWhen_NotGovernor() public useProvider {
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.provider));
        substreamsService.setDataServiceOperator(users.provider);
    }

    function test_Governance_SetDataServiceOperator_RevertWhen_DataServiceOperator() public useDataServiceOperator {
        vm.expectRevert(
            abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.dataServiceOperator)
        );
        substreamsService.setDataServiceOperator(users.provider);
    }
}
