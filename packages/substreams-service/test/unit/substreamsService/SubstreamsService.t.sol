// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { IDataService } from "@graphprotocol/interfaces/contracts/data-service/IDataService.sol";
import { IGraphPayments } from "@graphprotocol/interfaces/contracts/horizon/IGraphPayments.sol";
import { IHorizonStakingTypes } from "@graphprotocol/interfaces/contracts/horizon/internal/IHorizonStakingTypes.sol";
import { IGraphTallyCollector } from "@graphprotocol/interfaces/contracts/horizon/IGraphTallyCollector.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { PPMMath } from "@graphprotocol/horizon/contracts/libraries/PPMMath.sol";
import { MessageHashUtils } from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

import { SubstreamsServiceSharedTest } from "../shared/SubstreamsServiceShared.t.sol";

contract SubstreamsServiceTest is SubstreamsServiceSharedTest {
    using PPMMath for uint256;

    /*
     * VARIABLES
     */

    address signer;
    uint256 signerPrivateKey;

    struct CollectPaymentData {
        uint256 payerEscrowBalance;
        uint256 tokensCollected;
        uint256 dataServiceBalance;
        uint256 paymentsDestinationBalance;
        uint256 providerStake;
    }

    struct QueryFeeData {
        uint256 paymentCollected;
        uint256 tokensDataService;
        uint256 tokensProvider;
    }

    /*
     * MODIFIERS
     */

    modifier useGovernor() {
        vm.startPrank(users.governor);
        _;
        vm.stopPrank();
    }

    modifier useOperator() {
        resetPrank(users.provider);
        staking.setOperator(address(substreamsService), users.operator, true);
        resetPrank(users.operator);
        _;
        vm.stopPrank();
    }

    modifier useDataServiceOperator() {
        vm.startPrank(users.dataServiceOperator);
        _;
        vm.stopPrank();
    }

    modifier usePaymentsDestination() {
        _setPaymentsDestination(users.paymentsDestination);
        _;
    }

    /*
     * SET UP
     */

    function setUp() public virtual override {
        super.setUp();
        (signer, signerPrivateKey) = makeAddrAndKey("signer");
        vm.label({ account: signer, newLabel: "signer" });
    }

    /*
     * ACTIONS
     */

    function _setPaymentsDestination(address _paymentsDestination) internal {
        (, address provider, ) = vm.readCallers();

        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.PaymentsDestinationSet(provider, _paymentsDestination);

        // Set payments destination
        substreamsService.setPaymentsDestination(_paymentsDestination);

        // Check payments destination
        assertEq(substreamsService.paymentsDestination(provider), _paymentsDestination);
    }

    function _acceptProvision(address _provider, bytes memory _data) internal {
        IHorizonStakingTypes.Provision memory provision = staking.getProvision(_provider, address(substreamsService));
        uint32 maxVerifierCutPending = provision.maxVerifierCutPending;
        uint64 thawingPeriodPending = provision.thawingPeriodPending;

        vm.expectEmit(address(substreamsService));
        emit IDataService.ProvisionPendingParametersAccepted(_provider);

        // Accept provision
        substreamsService.acceptProvisionPendingParameters(_provider, _data);

        // Update provision after acceptance
        provision = staking.getProvision(_provider, address(substreamsService));

        // Check that max verifier cut and thawing period were updated
        assertEq(provision.maxVerifierCut, maxVerifierCutPending);
        assertEq(provision.thawingPeriod, thawingPeriodPending);
    }

    function _collect(address _provider, bytes memory _data) internal returns (uint256) {
        (IGraphTallyCollector.SignedRAV memory signedRav, uint256 tokensToCollect) = abi.decode(
            _data,
            (IGraphTallyCollector.SignedRAV, uint256)
        );
        CollectPaymentData memory collectPaymentDataBefore = _collectPaymentData(_provider, signedRav.rav);
        QueryFeeData memory queryFeeData = _queryFeeData(signedRav.rav, tokensToCollect, collectPaymentDataBefore);

        _expectQueryFeeEvents(_provider, signedRav.rav, queryFeeData);

        // Collect query fees
        uint256 tokensCollected = substreamsService.collect(_provider, IGraphPayments.PaymentTypes.QueryFee, _data);
        assertEq(tokensCollected, queryFeeData.paymentCollected);

        CollectPaymentData memory collectPaymentDataAfter = _collectPaymentData(_provider, signedRav.rav);
        _verifyQueryFeeCollection(_provider, queryFeeData, collectPaymentDataBefore, collectPaymentDataAfter);

        return tokensCollected;
    }

    function _withdrawFees(address _to, uint256 _tokens) internal {
        (, address caller, ) = vm.readCallers();
        uint256 dataServiceBalanceBefore = token.balanceOf(address(substreamsService));
        uint256 toBalanceBefore = token.balanceOf(_to);

        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.FeesWithdrawn(caller, _to, _tokens);

        // Withdraw fees
        substreamsService.withdrawFees(_to, _tokens);

        // Check balances
        assertEq(token.balanceOf(address(substreamsService)), dataServiceBalanceBefore - _tokens);
        assertEq(token.balanceOf(_to), toBalanceBefore + _tokens);
    }

    /*
     * HELPERS
     */

    function _authorizeSigner() internal {
        uint256 proofDeadline = block.timestamp + 1;
        bytes memory proof = _getSignerProof(proofDeadline, signerPrivateKey);
        graphTallyCollector.authorizeSigner(signer, proofDeadline, proof);
    }

    function _deposit(address _provider, uint256 _tokens) internal {
        token.approve(address(escrow), _tokens);
        escrow.deposit(address(graphTallyCollector), _provider, _tokens);
    }

    function _getQueryFeeEncodedData(
        address _provider,
        bytes32 _collectionId,
        uint128 _tokens,
        uint256 _tokensToCollect,
        bytes memory _metadata
    ) internal view returns (bytes memory) {
        IGraphTallyCollector.ReceiptAggregateVoucher memory rav = _getRav(_provider, _collectionId, _tokens, _metadata);
        bytes32 messageHash = graphTallyCollector.encodeRAV(rav);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);
        IGraphTallyCollector.SignedRAV memory signedRav = IGraphTallyCollector.SignedRAV(rav, signature);
        return abi.encode(signedRav, _tokensToCollect);
    }

    function _getRav(
        address _provider,
        bytes32 _collectionId,
        uint128 _tokens,
        bytes memory _metadata
    ) internal view returns (IGraphTallyCollector.ReceiptAggregateVoucher memory) {
        return
            IGraphTallyCollector.ReceiptAggregateVoucher({
                collectionId: _collectionId,
                payer: users.payer,
                serviceProvider: _provider,
                dataService: address(substreamsService),
                timestampNs: 0,
                valueAggregate: _tokens,
                metadata: _metadata
            });
    }

    function _createCustomerIdMetadata(bytes16 _customerId) internal pure returns (bytes memory) {
        return abi.encode(uint8(1), _customerId);
    }

    /*
     * PRIVATE FUNCTIONS
     */

    function _getSignerProof(uint256 _proofDeadline, uint256 _signer) private view returns (bytes memory) {
        (, address msgSender, ) = vm.readCallers();
        bytes32 messageHash = keccak256(
            abi.encodePacked(
                block.chainid,
                address(graphTallyCollector),
                "authorizeSignerProof",
                _proofDeadline,
                msgSender
            )
        );
        bytes32 proofToDigest = MessageHashUtils.toEthSignedMessageHash(messageHash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(_signer, proofToDigest);
        return abi.encodePacked(r, s, v);
    }

    function _collectPaymentData(
        address _provider,
        IGraphTallyCollector.ReceiptAggregateVoucher memory _rav
    ) private view returns (CollectPaymentData memory collectPaymentData) {
        collectPaymentData.payerEscrowBalance = escrow.getBalance(_rav.payer, address(graphTallyCollector), _provider);
        collectPaymentData.tokensCollected = graphTallyCollector.tokensCollected(
            address(substreamsService),
            _rav.collectionId,
            _provider,
            _rav.payer
        );
        collectPaymentData.dataServiceBalance = token.balanceOf(address(substreamsService));
        collectPaymentData.paymentsDestinationBalance = token.balanceOf(
            substreamsService.paymentsDestination(_provider)
        );
        collectPaymentData.providerStake = staking.getStake(_provider);
    }

    function _queryFeeData(
        IGraphTallyCollector.ReceiptAggregateVoucher memory _rav,
        uint256 _tokensToCollect,
        CollectPaymentData memory _before
    ) private view returns (QueryFeeData memory queryFeeData) {
        queryFeeData.paymentCollected = _tokensToCollect == 0
            ? _rav.valueAggregate - _before.tokensCollected
            : _tokensToCollect;
        uint256 tokensProtocol = queryFeeData.paymentCollected.mulPPMRoundUp(PROTOCOL_PAYMENT_CUT);
        queryFeeData.tokensDataService = (queryFeeData.paymentCollected - tokensProtocol).mulPPMRoundUp(
            substreamsService.dataServiceCut()
        );
        queryFeeData.tokensProvider = queryFeeData.paymentCollected - tokensProtocol - queryFeeData.tokensDataService;
    }

    function _expectQueryFeeEvents(
        address _provider,
        IGraphTallyCollector.ReceiptAggregateVoucher memory _rav,
        QueryFeeData memory _feeData
    ) private {
        (uint8 metadataVersion, bytes16 customerId) = _expectedMetadata(_rav.metadata);

        vm.expectEmit(address(substreamsService));
        emit IDataService.ServicePaymentCollected(
            _provider,
            IGraphPayments.PaymentTypes.QueryFee,
            _feeData.paymentCollected
        );
        vm.expectEmit(address(substreamsService));
        emit ISubstreamsService.QueryFeesCollected(
            _provider,
            _rav.payer,
            _rav.collectionId,
            _feeData.paymentCollected,
            _feeData.tokensDataService,
            metadataVersion,
            customerId
        );
    }

    function _verifyQueryFeeCollection(
        address _provider,
        QueryFeeData memory _feeData,
        CollectPaymentData memory _before,
        CollectPaymentData memory _after
    ) private view {
        assertEq(_after.payerEscrowBalance, _before.payerEscrowBalance - _feeData.paymentCollected);
        assertEq(_after.tokensCollected, _before.tokensCollected + _feeData.paymentCollected);
        assertEq(_after.dataServiceBalance, _before.dataServiceBalance + _feeData.tokensDataService);

        // Provider tokens are restaked when there is no payments destination
        if (substreamsService.paymentsDestination(_provider) == address(0)) {
            assertEq(_after.providerStake, _before.providerStake + _feeData.tokensProvider);
        } else {
            assertEq(_after.paymentsDestinationBalance, _before.paymentsDestinationBalance + _feeData.tokensProvider);
            assertEq(_after.providerStake, _before.providerStake);
        }
    }

    function _expectedMetadata(bytes memory _metadata) private pure returns (uint8 version, bytes16 customerId) {
        if (_metadata.length == 0) return (0, bytes16(0));
        return abi.decode(_metadata, (uint8, bytes16));
    }
}
