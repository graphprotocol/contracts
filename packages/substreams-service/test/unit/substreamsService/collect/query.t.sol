// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { IGraphPayments } from "@graphprotocol/interfaces/contracts/horizon/IGraphPayments.sol";
import { ProvisionManager } from "@graphprotocol/horizon/contracts/data-service/utilities/ProvisionManager.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { PausableUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceCollectQueryTest is SubstreamsServiceTest {
    bytes32 internal constant COLLECTION_ID = keccak256("session");
    bytes16 internal constant CUSTOMER_ID = bytes16(keccak256("customer"));

    /*
     * HELPERS
     */

    function _fundPayer(address _provider, uint256 _tokens) private {
        (, address msgSender, ) = vm.readCallers();
        resetPrank(users.payer);
        _deposit(_provider, _tokens);
        _authorizeSigner();
        resetPrank(msgSender);
    }

    /*
     * TESTS
     */

    function test_SubstreamsService_Collect_QueryFees(
        uint256 tokens,
        uint256 tokensPayment
    ) public useProvider useRegisteredProvider(tokens) {
        tokensPayment = bound(tokensPayment, 1, MAX_TOKENS);
        _fundPayer(users.provider, tokensPayment);

        // forge-lint: disable-next-line(unsafe-typecast)
        uint128 tokensPayment128 = uint128(tokensPayment);
        bytes memory data = _getQueryFeeEncodedData(
            users.provider,
            COLLECTION_ID,
            tokensPayment128,
            0,
            _createCustomerIdMetadata(CUSTOMER_ID)
        );
        _collect(users.provider, data);
    }

    function test_SubstreamsService_Collect_QueryFees_WithPaymentsDestination(
        uint256 tokens,
        uint256 tokensPayment
    ) public useProvider useRegisteredProvider(tokens) usePaymentsDestination {
        tokensPayment = bound(tokensPayment, 1, MAX_TOKENS);
        _fundPayer(users.provider, tokensPayment);

        // forge-lint: disable-next-line(unsafe-typecast)
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, uint128(tokensPayment), 0, "");
        _collect(users.provider, data);
    }

    function test_SubstreamsService_Collect_QueryFees_WithDataServiceCut(
        uint256 tokens,
        uint256 tokensPayment,
        uint256 dataServiceCut
    ) public useProvider useRegisteredProvider(tokens) {
        tokensPayment = bound(tokensPayment, 1, MAX_TOKENS);
        dataServiceCut = bound(dataServiceCut, 1, MAX_PPM);
        _fundPayer(users.provider, tokensPayment);

        resetPrank(users.governor);
        substreamsService.setDataServiceCut(dataServiceCut);

        resetPrank(users.provider);
        // forge-lint: disable-next-line(unsafe-typecast)
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, uint128(tokensPayment), 0, "");
        _collect(users.provider, data);
    }

    function test_SubstreamsService_Collect_QueryFees_WithOperator(
        uint256 tokens,
        uint256 tokensPayment
    ) public useProvider useRegisteredProvider(tokens) {
        tokensPayment = bound(tokensPayment, 1, MAX_TOKENS);
        _fundPayer(users.provider, tokensPayment);
        staking.setOperator(address(substreamsService), users.operator, true);

        resetPrank(users.operator);
        // forge-lint: disable-next-line(unsafe-typecast)
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, uint128(tokensPayment), 0, "");
        _collect(users.provider, data);
    }

    function test_SubstreamsService_Collect_QueryFees_AfterServiceStopped(
        uint256 tokens,
        uint256 tokensPayment
    ) public useProvider useService(tokens) {
        tokensPayment = bound(tokensPayment, 1, MAX_TOKENS);
        _fundPayer(users.provider, tokensPayment);

        resetPrank(users.dataServiceOperator);
        _stopService(users.provider, _createServiceData(NETWORK));

        // Already signed vouchers can still be collected
        resetPrank(users.provider);
        // forge-lint: disable-next-line(unsafe-typecast)
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, uint128(tokensPayment), 0, "");
        _collect(users.provider, data);
    }

    function test_SubstreamsService_Collect_QueryFees_MultipleRavsSameCollection(
        uint256 tokens,
        uint8 numPayments
    ) public useProvider useRegisteredProvider(tokens) {
        numPayments = uint8(bound(numPayments, 2, 10));
        uint256 tokensPayment = 1000 ether;
        _fundPayer(users.provider, tokensPayment * numPayments);

        // Each RAV is the running total of the session; collecting pays the increase
        uint256 accTokensPayment = 0;
        for (uint256 i = 0; i < numPayments; i++) {
            accTokensPayment = accTokensPayment + tokensPayment;
            // forge-lint: disable-next-line(unsafe-typecast)
            bytes memory data = _getQueryFeeEncodedData(
                users.provider,
                COLLECTION_ID,
                uint128(accTokensPayment),
                0,
                ""
            );
            _collect(users.provider, data);
        }
    }

    function test_SubstreamsService_Collect_QueryFees_PartialCollect(
        uint256 tokens,
        uint256 tokensPayment
    ) public useProvider useRegisteredProvider(tokens) {
        tokensPayment = bound(tokensPayment, 2, MAX_TOKENS);
        _fundPayer(users.provider, tokensPayment);

        // Collect the RAV in two steps
        // forge-lint: disable-next-line(unsafe-typecast)
        uint128 tokensPayment128 = uint128(tokensPayment);
        uint256 tokensToCollect = tokensPayment / 2;
        _collect(
            users.provider,
            _getQueryFeeEncodedData(users.provider, COLLECTION_ID, tokensPayment128, tokensToCollect, "")
        );
        _collect(users.provider, _getQueryFeeEncodedData(users.provider, COLLECTION_ID, tokensPayment128, 0, ""));

        assertEq(
            graphTallyCollector.tokensCollected(address(substreamsService), COLLECTION_ID, users.provider, users.payer),
            tokensPayment
        );
    }

    function test_SubstreamsService_Collect_QueryFees_Multicall(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        _fundPayer(users.provider, 3000 ether);

        bytes[] memory calls = new bytes[](2);
        calls[0] = abi.encodeCall(
            substreamsService.collect,
            (
                users.provider,
                IGraphPayments.PaymentTypes.QueryFee,
                _getQueryFeeEncodedData(users.provider, keccak256("session1"), 1000 ether, 0, "")
            )
        );
        calls[1] = abi.encodeCall(
            substreamsService.collect,
            (
                users.provider,
                IGraphPayments.PaymentTypes.QueryFee,
                _getQueryFeeEncodedData(users.provider, keccak256("session2"), 2000 ether, 0, "")
            )
        );
        substreamsService.multicall(calls);

        // Each session has its own collection counter
        assertEq(
            graphTallyCollector.tokensCollected(
                address(substreamsService),
                keccak256("session1"),
                users.provider,
                users.payer
            ),
            1000 ether
        );
        assertEq(
            graphTallyCollector.tokensCollected(
                address(substreamsService),
                keccak256("session2"),
                users.provider,
                users.payer
            ),
            2000 ether
        );
    }

    function test_SubstreamsService_Collect_QueryFees_WithEmptyMetadata(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        _fundPayer(users.provider, 1000 ether);
        _collect(users.provider, _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, ""));
    }

    function test_SubstreamsService_Collect_RevertWhen_NotAuthorized(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, "");
        resetPrank(users.operator);
        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerNotAuthorized.selector,
                users.provider,
                users.operator
            )
        );
        substreamsService.collect(users.provider, IGraphPayments.PaymentTypes.QueryFee, data);
    }

    function test_SubstreamsService_Collect_RevertWhen_InvalidPaymentType(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, "");
        vm.expectRevert(
            abi.encodeWithSelector(
                ISubstreamsService.SubstreamsServiceInvalidPaymentType.selector,
                IGraphPayments.PaymentTypes.IndexingFee
            )
        );
        substreamsService.collect(users.provider, IGraphPayments.PaymentTypes.IndexingFee, data);
    }

    function test_SubstreamsService_Collect_RevertWhen_CollectingOtherProvidersFees(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        address newProvider = createUser("newProvider");
        resetPrank(newProvider);
        _createProvision(newProvider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        _register(newProvider, abi.encode("url", "geoHash", address(0)));

        // This RAV is for users.provider
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, "");
        vm.expectRevert(
            abi.encodeWithSelector(
                ISubstreamsService.SubstreamsServiceProviderMismatch.selector,
                users.provider,
                newProvider
            )
        );
        substreamsService.collect(newProvider, IGraphPayments.PaymentTypes.QueryFee, data);
    }

    function test_SubstreamsService_Collect_RevertWhen_NotRegistered(
        uint256 tokens
    ) public useProvider useProvision(tokens) {
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, "");
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceProviderNotRegistered.selector, users.provider)
        );
        substreamsService.collect(users.provider, IGraphPayments.PaymentTypes.QueryFee, data);
    }

    function test_SubstreamsService_Collect_RevertIf_InvalidMetadataVersion(
        uint256 tokens,
        uint8 version
    ) public useProvider useRegisteredProvider(tokens) {
        vm.assume(version != 1);
        _fundPayer(users.provider, 1000 ether);
        bytes memory metadata = abi.encode(version, CUSTOMER_ID);
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, metadata);

        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceInvalidMetadataVersion.selector, version)
        );
        substreamsService.collect(users.provider, IGraphPayments.PaymentTypes.QueryFee, data);
    }

    function test_SubstreamsService_Collect_RevertIf_MalformedMetadata(
        uint256 tokens,
        bytes memory metadata
    ) public useProvider useRegisteredProvider(tokens) {
        // Anything shorter than two ABI words can't decode as (uint8, bytes16)
        vm.assume(metadata.length > 0 && metadata.length < 64);
        _fundPayer(users.provider, 1000 ether);
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, metadata);

        vm.expectRevert();
        substreamsService.collect(users.provider, IGraphPayments.PaymentTypes.QueryFee, data);
    }

    function test_SubstreamsService_Collect_RevertWhen_Paused(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        bytes memory data = _getQueryFeeEncodedData(users.provider, COLLECTION_ID, 1000 ether, 0, "");

        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        resetPrank(users.provider);
        vm.expectRevert(abi.encodeWithSelector(PausableUpgradeable.EnforcedPause.selector));
        substreamsService.collect(users.provider, IGraphPayments.PaymentTypes.QueryFee, data);
    }
}
