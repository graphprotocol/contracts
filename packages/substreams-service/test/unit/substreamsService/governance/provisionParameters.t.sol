// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { IProvisionManager } from "@graphprotocol/interfaces/contracts/toolshed/internal/IProvisionManager.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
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

    /*
     * TESTS - setDelegationRatio
     */

    function test_Governance_SetDelegationRatio(uint32 delegationRatio) public useGovernor {
        vm.expectEmit(address(substreamsService));
        emit IProvisionManager.DelegationRatioSet(delegationRatio);
        substreamsService.setDelegationRatio(delegationRatio);
        assertEq(substreamsService.getDelegationRatio(), delegationRatio);
    }

    function test_Governance_SetDelegationRatio_RevertWhen_NotGovernor() public useProvider {
        uint32 delegationRatio = 16;
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.provider));
        substreamsService.setDelegationRatio(delegationRatio);
    }

    /*
     * TESTS - setThawingPeriod
     */

    function test_Governance_SetThawingPeriod(uint64 thawingPeriod) public useGovernor {
        vm.assume(thawingPeriod > 0);
        vm.expectEmit(address(substreamsService));
        emit IProvisionManager.ThawingPeriodRangeSet(thawingPeriod, thawingPeriod);
        substreamsService.setThawingPeriod(thawingPeriod);

        (uint64 min, uint64 max) = substreamsService.getThawingPeriodRange();
        assertEq(min, thawingPeriod);
        assertEq(max, thawingPeriod);
    }

    function test_Governance_SetThawingPeriod_RevertWhen_ZeroValue() public useGovernor {
        vm.expectRevert(abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceInvalidZeroThawingPeriod.selector));
        substreamsService.setThawingPeriod(0);
    }

    function test_Governance_SetThawingPeriod_RevertWhen_NotGovernor() public useProvider {
        uint64 thawingPeriod = 7 days;
        vm.expectRevert(abi.encodeWithSelector(OwnableUpgradeable.OwnableUnauthorizedAccount.selector, users.provider));
        substreamsService.setThawingPeriod(thawingPeriod);
    }
}
