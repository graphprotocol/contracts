// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { PausableUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import { IDataServicePausable } from "@graphprotocol/interfaces/contracts/data-service/IDataServicePausable.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceGovernancePauseTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_Governance_Pause() public {
        resetPrank(users.pauseGuardian);

        vm.expectEmit(address(substreamsService));
        emit PausableUpgradeable.Paused(users.pauseGuardian);
        substreamsService.pause();

        assertTrue(substreamsService.paused());
    }

    function test_Governance_Unpause() public {
        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        vm.expectEmit(address(substreamsService));
        emit PausableUpgradeable.Unpaused(users.pauseGuardian);
        substreamsService.unpause();

        assertFalse(substreamsService.paused());
    }

    function test_Governance_Pause_RevertWhen_NotPauseGuardian() public useProvider {
        vm.expectRevert(
            abi.encodeWithSelector(IDataServicePausable.DataServicePausableNotPauseGuardian.selector, users.provider)
        );
        substreamsService.pause();
    }

    function test_Governance_Unpause_RevertWhen_NotPauseGuardian() public {
        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        resetPrank(users.provider);
        vm.expectRevert(
            abi.encodeWithSelector(IDataServicePausable.DataServicePausableNotPauseGuardian.selector, users.provider)
        );
        substreamsService.unpause();
    }

    function test_Governance_Pause_RevertWhen_AlreadyPaused() public {
        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        vm.expectRevert(abi.encodeWithSelector(PausableUpgradeable.EnforcedPause.selector));
        substreamsService.pause();
    }

    function test_Governance_Unpause_RevertWhen_NotPaused() public {
        resetPrank(users.pauseGuardian);

        vm.expectRevert(abi.encodeWithSelector(PausableUpgradeable.ExpectedPause.selector));
        substreamsService.unpause();
    }
}
