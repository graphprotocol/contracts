// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { GNSHelpers } from "../shared/GNSHelpers.t.sol";
import { IL2GNSLike } from "../interfaces/IL2GNSLike.sol";

contract ZeroSignalUpgradeTest is GNSHelpers {
    // Arbitrum One values at block 525117980:
    // L2Curation 0x22d78fb4bc72e191C765807f8891B5e1785C8014, L2GNS 0xec9A7fb6CbC2E41926127929c2dcE6e9c5D33Bec
    uint32 internal constant CURATION_TAX_PERCENTAGE = 10_000;
    uint32 internal constant OWNER_TAX_PERCENTAGE = 0;
    uint256 internal constant MINIMUM_CURATION_DEPOSIT = 1;

    function _liveConfig() internal {
        vm.startPrank(governor);
        curation.setCurationTaxPercentage(CURATION_TAX_PERCENTAGE);
        gns.setOwnerTaxPercentage(OWNER_TAX_PERCENTAGE);
        curation.setMinimumCurationDeposit(MINIMUM_CURATION_DEPOSIT);
        grt.mint(me, 1000 ether);
        grt.mint(other, 1000 ether);
        vm.stopPrank();
        vm.prank(me);
        grt.approve(address(gns), type(uint256).max);
        vm.prank(other);
        grt.approve(address(curation), type(uint256).max);
    }

    function _strandableSetup() internal returns (uint256 subgraphId) {
        _liveConfig();

        subgraphId = _publishNewSubgraph(me, DEPLOYMENT_ID_0);
        vm.prank(me);
        gns.mintSignal(subgraphId, 1000 ether, 0);

        // 1 wei of signal on the target deployment, with its price pushed up by query fees
        vm.prank(other);
        curation.mint(DEPLOYMENT_ID_1, 2, 0);
        vm.prank(governor);
        grt.mint(address(curation), 2000 ether);
        vm.prank(subgraphService);
        curation.collect(DEPLOYMENT_ID_1, 2000 ether);
    }

    function test_PublishNewVersion_RevertWhen_UpgradeMintsNoSignal() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _strandableSetup();

        vm.expectRevert(bytes("GNS: Upgrade minted no signal"));
        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);
    }

    function test_PublishNewVersion_ToPreCuratedPoolWithSignal() public {
        vm.skip(_isPrePort());
        _liveConfig();

        uint256 subgraphId = _publishNewSubgraph(me, DEPLOYMENT_ID_0);
        vm.prank(me);
        gns.mintSignal(subgraphId, 1000 ether, 0);
        uint256 nSignal = _subgraph(subgraphId).nSignal;

        vm.prank(other);
        curation.mint(DEPLOYMENT_ID_1, 1000 ether, 0);

        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);

        assertGt(_subgraph(subgraphId).vSignal, 0);
        assertEq(_subgraph(subgraphId).nSignal, nSignal);
    }

    function _strand(uint256 subgraphId) internal {
        // `subgraphs` mapping is at slot 18, vSignal is the first field of the struct
        vm.store(address(gns), keccak256(abi.encode(subgraphId, uint256(18))), bytes32(0));
        assertEq(_subgraph(subgraphId).vSignal, 0);
    }

    function test_MintSignal_RevertWhen_SubgraphStranded() public {
        vm.skip(_isPrePort());
        _liveConfig();
        uint256 subgraphId = _publishNewSubgraph(me, DEPLOYMENT_ID_0);
        vm.prank(me);
        gns.mintSignal(subgraphId, 1000 ether, 0);
        _strand(subgraphId);

        vm.prank(governor);
        grt.mint(other, 100 ether);
        vm.startPrank(other);
        grt.approve(address(gns), type(uint256).max);
        vm.expectRevert(bytes("GNS: Subgraph has no version signal"));
        gns.mintSignal(subgraphId, 100 ether, 0);
        vm.stopPrank();
    }

    function test_TokensToNSignal_RevertWhen_SubgraphStranded() public {
        vm.skip(_isPrePort());
        _liveConfig();
        uint256 subgraphId = _publishNewSubgraph(me, DEPLOYMENT_ID_0);
        vm.prank(me);
        gns.mintSignal(subgraphId, 1000 ether, 0);
        _strand(subgraphId);

        vm.expectRevert(bytes("GNS: Subgraph has no version signal"));
        gns.tokensToNSignal(subgraphId, 100 ether);
    }

    function test_MintSignal_FirstDepositIsOneToOne() public {
        vm.skip(_isPrePort());
        _liveConfig();
        uint256 subgraphId = _publishNewSubgraph(me, DEPLOYMENT_ID_0);
        assertEq(_subgraph(subgraphId).vSignal, 0);
        assertEq(_subgraph(subgraphId).nSignal, 0);

        vm.prank(me);
        gns.mintSignal(subgraphId, 1000 ether, 0);

        assertGt(_subgraph(subgraphId).vSignal, 0);
        assertEq(gns.getCuratorSignal(subgraphId, me), _subgraph(subgraphId).vSignal);
    }

    function test_ReceiveCuratorBalance_RefundsWhen_SubgraphStranded() public {
        vm.skip(_isPrePort());
        uint256 l1SubgraphId = _l1SubgraphId();
        _transferMockSubgraphFromL1(l1SubgraphId, L1_CURATED_TOKENS);
        uint256 l2SubgraphId = gns.getAliasedL2SubgraphID(l1SubgraphId);
        _strand(l2SubgraphId);
        uint256 nSignalBefore = _subgraph(l2SubgraphId).nSignal;
        assertGt(nSignalBefore, 0);
        uint256 balanceBefore = grt.balanceOf(other);

        uint256 amount = 10 ether;
        vm.expectEmit(address(gns));
        emit IL2GNSLike.CuratorBalanceReturnedToBeneficiary(l1SubgraphId, other, amount);
        gatewayMock.deliver(
            address(gns),
            l1GNS,
            amount,
            _callhookData(RECEIVE_CURATOR_BALANCE_CODE, l1SubgraphId, other)
        );

        assertEq(grt.balanceOf(other), balanceBefore + amount);
        assertEq(_subgraph(l2SubgraphId).nSignal, nSignalBefore);
        assertEq(gns.getCuratorSignal(l2SubgraphId, other), 0);
    }
}
