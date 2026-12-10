// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.27;

import { IGraphPayments } from "@graphprotocol/interfaces/contracts/horizon/IGraphPayments.sol";
import { IGraphTallyCollector } from "@graphprotocol/interfaces/contracts/horizon/IGraphTallyCollector.sol";
import { IDataService } from "@graphprotocol/interfaces/contracts/data-service/IDataService.sol";
import { ISubstreamsService } from "@graphprotocol/interfaces/contracts/substreams-service/ISubstreamsService.sol";

import { OwnableUpgradeable } from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import { MulticallUpgradeable } from "@openzeppelin/contracts-upgradeable/utils/MulticallUpgradeable.sol";
import { Initializable } from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { DataServicePausableUpgradeable } from "@graphprotocol/horizon/contracts/data-service/extensions/DataServicePausableUpgradeable.sol";
import { DataService } from "@graphprotocol/horizon/contracts/data-service/DataService.sol";
import { PPMMath } from "@graphprotocol/horizon/contracts/libraries/PPMMath.sol";
import { SubstreamsServiceV1Storage } from "./SubstreamsServiceStorage.sol";

/**
 * @title SubstreamsService contract
 * @author The Graph Foundation
 * @notice A data service for Substreams streaming, built on top of Graph Horizon.
 * @dev This is the phase 1 implementation of the phased rollout described in {ISubstreamsService}. Providers are
 * curated: the data service operator decides which provider serves which network by starting services. There is no
 * slashing, and query fees carry a data service cut that accumulates in this contract until it is withdrawn.
 *
 * @custom:security-contact Please email security+contracts@thegraph.com if you find any
 * bugs. We may have an active bug bounty program.
 */
