// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceFeesWithdrawTest is SubstreamsServiceTest {
    address internal recipient = makeAddr("recipient");

    /*
     * HELPERS
     */

    function _accumulateFees(uint256 _dataServiceCut, uint256 _tokensPayment) private returns (uint256) {
        resetPrank(users.governor);
        substreamsService.setDataServiceCut(_dataServiceCut);

        resetPrank(users.payer);
        _deposit(users.provider, _tokensPayment);
        _authorizeSigner();

        resetPrank(users.provider);
        // forge-lint: disable-next-line(unsafe-typecast)
        _collect(
            users.provider,
            _getQueryFeeEncodedData(users.provider, keccak256("session"), uint128(_tokensPayment), 0, "")
        );
        return token.balanceOf(address(substreamsService));
    }

    /*
     * TESTS
     */

    function test_SubstreamsService_Fees_Withdraw_ByGovernor(
        uint256 tokens,
        uint256 dataServiceCut,
        uint256 tokensPayment,
        uint256 tokensWithdraw
    ) public useProvider useRegisteredProvider(tokens) {
        dataServiceCut = bound(dataServiceCut, 1, MAX_PPM);
        tokensPayment = bound(tokensPayment, 1000 ether, MAX_TOKENS);
        uint256 fees = _accumulateFees(dataServiceCut, tokensPayment);
        tokensWithdraw = bound(tokensWithdraw, 0, fees);

        resetPrank(users.governor);
        _withdrawFees(recipient, tokensWithdraw);
    }

    function test_SubstreamsService_Fees_Withdraw_ByDataServiceOperator(
        uint256 tokens,
        uint256 dataServiceCut,
        uint256 tokensPayment
    ) public useProvider useRegisteredProvider(tokens) {
        dataServiceCut = bound(dataServiceCut, 1, MAX_PPM);
        tokensPayment = bound(tokensPayment, 1000 ether, MAX_TOKENS);
        uint256 fees = _accumulateFees(dataServiceCut, tokensPayment);

        resetPrank(users.dataServiceOperator);
        _withdrawFees(recipient, fees);
    }

    function test_SubstreamsService_Fees_Withdraw_RevertWhen_NotAuthorized() public useProvider {
        vm.expectRevert(
            abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceNotAuthorizedToWithdraw.selector, users.provider)
        );
        substreamsService.withdrawFees(recipient, 1 ether);
    }

    function test_SubstreamsService_Fees_Withdraw_RevertWhen_ZeroAddress() public useGovernor {
        vm.expectRevert(abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceInvalidZeroAddress.selector));
        substreamsService.withdrawFees(address(0), 1 ether);
    }

    function test_SubstreamsService_Fees_Withdraw_RevertWhen_InsufficientBalance(uint256 tokensWithdraw) public {
        mint(address(substreamsService), 1000 ether);
        tokensWithdraw = bound(tokensWithdraw, 1000 ether + 1, MAX_TOKENS);

        resetPrank(users.governor);
        vm.expectRevert();
        substreamsService.withdrawFees(recipient, tokensWithdraw);
    }
}
