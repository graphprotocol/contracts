// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { IProvisionManager } from "@graphprotocol/interfaces/contracts/toolshed/internal/IProvisionManager.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";
import { OwnableUpgradeable } from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

contract SubstreamsServiceGovernanceProvisionParametersTest is SubstreamsServiceTest {
    /*
     * TESTS - setMinimumProvisionTokens
     */

    function test_Governance_SetMinimumProvisionTokens(uint256 minimumProvisionTokens) public useGovernor {
        vm.expectEmit(address(substreamsService));
        emit IProvisionManager.ProvisionTokensRangeSet(minimumProvisionTokens, type(uint256).max);
        substreamsService.setMinimumProvisionTokens(minimumProvisionTokens);

        (uint256 min, uint256 max) = substreamsService.getProvisionTokensRange();
        assertEq(min, minimumProvisionTokens);
        assertEq(max, type(uint256).max);
    }

    function test_Governance_SetMinimumProvisionTokens_RevertWhen_NotGovernor() public useProvider {
        uint256 minimumProvisionTokens = 1000 ether;
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.provider));
        substreamsService.setMinimumProvisionTokens(minimumProvisionTokens);
    }
}
