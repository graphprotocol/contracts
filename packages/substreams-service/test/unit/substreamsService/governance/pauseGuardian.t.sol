// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { IDataServicePausable } from "@graphprotocol/interfaces/contracts/data-service/IDataServicePausable.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";
import { OwnableUpgradeable } from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract SubstreamsServiceGovernancePauseGuardianTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_Governance_SetPauseGuardian() public useGovernor {
        // users.pauseGuardian is already set in setUp, use a new address
        address newGuardian = createUser("newPauseGuardian");

        vm.expectEmit(address(substreamsService));
        emit IDataServicePausable.PauseGuardianSet(newGuardian, true);
        substreamsService.setPauseGuardian(newGuardian, true);

        assertTrue(substreamsService.pauseGuardians(newGuardian));
    }

    function test_Governance_SetPauseGuardian_Remove() public useGovernor {
        // users.pauseGuardian is already set to true in setUp
        vm.expectEmit(address(substreamsService));
        emit IDataServicePausable.PauseGuardianSet(users.pauseGuardian, false);
        substreamsService.setPauseGuardian(users.pauseGuardian, false);

        assertFalse(substreamsService.pauseGuardians(users.pauseGuardian));
    }

    function test_Governance_SetPauseGuardian_RevertWhen_NoChange() public useGovernor {
        // users.pauseGuardian is already set to true in setUp
        vm.expectRevert(
            abi.encodeWithSelector(
                IDataServicePausable.DataServicePausablePauseGuardianNoChange.selector,
                users.pauseGuardian,
                true
            )
        );
        substreamsService.setPauseGuardian(users.pauseGuardian, true);
    }

    function test_Governance_SetPauseGuardian_RevertWhen_NotGovernor() public useProvider {
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.provider));
        substreamsService.setPauseGuardian(users.pauseGuardian, true);
    }
}