contract SubstreamsService is
    Initializable,
    OwnableUpgradeable,
    MulticallUpgradeable,
    DataService,
    DataServicePausableUpgradeable,
    SubstreamsServiceV1Storage
{
    using SafeERC20 for IERC20;

    /// @notice The supported version of the service data
    uint8 public constant SERVICE_DATA_VERSION = 1;

    /// @notice The supported version of the RAV metadata
    uint8 public constant RAV_METADATA_VERSION = 1;

    /// @notice The GraphTallyCollector contract used to collect query fees
    IGraphTallyCollector public immutable GRAPH_TALLY_COLLECTOR;

    /**
     * @notice Checks that the caller is the data service operator
     */
    modifier onlyDataServiceOperator() {
        require(msg.sender == dataServiceOperator, SubstreamsServiceNotDataServiceOperator(msg.sender));
        _;
    }

    /**
     * @notice Constructor for the SubstreamsService contract
     * @dev DataService constructor sets a bunch of immutable variables
     * @param graphController The address of the Graph Controller contract
     * @param graphTallyCollector The address of the GraphTallyCollector contract
     */
    constructor(address graphController, address graphTallyCollector) DataService(graphController) {
        require(graphTallyCollector != address(0), SubstreamsServiceInvalidZeroAddress());
        GRAPH_TALLY_COLLECTOR = IGraphTallyCollector(graphTallyCollector);
        _disableInitializers();
    }

    /// @inheritdoc ISubstreamsService
    function initialize(
        address owner,
        uint256 minimumProvisionTokens,
        uint32 maximumDelegationRatio,
        uint64 thawingPeriod
    ) external override initializer {
        __Ownable_init(owner);
        __Multicall_init();
        __DataService_init();
        __DataServicePausable_init();

        _setProvisionTokensRange(minimumProvisionTokens, DEFAULT_MAX_PROVISION_TOKENS);
        _setDelegationRatio(maximumDelegationRatio);
        _setThawingPeriod(thawingPeriod);
    }

    /**
     * @notice Register a provider to the Substreams service
     * @dev Implements {IDataService.register}.
     *
     * Requirements:
     * - The caller must be authorized for the provider's provision
     * - The provision must be valid according to the Substreams service rules
     * - The URL and geo hash must not be empty
     * - The payments destination must not be the Substreams service
     *
     * Emits a {ServiceProviderRegistered} event
     *
     * @param serviceProvider The address of the provider
     * @param data Encoded registration data:
     *  - string `url`: The URL where the provider's payment gateway can be reached
     *  - string `geohash`: The geohash of the provider
     *  - address `paymentsDestination`: The address where the provider wants to receive payments.
     *    Use zero address for automatically restaking payments.
     */
    /// @inheritdoc IDataService
    function register(address serviceProvider, bytes calldata data) external override {
        _requireNotPaused();
        _requireAuthorizedForProvision(serviceProvider);
        _requireValidProvision(serviceProvider);

        (string memory url, string memory geohash, address paymentsDestination_) = abi.decode(
            data,
            (string, string, address)
        );
        require(bytes(url).length > 0, SubstreamsServiceEmptyUrl());
        require(bytes(geohash).length > 0, SubstreamsServiceEmptyGeohash());

        providers[serviceProvider] = Provider({ url: url, geoHash: geohash });
        _setPaymentsDestination(serviceProvider, paymentsDestination_);

        emit ServiceProviderRegistered(serviceProvider, data);
    }

    /// @inheritdoc IDataService
    function acceptProvisionPendingParameters(address serviceProvider, bytes calldata) external override {
        _requireNotPaused();
        _requireAuthorizedForProvision(serviceProvider);
        _acceptProvisionParameters(serviceProvider);
        emit ProvisionPendingParametersAccepted(serviceProvider);
    }

    /**
     * @notice Start serving a network
     * @dev Implements {IDataService.startService}. In phase 1 only the data service operator can start services.
     * Later phases are expected to let providers start their own services and commit stake to them.
     *
     * Requirements:
     * - The caller must be the data service operator
     * - The provider must be registered and have a valid provision
     * - The service must not be active
     *
     * Emits {ServiceStarted} and {NetworkServiceStarted} events
     *
     * @param serviceProvider The address of the provider
     * @param data Encoded service data: `abi.encode(uint8 version, bytes payload)`. Version 1's payload is
     * `abi.encode(string network)`, where `network` is a CAIP-2 network id.
     */
    /// @inheritdoc IDataService
    function startService(address serviceProvider, bytes calldata data) external override onlyDataServiceOperator {
        _requireNotPaused();
        _requireRegistered(serviceProvider);
        _requireValidProvision(serviceProvider);

        string memory network = _decodeServiceData(data);
        bytes32 networkKey = keccak256(bytes(network));
        require(!_services[serviceProvider][networkKey], SubstreamsServiceAlreadyStarted(serviceProvider, network));

        _services[serviceProvider][networkKey] = true;

        emit ServiceStarted(serviceProvider, data);
        emit NetworkServiceStarted(serviceProvider, networkKey, network);
    }

    /**
     * @notice Stop serving a network
     * @dev Implements {IDataService.stopService}. Works while paused, so services can always be removed.
     *
     * Requirements:
     * - The caller must be the data service operator, or authorized for the provider's provision
     * - The service must be active
     *
     * Emits {ServiceStopped} and {NetworkServiceStopped} events
     *
     * @param serviceProvider The address of the provider
     * @param data Encoded service data, same format as {startService}
     */
    /// @inheritdoc IDataService
    function stopService(address serviceProvider, bytes calldata data) external override {
        require(
            msg.sender == dataServiceOperator ||
                _graphStaking().isAuthorized(serviceProvider, address(this), msg.sender),
            SubstreamsServiceNotAuthorizedToStopService(serviceProvider, msg.sender)
        );

        string memory network = _decodeServiceData(data);
        bytes32 networkKey = keccak256(bytes(network));
        require(_services[serviceProvider][networkKey], SubstreamsServiceNotStarted(serviceProvider, network));

        delete _services[serviceProvider][networkKey];

        emit ServiceStopped(serviceProvider, data);
        emit NetworkServiceStopped(serviceProvider, networkKey, network);
    }

    /**
     * @notice Collect query fees for a provider
     * @dev Implements {IDataService.collect}.
     *
     * Requirements:
     * - The caller must be authorized for the provider's provision
     * - The provider must be registered and have a valid provision
     * - The payment type must be {IGraphPayments.PaymentTypes.QueryFee}
     * - The RAV's service provider must be the provider
     * - The RAV metadata must be empty or `abi.encode(uint8 version, bytes16 customerId)` with version 1
     *
     * Emits {ServicePaymentCollected} and {QueryFeesCollected} events
     *
     * @param serviceProvider The address of the provider
     * @param paymentType The payment type, must be query fees
     * @param data Encoded collect data: `abi.encode(IGraphTallyCollector.SignedRAV signedRav, uint256 tokensToCollect)`.
     * Use zero `tokensToCollect` to collect everything owed.
     * @return The amount of tokens collected
     */
    /// @inheritdoc IDataService
    function collect(
        address serviceProvider,
        IGraphPayments.PaymentTypes paymentType,
        bytes calldata data
    ) external override returns (uint256) {
        _requireNotPaused();
        _requireAuthorizedForProvision(serviceProvider);
        _requireRegistered(serviceProvider);
        _requireValidProvision(serviceProvider);

        require(paymentType == IGraphPayments.PaymentTypes.QueryFee, SubstreamsServiceInvalidPaymentType(paymentType));

        (IGraphTallyCollector.SignedRAV memory signedRav, uint256 tokensToCollect) = abi.decode(
            data,
            (IGraphTallyCollector.SignedRAV, uint256)
        );
        require(
            signedRav.rav.serviceProvider == serviceProvider,
            SubstreamsServiceProviderMismatch(signedRav.rav.serviceProvider, serviceProvider)
        );

        // Metadata - empty means the payer is the customer
        uint8 metadataVersion = 0;
        bytes16 customerId = bytes16(0);
        if (signedRav.rav.metadata.length > 0) {
            (metadataVersion, customerId) = abi.decode(signedRav.rav.metadata, (uint8, bytes16));
            require(metadataVersion == RAV_METADATA_VERSION, SubstreamsServiceInvalidMetadataVersion(metadataVersion));
        }

        (uint256 tokensCollected, uint256 tokensDataService) = _collectQueryFees(
            serviceProvider,
            signedRav,
            tokensToCollect
        );

        emit ServicePaymentCollected(serviceProvider, paymentType, tokensCollected);
        emit QueryFeesCollected(
            serviceProvider,
            signedRav.rav.payer,
            signedRav.rav.collectionId,
            tokensCollected,
            tokensDataService,
            metadataVersion,
            customerId
        );
        return tokensCollected;
    }

    /**
     * @notice Slashing is not supported
     * @dev Implements {IDataService.slash}. Always reverts in phase 1, which has no economic security.
     */
    /// @inheritdoc IDataService
    function slash(address, bytes calldata) external pure override {
        revert SubstreamsServiceNotImplemented();
    }

    /// @inheritdoc ISubstreamsService
    function setPaymentsDestination(address paymentsDestination_) external override {
        _setPaymentsDestination(msg.sender, paymentsDestination_);
    }

    /// @inheritdoc ISubstreamsService
    function withdrawFees(address to, uint256 tokens) external override {
        require(
            msg.sender == owner() || msg.sender == dataServiceOperator,
            SubstreamsServiceNotAuthorizedToWithdraw(msg.sender)
        );
        require(to != address(0), SubstreamsServiceInvalidZeroAddress());

        IERC20(address(_graphToken())).safeTransfer(to, tokens);
        emit FeesWithdrawn(msg.sender, to, tokens);
    }

    /// @inheritdoc ISubstreamsService
    // The zero address is allowed, it disables the role
    // forge-lint: disable-next-item(missing-zero-check)
    function setDataServiceOperator(address dataServiceOperator_) external override onlyOwner {
        dataServiceOperator = dataServiceOperator_;
        emit DataServiceOperatorSet(dataServiceOperator_);
    }

    /// @inheritdoc ISubstreamsService
    function setDataServiceCut(uint256 dataServiceCut_) external override onlyOwner {
        _setDataServiceCut(dataServiceCut_);
    }

    /// @inheritdoc ISubstreamsService
    function setPauseGuardian(address pauseGuardian, bool allowed) external override onlyOwner {
        _setPauseGuardian(pauseGuardian, allowed);
    }

    /// @inheritdoc ISubstreamsService
    function setMinimumProvisionTokens(uint256 minimumProvisionTokens) external override onlyOwner {
        _setProvisionTokensRange(minimumProvisionTokens, DEFAULT_MAX_PROVISION_TOKENS);
    }

    /// @inheritdoc ISubstreamsService
    function setDelegationRatio(uint32 delegationRatio) external override onlyOwner {
        _setDelegationRatio(delegationRatio);
    }

    /// @inheritdoc ISubstreamsService
    function setThawingPeriod(uint64 thawingPeriod) external override onlyOwner {
        _setThawingPeriod(thawingPeriod);
    }

    /**
     * @notice Sets the payments destination of a provider
     * @dev The destination can't be this contract, which would mix provider payments with the data service fees.
     * Emits a {PaymentsDestinationSet} event
     * @param _serviceProvider The address of the provider
     * @param _paymentsDestination The address where the provider's payments are sent
     */
    function _setPaymentsDestination(address _serviceProvider, address _paymentsDestination) private {
        require(
            _paymentsDestination != address(this),
            SubstreamsServiceInvalidPaymentsDestination(_paymentsDestination)
        );
        paymentsDestination[_serviceProvider] = _paymentsDestination;
        emit PaymentsDestinationSet(_serviceProvider, _paymentsDestination);
    }

    /**
     * @notice Sets the thawing period provisions must use
     * @dev The accepted range is just this value, as the Subgraph Service only accepts the dispute period.
     * Emits a {ThawingPeriodRangeSet} event
     * @param _thawingPeriod The thawing period, must not be zero
     */
    function _setThawingPeriod(uint64 _thawingPeriod) private {
        require(_thawingPeriod > 0, SubstreamsServiceInvalidZeroThawingPeriod());
        _setThawingPeriodRange(_thawingPeriod, _thawingPeriod);
    }

    /**
     * @notice Sets the data service cut
     * @dev Emits a {DataServiceCutSet} event
     * @param _dataServiceCut The data service cut, in PPM
     */
    function _setDataServiceCut(uint256 _dataServiceCut) private {
        require(PPMMath.isValidPPM(_dataServiceCut), SubstreamsServiceInvalidDataServiceCut(_dataServiceCut));
        dataServiceCut = _dataServiceCut;
        emit DataServiceCutSet(_dataServiceCut);
    }

    /**
     * @notice Collects query fees through the GraphTallyCollector
     * @dev The data service cut is paid to this contract, and the rest of the payment to the provider's
     * payments destination, or its stake if the destination is not set.
     * @param _serviceProvider The address of the provider
     * @param _signedRav The signed RAV
     * @param _tokensToCollect The amount of tokens to collect, zero to collect everything owed
     * @return tokensCollected The amount of tokens collected
     * @return tokensDataService The amount of tokens received by the data service
     */
    function _collectQueryFees(
        address _serviceProvider,
        IGraphTallyCollector.SignedRAV memory _signedRav,
        uint256 _tokensToCollect
    ) private returns (uint256 tokensCollected, uint256 tokensDataService) {
        uint256 balanceBefore = _graphToken().balanceOf(address(this));
        tokensCollected = GRAPH_TALLY_COLLECTOR.collect(
            IGraphPayments.PaymentTypes.QueryFee,
            abi.encode(_signedRav, dataServiceCut, paymentsDestination[_serviceProvider]),
            _tokensToCollect
        );
        tokensDataService = _graphToken().balanceOf(address(this)) - balanceBefore;
    }

    /**
     * @notice Requires a provider to be registered
     * @param _serviceProvider The address of the provider
     */
    function _requireRegistered(address _serviceProvider) private view {
        require(
            bytes(providers[_serviceProvider].url).length > 0,
            SubstreamsServiceProviderNotRegistered(_serviceProvider)
        );
    }

    /**
     * @notice Decodes the service data and returns the CAIP-2 network id
     * @param _data Encoded service data: `abi.encode(uint8 version, bytes payload)`
     * @return The CAIP-2 network id
     */
    function _decodeServiceData(bytes calldata _data) private pure returns (string memory) {
        (uint8 version, bytes memory payload) = abi.decode(_data, (uint8, bytes));
        require(version == SERVICE_DATA_VERSION, SubstreamsServiceInvalidServiceDataVersion(version));

        string memory network = abi.decode(payload, (string));
        require(bytes(network).length > 0, SubstreamsServiceEmptyNetwork());
        return network;
    }
}
