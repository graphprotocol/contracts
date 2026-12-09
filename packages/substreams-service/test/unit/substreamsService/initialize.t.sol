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

        // There is no slashing, so the provision parameters keep their default ranges
        (uint64 minThawingPeriod, uint64 maxThawingPeriod) = substreamsService.getThawingPeriodRange();
        assertEq(minThawingPeriod, 0);
        assertEq(maxThawingPeriod, type(uint64).max);

        (uint32 minVerifierCut, uint32 maxVerifierCut) = substreamsService.getVerifierCutRange();
        assertEq(minVerifierCut, 0);
        assertEq(maxVerifierCut, MAX_PPM);
    }

    function test_SubstreamsService_Initialize_RevertWhen_AlreadyInitialized() public {
        vm.expectRevert(abi.encodeWithSelector(Initializable.InvalidInitialization.selector));
        substreamsService.initialize(users.governor, MINIMUM_PROVISION_TOKENS);
    }
}
