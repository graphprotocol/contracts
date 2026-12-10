// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.22;

import { IDataService } from "../data-service/IDataService.sol";
import { IGraphPayments } from "../horizon/IGraphPayments.sol";

/**
 * @title Interface for the {SubstreamsService} contract
 * @author The Graph Foundation
 * @dev This interface extends {IDataService}.
 * @notice The Substreams Service is a data service built on top of Graph Horizon that supports the use case of
 * Substreams streaming. Providers register with the data service and collect query fees for the data they
 * stream, paid through GraphTally receipt aggregate vouchers (RAVs).
 *
 * The data service is designed to be rolled out in phases:
 * - Phase 1 (this version): providers are curated. Only the data service operator can start services, either the
 *   data service operator or the provider can stop them, and there is no slashing or other economic security.
 * - Later phases: providers start their own services, and starting a service is expected to also commit stake to
 *   it, as allocations do in the Subgraph Service. That stake would back the services with slashing. The service
 *   data and the RAV metadata are versioned so that these phases can extend them, and services started in phase 1
 *   are expected to be stopped when the change happens so providers restart them under the new rules.
 *
 * @custom:security-contact Please email security+contracts@thegraph.com if you find any
 * bugs. We may have an active bug bounty program.
 */
interface ISubstreamsService is IDataService {
    /**
     * @notice Provider details
     * @param url The URL where the provider's payment gateway can be reached
     * @param geoHash The provider's geo location, expressed as a geo hash
     */
    struct Provider {
        string url;
        string geoHash;
    }

    /**
     * @notice Emitted when the data service operator is set
     * @param dataServiceOperator The address of the data service operator
     */
    event DataServiceOperatorSet(address indexed dataServiceOperator);

    /**
     * @notice Emitted when the data service cut is set
     * @param dataServiceCut The data service cut, in PPM
     */
    event DataServiceCutSet(uint256 dataServiceCut);

    /**
     * @notice Emitted when a provider sets its payments destination
     * @param serviceProvider The address of the provider
     * @param paymentsDestination The address where the provider's payments are sent
     */
    event PaymentsDestinationSet(address indexed serviceProvider, address indexed paymentsDestination);

    /**
     * @notice Emitted when a service is started
     * @dev Emitted alongside {IDataService.ServiceStarted}, with the network id decoded.
     * @param serviceProvider The address of the provider
     * @param networkKey The keccak256 hash of the CAIP-2 network id
     * @param network The CAIP-2 network id
     */
    event NetworkServiceStarted(address indexed serviceProvider, bytes32 indexed networkKey, string network);

    /**
     * @notice Emitted when a service is stopped
     * @dev Emitted alongside {IDataService.ServiceStopped}, with the network id decoded.
     * @param serviceProvider The address of the provider
     * @param networkKey The keccak256 hash of the CAIP-2 network id
     * @param network The CAIP-2 network id
     */
    event NetworkServiceStopped(address indexed serviceProvider, bytes32 indexed networkKey, string network);

    /**
     * @notice Emitted when query fees are collected
     * @dev `metadataVersion` and `customerId` are decoded from the RAV metadata. Both are zero when the metadata
     * is empty, which means the payer is the customer.
     * @param serviceProvider The address of the provider
     * @param payer The address of the payer
     * @param collectionId The collection id of the RAV
     * @param tokensCollected The amount of tokens collected
     * @param tokensDataService The amount of tokens received by the data service
     * @param metadataVersion The version of the RAV metadata
     * @param customerId The customer id carried by the RAV metadata
     */
    event QueryFeesCollected(
        address indexed serviceProvider,
        address indexed payer,
        bytes32 indexed collectionId,
        uint256 tokensCollected,
        uint256 tokensDataService,
        uint8 metadataVersion,
        bytes16 customerId
    );

    /**
     * @notice Emitted when the data service's accumulated fees are withdrawn
     * @param caller The address that withdrew the fees
     * @param to The address that received the fees
     * @param tokens The amount of tokens withdrawn
     */
    event FeesWithdrawn(address indexed caller, address indexed to, uint256 tokens);

    /**
     * @notice Thrown when calling a data service function that is not implemented
     */
    error SubstreamsServiceNotImplemented();

    /**
     * @notice Thrown when registering with an empty URL
     */
    error SubstreamsServiceEmptyUrl();

    /**
     * @notice Thrown when registering with an empty geo hash
     */
    error SubstreamsServiceEmptyGeohash();

    /**
     * @notice Thrown when the provider is not registered
     * @param serviceProvider The address of the provider
     */
    error SubstreamsServiceProviderNotRegistered(address serviceProvider);

    /**
     * @notice Thrown when the caller is not the data service operator
     * @param caller The address of the caller
     */
    error SubstreamsServiceNotDataServiceOperator(address caller);

    /**
     * @notice Thrown when the caller is neither the data service operator nor authorized for the provider's provision
     * @param serviceProvider The address of the provider
     * @param caller The address of the caller
     */
    error SubstreamsServiceNotAuthorizedToStopService(address serviceProvider, address caller);

    /**
     * @notice Thrown when the caller is neither the owner nor the data service operator
     * @param caller The address of the caller
     */
    error SubstreamsServiceNotAuthorizedToWithdraw(address caller);

