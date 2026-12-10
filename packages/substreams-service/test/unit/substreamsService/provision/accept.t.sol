// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ProvisionManager } from "@graphprotocol/horizon/contracts/data-service/utilities/ProvisionManager.sol";
import { PausableUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceProvisionAcceptTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Provision_Accept(
        uint256 tokens,
        uint32 newVerifierCut,
        uint64 newThawingPeriod
    ) public useProvider useRegisteredProvider(tokens) {
        newVerifierCut = uint32(bound(newVerifierCut, 0, MAX_PPM));
        newThawingPeriod = uint64(bound(newThawingPeriod, 1, MAX_WAIT_PERIOD));

        // Set the thawing period to the new value
        resetPrank(users.governor);
        substreamsService.setThawingPeriod(newThawingPeriod);

        // Update parameters with new values
        resetPrank(users.provider);
        _setProvisionParameters(users.provider, address(substreamsService), newVerifierCut, newThawingPeriod);

        // Accept provision and check parameters
        _acceptProvision(users.provider, "");
    }

    function test_SubstreamsService_Provision_Accept_When_NotRegistered(
        uint256 tokens,
        uint32 newVerifierCut,
        uint64 newThawingPeriod
    ) public useProvider useProvision(tokens) {
        newVerifierCut = uint32(bound(newVerifierCut, 0, MAX_PPM));
        newThawingPeriod = uint64(bound(newThawingPeriod, 1, MAX_WAIT_PERIOD));

        // Set the thawing period to the new value
        resetPrank(users.governor);
        substreamsService.setThawingPeriod(newThawingPeriod);

        // Update parameters with new values
        resetPrank(users.provider);
        _setProvisionParameters(users.provider, address(substreamsService), newVerifierCut, newThawingPeriod);

        // Accept provision and check parameters
        _acceptProvision(users.provider, "");
    }

    function test_SubstreamsService_Provision_Accept_RevertWhen_NotAuthorized() public {
        resetPrank(users.operator);
        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerNotAuthorized.selector,
                users.provider,
                users.operator
            )
        );
        substreamsService.acceptProvisionPendingParameters(users.provider, "");
    }

    function test_SubstreamsService_Provision_Accept_RevertIf_InvalidThawingPeriod(
        uint256 tokens,
        uint64 newThawingPeriod
    ) public useProvider useRegisteredProvider(tokens) {
        newThawingPeriod = uint64(bound(newThawingPeriod, 0, MAX_WAIT_PERIOD));
        vm.assume(newThawingPeriod != THAWING_PERIOD);

        // Update parameters with new values
        _setProvisionParameters(users.provider, address(substreamsService), MAX_VERIFIER_CUT, newThawingPeriod);

        // Should revert since newThawingPeriod is invalid
        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerInvalidValue.selector,
                "thawingPeriod",
                newThawingPeriod,
                THAWING_PERIOD,
                THAWING_PERIOD
            )
        );
        substreamsService.acceptProvisionPendingParameters(users.provider, "");
    }

    function test_SubstreamsService_Provision_Accept_RevertWhen_Paused(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        resetPrank(users.provider);
        vm.expectRevert(abi.encodeWithSelector(PausableUpgradeable.EnforcedPause.selector));
        substreamsService.acceptProvisionPendingParameters(users.provider, "");
    }
}
