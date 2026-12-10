// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { Initializable } from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import { SubstreamsServiceTest } from "./SubstreamsService.t.sol";

contract SubstreamsServiceInitializeTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Initialize() public view {
        assertEq(substreamsService.owner(), users.governor);
        assertEq(substreamsService.dataServiceCut(), 0);
        assertEq(address(substreamsService.GRAPH_TALLY_COLLECTOR()), address(graphTallyCollector));

        (uint256 minTokens, uint256 maxTokens) = substreamsService.getProvisionTokensRange();
        assertEq(minTokens, MINIMUM_PROVISION_TOKENS);
        assertEq(maxTokens, MAXIMUM_PROVISION_TOKENS);

        assertEq(substreamsService.getDelegationRatio(), DELEGATION_RATIO);

        // Provisions must use exactly the configured thawing period
        (uint64 minThawingPeriod, uint64 maxThawingPeriod) = substreamsService.getThawingPeriodRange();
        assertEq(minThawingPeriod, THAWING_PERIOD);
        assertEq(maxThawingPeriod, THAWING_PERIOD);

        // There is no slashing, so the verifier cut keeps its default range
        (uint32 minVerifierCut, uint32 maxVerifierCut) = substreamsService.getVerifierCutRange();
        assertEq(minVerifierCut, 0);
        assertEq(maxVerifierCut, MAX_PPM);
    }

    function test_SubstreamsService_Initialize_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(abi.encodeWithSelector(Initializable.InvalidInitialization.selector));
        substreamsService.initialize(users.governor, MINIMUM_PROVISION_TOKENS, DELEGATION_RATIO, THAWING_PERIOD);
    }
}
