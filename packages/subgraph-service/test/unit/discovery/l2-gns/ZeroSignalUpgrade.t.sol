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

    // Prices DEPLOYMENT_ID_1 so the upgrade of the subgraph mints signalOut = signalPool * tokensNet / poolTokens
    // where poolTokens = signalPool * tokensNet * num / den. Returns the net tokens the upgrade would deposit.
    function _inflateTarget(uint256 subgraphId, uint256 num, uint256 den) internal returns (uint256 tokensNet) {
        vm.prank(other);
        curation.mint(DEPLOYMENT_ID_1, 2, 0);

        uint256 tokens = curation.signalToTokens(DEPLOYMENT_ID_0, _subgraph(subgraphId).vSignal);
        (, uint256 tax) = curation.tokensToSignal(DEPLOYMENT_ID_1, tokens);
        tokensNet = tokens - tax;

        uint256 signalPool = curation.getCurationPoolSignal(DEPLOYMENT_ID_1);
        uint256 target = (signalPool * tokensNet * num) / den;
        uint256 poolTokens = curation.getCurationPoolTokens(DEPLOYMENT_ID_1);
        assertGt(target, poolTokens);
        vm.prank(governor);
        grt.mint(address(curation), target - poolTokens);
        vm.prank(subgraphService);
        curation.collect(DEPLOYMENT_ID_1, target - poolTokens);
    }

    // Gives DEPLOYMENT_ID_1 a pool signal of 1 (2 wei less the curation tax) and a price of p token wei per wei of signal
    function _priceTarget(uint256 p) internal {
        vm.prank(other);
        curation.mint(DEPLOYMENT_ID_1, 2, 0);

        uint256 signalPool = curation.getCurationPoolSignal(DEPLOYMENT_ID_1);
        assertEq(signalPool, 1);
        uint256 target = signalPool * p;
        uint256 poolTokens = curation.getCurationPoolTokens(DEPLOYMENT_ID_1);
        assertGt(target, poolTokens);
        vm.prank(governor);
        grt.mint(address(curation), target - poolTokens);
        vm.prank(subgraphService);
        curation.collect(DEPLOYMENT_ID_1, target - poolTokens);
    }

    function _roundingSetup(uint256 amount) internal returns (uint256 subgraphId) {
        _liveConfig();
        subgraphId = _publishNewSubgraph(me, DEPLOYMENT_ID_0);
        vm.prank(me);
        gns.mintSignal(subgraphId, amount, 0);
    }

    function _assertPriceUnderCap() internal view {
        assertLe(
            curation.getCurationPoolTokens(DEPLOYMENT_ID_1),
            curation.getCurationPoolSignal(DEPLOYMENT_ID_1) * gns.MAX_UPGRADE_SIGNAL_PRICE()
        );
    }

    function test_PublishNewVersion_RevertWhen_UpgradeSignalPriceTooHigh() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1000 ether);
        uint256 tokensNet = _inflateTarget(subgraphId, 3, 4);
        assertEq(curation.tokensToSignalNoTax(DEPLOYMENT_ID_1, tokensNet), 1);

        vm.expectRevert(bytes("GNS: Upgrade signal price too high"));
        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);
    }

    function test_PublishNewVersion_RevertWhen_UpgradeSignalPriceTooHigh_EvenWithSignalOutMin() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1000 ether);
        uint256 tokensNet = _inflateTarget(subgraphId, 3, 4);
        assertEq(curation.tokensToSignalNoTax(DEPLOYMENT_ID_1, tokensNet), 1);

        vm.expectRevert(bytes("GNS: Upgrade signal price too high"));
        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 1);
    }

    function test_PublishNewVersion_RevertWhen_UpgradeRoundingTooHigh() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1e9);
        uint256 tokensNet = _inflateTarget(subgraphId, 3, 4);
        assertEq(curation.tokensToSignalNoTax(DEPLOYMENT_ID_1, tokensNet), 1);
        _assertPriceUnderCap();

        vm.expectRevert(bytes("GNS: Upgrade rounding error too high"));
        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);
    }

    // With a pool signal of 1 and pool tokens T/r, the upgrade mints s = floor(r) signal and the token loss is
    // T * (1 - s/r) / (1 + s). The expected loss in PPM is computed from curation views before upgrading.
    function _expectedLossPpm(uint256 tokensNet) internal view returns (uint256) {
        uint256 tokensAfter = curation.tokensToSignalToTokensNoTax(DEPLOYMENT_ID_1, tokensNet);
        return ((tokensNet - tokensAfter) * 1_000_000) / tokensNet;
    }

    function test_PublishNewVersion_RoundingJustUnderBound() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1e10);
        uint256 nSignal = _subgraph(subgraphId).nSignal;
        // T/P = 31.96: mints 31 signal, loses ~938 PPM
        uint256 tokensNet = _inflateTarget(subgraphId, 25, 799);
        assertEq(curation.tokensToSignalNoTax(DEPLOYMENT_ID_1, tokensNet), 31);
        uint256 lossPpm = _expectedLossPpm(tokensNet);
        assertGt(lossPpm, 900);
        assertLe(lossPpm, 1000);
        _assertPriceUnderCap();

        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);

        assertGt(_subgraph(subgraphId).vSignal, 0);
        assertEq(_subgraph(subgraphId).nSignal, nSignal);
    }

    function test_PublishNewVersion_RevertWhen_RoundingJustOverBound() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1e10);
        // T/P = 30.99: mints 30 signal, loses ~1031 PPM
        uint256 tokensNet = _inflateTarget(subgraphId, 100, 3099);
        assertEq(curation.tokensToSignalNoTax(DEPLOYMENT_ID_1, tokensNet), 30);
        uint256 lossPpm = _expectedLossPpm(tokensNet);
        assertGt(lossPpm, 1000);
        assertLt(lossPpm, 1100);
        _assertPriceUnderCap();

        vm.expectRevert(bytes("GNS: Upgrade rounding error too high"));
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

    function test_MaxUpgradeSignalPrice() public {
        vm.skip(_isPrePort());
        assertEq(gns.MAX_UPGRADE_SIGNAL_PRICE(), 1e9);
    }

    function test_PublishNewVersion_PriceJustUnderCap() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1000 ether);
        uint256 nSignal = _subgraph(subgraphId).nSignal;
        uint256 cap = gns.MAX_UPGRADE_SIGNAL_PRICE();
        _priceTarget((cap * 999) / 1000);

        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);

        uint256 vSignal = _subgraph(subgraphId).vSignal;
        assertGt(vSignal, 0);
        assertEq(_subgraph(subgraphId).nSignal, nSignal);
        assertLe(curation.signalToTokens(DEPLOYMENT_ID_1, vSignal), vSignal * cap);
    }

    function test_PublishNewVersion_RevertWhen_PriceJustOverCap() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1000 ether);
        _priceTarget((gns.MAX_UPGRADE_SIGNAL_PRICE() * 1001) / 1000);

        vm.expectRevert(bytes("GNS: Upgrade signal price too high"));
        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);
    }

    function test_PublishNewVersion_ToFreshPool() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1000 ether);

        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);

        assertGt(_subgraph(subgraphId).vSignal, 0);
        assertEq(_subgraph(subgraphId).vSignal, curation.getCurationPoolSignal(DEPLOYMENT_ID_1));
    }

    function test_PublishNewVersion_SmallCuratorCanExitAfterUpgrade() public {
        vm.skip(_isPrePort());
        uint256 subgraphId = _roundingSetup(1000 ether);
        address bob = makeAddr("bob");
        vm.prank(governor);
        grt.mint(bob, 1 ether);
        vm.startPrank(bob);
        grt.approve(address(gns), type(uint256).max);
        gns.mintSignal(subgraphId, 1 ether, 0);
        vm.stopPrank();
        uint256 cap = gns.MAX_UPGRADE_SIGNAL_PRICE();
        _priceTarget((cap * 999) / 1000);

        vm.prank(me);
        gns.publishNewVersion(subgraphId, DEPLOYMENT_ID_1, _versionMetadata(DEPLOYMENT_ID_1), 0);

        uint256 bobN = gns.getCuratorSignal(subgraphId, bob);
        uint256 vSignal = _subgraph(subgraphId).vSignal;
        uint256 expected = (curation.signalToTokens(DEPLOYMENT_ID_1, vSignal) * bobN) / _subgraph(subgraphId).nSignal;
        uint256 balanceBefore = grt.balanceOf(bob);
        vm.prank(bob);
        gns.burnSignal(subgraphId, bobN, 0);

        uint256 received = grt.balanceOf(bob) - balanceBefore;
        assertLe(received, expected);
        assertGe(received, expected - cap);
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
