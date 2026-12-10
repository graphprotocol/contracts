// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { SubstreamsServiceTest } from "./SubstreamsService.t.sol";

contract SubstreamsServiceSlashTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Slash_RevertWhen_NotImplemented(
        uint256 tokens,
        uint256 tokensSlash
    ) public useProvider useRegisteredProvider(tokens) {
        tokensSlash = bound(tokensSlash, 1, tokens);
        resetPrank(users.governor);
        vm.expectRevert(abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceNotImplemented.selector));
        substreamsService.slash(users.provider, abi.encode(tokensSlash, 0));
    }
}
