// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { SubstreamsBaseTest } from "../SubstreamsBaseTest.t.sol";

abstract contract HorizonStakingSharedTest is SubstreamsBaseTest {
    /*
     * HELPERS
     */

    function _createProvision(
        address _provider,
        uint256 _tokens,
        uint32 _maxVerifierCut,
        uint64 _thawingPeriod
    ) internal {
        _stakeTo(_provider, _tokens);
        staking.provision(_provider, address(substreamsService), _tokens, _maxVerifierCut, _thawingPeriod);
    }

    function _addToProvision(address _provider, uint256 _tokens) internal {
        _stakeTo(_provider, _tokens);
        staking.addToProvision(_provider, address(substreamsService), _tokens);
    }

    function _setProvisionParameters(
        address _provider,
        address _verifier,
        uint32 _maxVerifierCut,
        uint64 _thawingPeriod
    ) internal {
        staking.setProvisionParameters(_provider, _verifier, _maxVerifierCut, _thawingPeriod);
    }

    function _stakeTo(address _provider, uint256 _tokens) internal {
        token.approve(address(staking), _tokens);
        staking.stakeTo(_provider, _tokens);
    }
}
