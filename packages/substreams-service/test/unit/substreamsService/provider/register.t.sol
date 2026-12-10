// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { ProvisionManager } from "@graphprotocol/horizon/contracts/data-service/utilities/ProvisionManager.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";
import { PausableUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import { SubstreamsServiceTest } from "../SubstreamsService.t.sol";

contract SubstreamsServiceProviderRegisterTest is SubstreamsServiceTest {
    /*
     * TESTS
     */

    function test_SubstreamsService_Provider_Register(uint256 tokens) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        bytes memory data = abi.encode("url", "geoHash", users.paymentsDestination);
        _register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_WithOperator(uint256 tokens) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        staking.setOperator(address(substreamsService), users.operator, true);

        resetPrank(users.operator);
        bytes memory data = abi.encode("url", "geoHash", users.paymentsDestination);
        _register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_MultipleTimes(
        uint256 tokens
    ) public useProvider useRegisteredProvider(tokens) {
        bytes memory data = abi.encode("url2", "geoHash2", users.paymentsDestination);
        _register(users.provider, data);

        (string memory url, string memory geoHash) = substreamsService.providers(users.provider);
        assertEq(url, "url2");
        assertEq(geoHash, "geoHash2");
    }

    function test_SubstreamsService_Provider_Register_RevertWhen_InvalidProvision() public useProvider {
        vm.expectRevert(
            abi.encodeWithSelector(ProvisionManager.ProvisionManagerProvisionNotFound.selector, users.provider)
        );
        bytes memory data = abi.encode("url", "geoHash", users.paymentsDestination);
        substreamsService.register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_RevertWhen_NotAuthorized() public {
        resetPrank(users.operator);
        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerNotAuthorized.selector,
                users.provider,
                users.operator
            )
        );
        bytes memory data = abi.encode("url", "geoHash", users.paymentsDestination);
        substreamsService.register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_RevertWhen_InvalidProvisionValues(
        uint256 tokens
    ) public useProvider {
        tokens = bound(tokens, 1, MINIMUM_PROVISION_TOKENS - 1);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);

        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerInvalidValue.selector,
                "tokens",
                tokens,
                MINIMUM_PROVISION_TOKENS,
                MAXIMUM_PROVISION_TOKENS
            )
        );
        substreamsService.register(users.provider, abi.encode("url", "geoHash", address(0)));
    }

    function test_SubstreamsService_Provider_Register_RevertWhen_InvalidThawingPeriod(
        uint256 tokens,
        uint64 thawingPeriod
    ) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        thawingPeriod = uint64(bound(thawingPeriod, 0, MAX_WAIT_PERIOD));
        vm.assume(thawingPeriod != THAWING_PERIOD);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, thawingPeriod);

        vm.expectRevert(
            abi.encodeWithSelector(
                ProvisionManager.ProvisionManagerInvalidValue.selector,
                "thawingPeriod",
                thawingPeriod,
                THAWING_PERIOD,
                THAWING_PERIOD
            )
        );
        substreamsService.register(users.provider, abi.encode("url", "geoHash", address(0)));
    }

    function test_SubstreamsService_Provider_Register_RevertIf_EmptyUrl(uint256 tokens) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        bytes memory data = abi.encode("", "geoHash", users.paymentsDestination);
        vm.expectRevert(abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceEmptyUrl.selector));
        substreamsService.register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_RevertIf_EmptyGeohash(uint256 tokens) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        bytes memory data = abi.encode("url", "", users.paymentsDestination);
        vm.expectRevert(abi.encodeWithSelector(ISubstreamsService.SubstreamsServiceEmptyGeohash.selector));
        substreamsService.register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_RevertIf_PaymentsDestinationIsSubstreamsService(
        uint256 tokens
    ) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);
        bytes memory data = abi.encode("url", "geoHash", address(substreamsService));
        vm.expectRevert(
            abi.encodeWithSelector(
                ISubstreamsService.SubstreamsServiceInvalidPaymentsDestination.selector,
                address(substreamsService)
            )
        );
        substreamsService.register(users.provider, data);
    }

    function test_SubstreamsService_Provider_Register_RevertWhen_Paused(uint256 tokens) public useProvider {
        tokens = bound(tokens, MINIMUM_PROVISION_TOKENS, MAX_TOKENS);
        _createProvision(users.provider, tokens, MAX_VERIFIER_CUT, THAWING_PERIOD);

        resetPrank(users.pauseGuardian);
        substreamsService.pause();

        resetPrank(users.provider);
        vm.expectRevert(abi.encodeWithSelector(PausableUpgradeable.EnforcedPause.selector));
        substreamsService.register(users.provider, abi.encode("url", "geoHash", address(0)));
    }
}
