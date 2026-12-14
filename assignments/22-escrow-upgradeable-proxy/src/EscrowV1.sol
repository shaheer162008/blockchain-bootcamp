// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";

/// @title EscrowV1 — escrow system behind a UUPS upgradeable proxy (OpenZeppelin).
/// @notice Three roles per deal:
///         - Buyer: creates the escrow and deposits the agreed amount.
///         - Seller: accepts the escrow and delivers the goods/service.
///         - Arbitrator: a neutral third party who settles disputes.
///         The contract holds the buyer's funds until the buyer releases them to
///         the seller, the seller (or a timeout) refunds the buyer, or the
///         arbitrator resolves a dispute one way or the other.
///
///         Lifecycle: Created -> Funded -> Accepted -> Released
///                               |          |
///                               +-> Disputed -> Resolved (seller paid or buyer refunded)
///                               +-> Refunded
contract EscrowV1 is Initializable, UUPSUpgradeable, OwnableUpgradeable, ReentrancyGuardUpgradeable {
    enum State {
        Created, // terms agreed, no funds yet
        Funded, // buyer deposited, waiting for seller to accept
        Accepted, // seller accepted, delivery in progress
        Released, // buyer released funds to seller (final)
        Disputed, // buyer or seller raised a dispute
        Resolved, // arbitrator settled the dispute (final)
        Refunded // buyer got the funds back (final)
    }

    struct Escrow {
        address buyer;
        address seller;
        address arbitrator;
        uint256 amount;
        uint256 acceptDeadline; // seller must accept before this, else buyer can refund
        State state;
        string description;
    }

    uint256 public nextEscrowId;
    mapping(uint256 => Escrow) private _escrows;

    event EscrowCreated(
        uint256 indexed escrowId, address indexed buyer, address indexed seller, address arbitrator, uint256 amount
    );
    event FundsDeposited(uint256 indexed escrowId, uint256 amount);
    event EscrowAccepted(uint256 indexed escrowId);
    event FundsReleased(uint256 indexed escrowId, address indexed seller, uint256 amount);
    event DisputeRaised(uint256 indexed escrowId, address indexed raisedBy);
    event DisputeResolved(uint256 indexed escrowId, bool releasedToSeller, uint256 amount);
    event BuyerRefunded(uint256 indexed escrowId, address indexed buyer, uint256 amount);

    error ZeroAddress();
    error InvalidAmount();
    error InvalidParties();
    error EscrowNotFound();
    error WrongState();
    error NotBuyer();
    error NotSeller();
    error NotArbitrator();
    error NotParty();
    error WrongDepositAmount();
    error AcceptDeadlinePassed();
    error AcceptDeadlineNotPassed();
    error TransferFailed();

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers(); // implementation itself can never be initialized
    }

    function initialize(address owner_) public initializer {
        __Ownable_init(owner_);
        __UUPSUpgradeable_init();
        __ReentrancyGuard_init();
        nextEscrowId = 1;
    }

    function version() public pure virtual returns (uint256) {
        return 1;
    }

    // ------------------------------------------------------------------ create

    /// @notice Buyer creates an escrow with agreed terms. No funds move yet.
    function createEscrow(
        address seller,
        address arbitrator,
        uint256 amount,
        uint256 acceptWindow,
        string calldata description
    ) external returns (uint256 escrowId) {
        if (seller == address(0) || arbitrator == address(0)) revert ZeroAddress();
        if (seller == msg.sender || arbitrator == msg.sender || arbitrator == seller) revert InvalidParties();
        if (amount == 0 || acceptWindow == 0) revert InvalidAmount();

        escrowId = nextEscrowId++;
        _escrows[escrowId] = Escrow({
            buyer: msg.sender,
            seller: seller,
            arbitrator: arbitrator,
            amount: amount,
            acceptDeadline: block.timestamp + acceptWindow,
            state: State.Created,
            description: description
        });
        emit EscrowCreated(escrowId, msg.sender, seller, arbitrator, amount);
    }

    /// @notice Buyer deposits exactly the agreed amount into the contract.
    function depositFunds(uint256 escrowId) external payable nonReentrant {
        Escrow storage escrow = _getEscrow(escrowId);
        if (msg.sender != escrow.buyer) revert NotBuyer();
        if (escrow.state != State.Created) revert WrongState();
        if (msg.value != escrow.amount) revert WrongDepositAmount();
        escrow.state = State.Funded;
        emit FundsDeposited(escrowId, msg.value);
    }

    /// @notice Seller accepts the funded escrow and commits to deliver.
    function acceptEscrow(uint256 escrowId) external {
        Escrow storage escrow = _getEscrow(escrowId);
        if (msg.sender != escrow.seller) revert NotSeller();
        if (escrow.state != State.Funded) revert WrongState();
        if (block.timestamp > escrow.acceptDeadline) revert AcceptDeadlinePassed();
        escrow.state = State.Accepted;
        emit EscrowAccepted(escrowId);
    }

    // ------------------------------------------------------------------ settle

    /// @notice Buyer confirms delivery and releases the funds to the seller.
    function releaseFunds(uint256 escrowId) external nonReentrant {
        Escrow storage escrow = _getEscrow(escrowId);
        if (msg.sender != escrow.buyer) revert NotBuyer();
        if (escrow.state != State.Accepted) revert WrongState();
        escrow.state = State.Released;
        _paySeller(escrow);
        emit FundsReleased(escrowId, escrow.seller, escrow.amount);
    }

    /// @notice Buyer or seller raises a dispute; funds stay locked until the
    ///         arbitrator resolves it.
    function raiseDispute(uint256 escrowId) external {
        Escrow storage escrow = _getEscrow(escrowId);
        if (msg.sender != escrow.buyer && msg.sender != escrow.seller) revert NotParty();
        if (escrow.state != State.Funded && escrow.state != State.Accepted) revert WrongState();
        escrow.state = State.Disputed;
        emit DisputeRaised(escrowId, msg.sender);
    }

    /// @notice Arbitrator settles a dispute: pay the seller or refund the buyer.
    function resolveDispute(uint256 escrowId, bool releaseToSeller) external nonReentrant {
        Escrow storage escrow = _getEscrow(escrowId);
        if (msg.sender != escrow.arbitrator) revert NotArbitrator();
        if (escrow.state != State.Disputed) revert WrongState();
        escrow.state = State.Resolved;
        if (releaseToSeller) {
            _paySeller(escrow);
        } else {
            _pay(escrow.buyer, escrow.amount);
        }
        emit DisputeResolved(escrowId, releaseToSeller, escrow.amount);
    }

    /// @notice Refund the buyer. The seller can refund voluntarily any time
    ///         before release; the buyer can refund alone if the seller never
    ///         accepted before the deadline.
    function refundBuyer(uint256 escrowId) external nonReentrant {
        Escrow storage escrow = _getEscrow(escrowId);
        if (escrow.state != State.Funded && escrow.state != State.Accepted) revert WrongState();
        bool sellerVoluntary = msg.sender == escrow.seller;
        bool buyerTimeout =
            msg.sender == escrow.buyer && escrow.state == State.Funded && block.timestamp > escrow.acceptDeadline;
        if (!sellerVoluntary && !buyerTimeout) {
            if (msg.sender == escrow.buyer) revert AcceptDeadlineNotPassed();
            revert NotParty();
        }
        escrow.state = State.Refunded;
        _pay(escrow.buyer, escrow.amount);
        emit BuyerRefunded(escrowId, escrow.buyer, escrow.amount);
    }

    // ------------------------------------------------------------------- views

    function getEscrow(uint256 escrowId) external view returns (Escrow memory) {
        return _getEscrow(escrowId);
    }

    function escrowCount() external view returns (uint256) {
        return nextEscrowId - 1;
    }

    // ---------------------------------------------------------------- internal

    /// @dev V2 overrides this to deduct a platform fee.
    function _paySeller(Escrow storage escrow) internal virtual {
        _pay(escrow.seller, escrow.amount);
    }

    function _pay(address to, uint256 amount) internal {
        (bool ok,) = payable(to).call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    function _getEscrow(uint256 escrowId) internal view returns (Escrow storage escrow) {
        escrow = _escrows[escrowId];
        if (escrow.buyer == address(0)) revert EscrowNotFound();
    }

    /// @dev Only the contract owner can authorise a UUPS upgrade.
    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}

    /// @dev Storage gap for future versions (OpenZeppelin upgradeable convention).
    uint256[48] private __gap;
}
