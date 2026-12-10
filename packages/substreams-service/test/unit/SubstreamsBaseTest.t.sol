// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { Controller } from "@graphprotocol/contracts/contracts/governance/Controller.sol";
import { GraphPayments } from "@graphprotocol/horizon/contracts/payments/GraphPayments.sol";
import { GraphProxy } from "@graphprotocol/contracts/contracts/upgrades/GraphProxy.sol";
import { GraphProxyAdmin } from "@graphprotocol/contracts/contracts/upgrades/GraphProxyAdmin.sol";
import { HorizonStaking } from "@graphprotocol/horizon/contracts/staking/HorizonStaking.sol";
import { IHorizonStaking } from "@graphprotocol/interfaces/contracts/horizon/IHorizonStaking.sol";
import { IPaymentsEscrow } from "@graphprotocol/interfaces/contracts/horizon/IPaymentsEscrow.sol";
import { GraphTallyCollector } from "@graphprotocol/horizon/contracts/payments/collectors/GraphTallyCollector.sol";
import { PaymentsEscrow } from "@graphprotocol/horizon/contracts/payments/PaymentsEscrow.sol";
import { MockGRTToken } from "@graphprotocol/horizon/contracts/mocks/MockGRTToken.sol";
import { UnsafeUpgrades } from "@openzeppelin/foundry-upgrades/src/Upgrades.sol";

import { Constants } from "./utils/Constants.sol";
import { SubstreamsService } from "../../contracts/SubstreamsService.sol";
import { Users } from "./utils/Users.sol";
import { Utils } from "./utils/Utils.sol";

abstract contract SubstreamsBaseTest is Utils, Constants {
    /*
     * VARIABLES
     */

    /* Contracts */

    GraphProxyAdmin proxyAdmin;
    Controller controller;
    SubstreamsService substreamsService;
    IHorizonStaking staking;
    GraphPayments graphPayments;
    IPaymentsEscrow escrow;
    GraphTallyCollector graphTallyCollector;

    HorizonStaking private stakingBase;

    MockGRTToken token;

    /* Users */

    Users internal users;

    /*
     * SET UP
     */

    function setUp() public virtual {
        token = new MockGRTToken();

        // Setup Users
        users = Users({
            governor: createUser("governor"),
            deployer: createUser("deployer"),
            provider: createUser("provider"),
            operator: createUser("operator"),
            payer: createUser("payer"),
            dataServiceOperator: createUser("dataServiceOperator"),
            paymentsDestination: createUser("paymentsDestination"),
            pauseGuardian: createUser("pauseGuardian")
        });

        deployProtocolContracts();
        setupProtocol();
        unpauseProtocol();
        vm.stopPrank();
    }

    function deployProtocolContracts() private {
        resetPrank(users.governor);
        proxyAdmin = new GraphProxyAdmin();
        controller = new Controller();

        resetPrank(users.deployer);
        GraphProxy stakingProxy = new GraphProxy(address(0), address(proxyAdmin));

        // GraphPayments predict address
        bytes32 saltGraphPayments = keccak256("GraphPaymentsSalt");
        bytes32 paymentsHash = keccak256(
            bytes.concat(
                vm.getCode("GraphPayments.sol:GraphPayments"),
                abi.encode(address(controller), PROTOCOL_PAYMENT_CUT)
            )
        );
        address predictedGraphPaymentsAddress = vm.computeCreate2Address(
            saltGraphPayments,
            paymentsHash,
            users.deployer
        );

        // GraphEscrow predict address
        bytes32 saltEscrow = keccak256("GraphEscrowSalt");
        bytes32 escrowHash = keccak256(
            bytes.concat(
                vm.getCode("PaymentsEscrow.sol:PaymentsEscrow"),
                abi.encode(address(controller), WITHDRAW_ESCROW_THAWING_PERIOD)
            )
        );
        address predictedEscrowAddress = vm.computeCreate2Address(saltEscrow, escrowHash, users.deployer);

        resetPrank(users.governor);
        controller.setContractProxy(keccak256("GraphToken"), address(token));
        controller.setContractProxy(keccak256("Staking"), address(stakingProxy));
        controller.setContractProxy(keccak256("GraphPayments"), predictedGraphPaymentsAddress);
        controller.setContractProxy(keccak256("PaymentsEscrow"), predictedEscrowAddress);
        controller.setContractProxy(keccak256("EpochManager"), makeAddr("EpochManager"));
        controller.setContractProxy(keccak256("RewardsManager"), makeAddr("RewardsManager"));
        controller.setContractProxy(keccak256("GraphTokenGateway"), makeAddr("GraphTokenGateway"));
        controller.setContractProxy(keccak256("GraphProxyAdmin"), makeAddr("GraphProxyAdmin"));

        resetPrank(users.deployer);
        graphTallyCollector = new GraphTallyCollector(
            "GraphTallyCollector",
            "1",
            address(controller),
            REVOKE_SIGNER_THAWING_PERIOD
        );

        address substreamsServiceImplementation = address(
            new SubstreamsService(address(controller), address(graphTallyCollector))
        );
        address substreamsServiceProxy = UnsafeUpgrades.deployTransparentProxy(
            substreamsServiceImplementation,
            users.governor,
            abi.encodeCall(SubstreamsService.initialize, (users.deployer, MINIMUM_PROVISION_TOKENS, DELEGATION_RATIO, THAWING_PERIOD))
        );
        substreamsService = SubstreamsService(substreamsServiceProxy);

        // The subgraph data service address is only used for legacy allocations, which this suite doesn't use
        stakingBase = new HorizonStaking(address(controller), makeAddr("SubgraphService"));

        graphPayments = new GraphPayments{ salt: saltGraphPayments }(address(controller), PROTOCOL_PAYMENT_CUT);
        escrow = new PaymentsEscrow{ salt: saltEscrow }(address(controller), WITHDRAW_ESCROW_THAWING_PERIOD);

        resetPrank(users.governor);
        proxyAdmin.upgrade(stakingProxy, address(stakingBase));
        proxyAdmin.acceptProxy(stakingBase, stakingProxy);
        staking = IHorizonStaking(address(stakingProxy));
    }

    function setupProtocol() private {
        resetPrank(users.deployer);
        substreamsService.transferOwnership(users.governor);
        resetPrank(users.governor);
        staking.setMaxThawingPeriod(MAX_WAIT_PERIOD);
        substreamsService.setDataServiceOperator(users.dataServiceOperator);
        substreamsService.setPauseGuardian(users.pauseGuardian, true);
    }

    function unpauseProtocol() private {
        resetPrank(users.governor);
        controller.setPaused(false);
    }

    function createUser(string memory name) internal returns (address) {
        address user = makeAddr(name);
        vm.deal({ account: user, newBalance: 100 ether });
        deal({ token: address(token), to: user, give: 10_000_000_000 ether });
        vm.label({ account: user, newLabel: name });
        return user;
    }

    function mint(address _address, uint256 amount) internal {
        deal({ token: address(token), to: _address, give: amount });
    }
}
