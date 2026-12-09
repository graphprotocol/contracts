// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";
import { OwnableUpgradeable } from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract SubstreamsServiceGovernanceDataServiceCutTest is SubstreamsServiceTest {
    /*
     * ACTIONS
     */

    function _setDataServiceCut(uint256 _dataServiceCut) internal {
        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.DataServiceCutSet(_dataServiceCut);
        substreamsService.setDataServiceCut(_dataServiceCut);
        assertEq(substreamsService.dataServiceCut(), _dataServiceCut);
    }

    /*
     * TESTS
     */

    function test_Governance_SetDataServiceCut(uint256 dataServiceCut) public useGovernor {
        dataServiceCut = bound(dataServiceCut, 0, MAX_PPM);
        _setDataServiceCut(dataServiceCut);
    }

    function test_Governance_SetDataServiceCut_RevertWhen_InvalidPPM(uint256 dataServiceCut) public useGovernor {
        dataServiceCut = bound(dataServiceCut, MAX_PPM + 1, type(uint256).max);
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceInvalidDataServiceCut.selector, dataServiceCut)
        );
        substreamsService.setDataServiceCut(dataServiceCut);
    }

    function test_Governance_SetDataServiceCut_RevertWhen_NotGovernor() public useProvider {
        uint256 dataServiceCut = 10000;
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.provider));
        substreamsService.setDataServiceCut(dataServiceCut);
    }
}