    /**
     * @notice Thrown when the service data uses an unsupported version
     * @param version The version of the service data
     */
    error SubstreamsServiceInvalidServiceDataVersion(uint8 version);

    /**
     * @notice Thrown when the service data has an empty network id
     */
    error SubstreamsServiceEmptyNetwork();

    /**
     * @notice Thrown when starting a service that is already active
     * @param serviceProvider The address of the provider
     * @param network The CAIP-2 network id
     */
    error SubstreamsServiceAlreadyStarted(address serviceProvider, string network);

    /**
     * @notice Thrown when stopping a service that is not active
     * @param serviceProvider The address of the provider
     * @param network The CAIP-2 network id
     */
    error SubstreamsServiceNotStarted(address serviceProvider, string network);

    /**
     * @notice Thrown when collecting a payment type other than query fees
     * @param paymentType The payment type
     */
    error SubstreamsServiceInvalidPaymentType(IGraphPayments.PaymentTypes paymentType);

    /**
     * @notice Thrown when the RAV's service provider doesn't match the provider collecting
     * @param ravServiceProvider The service provider in the RAV
     * @param serviceProvider The provider collecting
     */
    error SubstreamsServiceProviderMismatch(address ravServiceProvider, address serviceProvider);

    /**
     * @notice Thrown when setting the payments destination to the Substreams service itself
     * @param paymentsDestination The invalid payments destination
     */
    error SubstreamsServiceInvalidPaymentsDestination(address paymentsDestination);

    /**
     * @notice Thrown when the RAV metadata uses an unsupported version
     * @param version The version of the RAV metadata
     */
    error SubstreamsServiceInvalidMetadataVersion(uint8 version);

    /**
     * @notice Thrown when setting a data service cut above 100%
     * @param dataServiceCut The data service cut, in PPM
     */
    error SubstreamsServiceInvalidDataServiceCut(uint256 dataServiceCut);

    /**
     * @notice Thrown when withdrawing fees to the zero address
     */
    error SubstreamsServiceInvalidZeroAddress();

    /**
     * @notice Thrown when setting a zero thawing period
     */
    error SubstreamsServiceInvalidZeroThawingPeriod();

    /**
     * @notice Initialize the contract
     * @dev The verifier cut range is left at its default. The data service cut starts at zero and can be changed
     * with {setDataServiceCut}.
     * @param owner The owner of the contract
     * @param minimumProvisionTokens The minimum amount of provisioned tokens required to register a provider
     * @param maximumDelegationRatio The maximum delegation ratio allowed for a provision
     * @param thawingPeriod The thawing period provisions must use, must not be zero
     */
    function initialize(
        address owner,
        uint256 minimumProvisionTokens,
        uint32 maximumDelegationRatio,
        uint64 thawingPeriod
    ) external;

    /**
     * @notice Sets the payments destination for the caller
     * @dev The zero address sends payments to the provider's stake.
     * @param paymentsDestination The address where the caller's payments are sent
     */
    function setPaymentsDestination(address paymentsDestination) external;

    /**
     * @notice Withdraws accumulated data service fees
     * @dev Callable by the owner or the data service operator.
     * @param to The address that receives the fees
     * @param tokens The amount of tokens to withdraw
     */
    function withdrawFees(address to, uint256 tokens) external;

    /**
     * @notice Sets the data service operator
     * @dev The zero address disables the role.
     * @param dataServiceOperator The address of the data service operator
     */
    function setDataServiceOperator(address dataServiceOperator) external;

    /**
     * @notice Sets the cut of query fees taken by the data service
     * @param dataServiceCut The data service cut, in PPM
     */
    function setDataServiceCut(uint256 dataServiceCut) external;

    /**
     * @notice Sets a pause guardian
     * @param pauseGuardian The address of the pause guardian
     * @param allowed True if the pause guardian is allowed to pause the contract, false otherwise
     */
    function setPauseGuardian(address pauseGuardian, bool allowed) external;

    /**
     * @notice Sets the minimum amount of provisioned tokens required to register a provider
     * @param minimumProvisionTokens The minimum amount of provisioned tokens
     */
    function setMinimumProvisionTokens(uint256 minimumProvisionTokens) external;

    /**
     * @notice Sets the delegation ratio
     * @param delegationRatio The delegation ratio
     */
    function setDelegationRatio(uint32 delegationRatio) external;

    /**
     * @notice Sets the thawing period provisions must use
     * @dev Provisions must use exactly this thawing period, as the Subgraph Service requires the dispute period.
     * @param thawingPeriod The thawing period, must not be zero
     */
    function setThawingPeriod(uint64 thawingPeriod) external;

    /**
     * @notice Gets the details of a provider
     * @param serviceProvider The address of the provider
     * @return url The URL where the provider's payment gateway can be reached
     * @return geoHash The provider's geo location
     */
    function providers(address serviceProvider) external view returns (string memory url, string memory geoHash);

    /**
     * @notice Gets the payments destination of a provider
     * @param serviceProvider The address of the provider
     * @return The address where the provider's payments are sent
     */
    function paymentsDestination(address serviceProvider) external view returns (address);

    /**
     * @notice Gets the data service operator
     * @return The address of the data service operator
     */
    function dataServiceOperator() external view returns (address);

    /**
     * @notice Gets the cut of query fees taken by the data service
     * @return The data service cut, in PPM
     */
    function dataServiceCut() external view returns (uint256);
}
