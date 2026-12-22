// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;
import "@openzeppelin/contracts/utils/Strings.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "erc721a/contracts/ERC721A.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import {
    OApp,
    Origin,
    MessagingFee
} from "@layerzerolabs/oapp-evm/contracts/oapp/OApp.sol";

import {OAppOptionsType3} from "@layerzerolabs/oapp-evm/contracts/oapp/libs/OAppOptionsType3.sol";

contract VaultPunksNFT is
    ERC721A,
    Ownable,
    ReentrancyGuard,
    OApp,
    OAppOptionsType3
{
    using Strings for uint256;

    // -------------------------------------------------------------------------
    // CUSTOM ERRORS
    // -------------------------------------------------------------------------
    error ErrZeroAddress();
    error ErrInvalidPrice();
    error ErrNoRefundAvailable();
    error ErrWithdrawNoBalance();
    error ErrNotEnoughValue();
    error SalePaused();
    error InvalidMintAmount();
    error MaxSupplyExceeded();

    // -------------------------------------------------------------------------
    // CONSTANTS
    // -------------------------------------------------------------------------
    uint256 public constant MAX_SUPPLY = 20;
    uint16 public constant LZ_MSG_TYPE_SEND = 1;

    // LayerZero endpoint id 
    uint32 public constant TARGET_EID = 30101;

    // -------------------------------------------------------------------------
    // STATE
    // -------------------------------------------------------------------------
    /// @notice Toggle for sale
    bool public contractPaused;

    /// @notice Base URI for token metadata
    string public baseTokenURI;

    /// @notice Price per NFT (native token)
    uint256 public mintPrice;

    /// @notice Where local mint payments are forwarded
    address public paymentReceiver;

    /// @notice Tracks the total amount of $PNKSTR pending for refunds
    uint256 public pendingRefundTotal;

    /// @notice Mint start time (unix timestamp)
    uint256 public startTime;

    /// @notice Mint end time (unix timestamp)
    uint256 public endTime;

    /// @notice Pending refundable $PNKSTR balances per address (in wei)
    mapping(address => uint256) public pendingRefunds;
    

    // -------------------------------------------------------------------------
    // EVENTS
    // -------------------------------------------------------------------------
    event PaymentReceiverUpdated(
        address indexed oldReceiver,
        address indexed newReceiver
    );
    event MintPriceUpdated(uint256 oldPrice, uint256 newPrice);
    event BaseURIUpdated(string newBaseURI);
    event ContractPaused(address indexed account);
    event ContractUnpaused(address indexed account);
    event RefundRecorded(address indexed user, uint256 amount, string reason);
    event RefundClaimed(address indexed user, uint256 amount);
    event Withdrawn(address indexed receiver, uint256 amount);
    event CrossChainMint(address indexed to, uint256 quantity);

    // -------------------------------------------------------------------------
    // CONSTRUCTOR
    // -------------------------------------------------------------------------
    /**
     * @notice Deploy the NFTCollector contract.
     * @param _endpoint LayerZero OApp endpoint address for this chain.
     * @param _mintPrice Price (native token) per NFT.
     * @param _initialOwner Owner of the contract.
     * @param _paymentReceiver Address that receives on-chain mint payments.
     */
    constructor(
        address _endpoint,
        uint256 _mintPrice,
        address _initialOwner,
        address _paymentReceiver
    )
        ERC721A("PUNK TEST", "PUNK")
        Ownable(_initialOwner)
        OApp(_endpoint, _initialOwner)
    {
        if (_mintPrice == 0) revert ErrInvalidPrice();
        if (_paymentReceiver == address(0)) revert ErrZeroAddress();

        mintPrice = _mintPrice;
        paymentReceiver = _paymentReceiver;
        baseTokenURI = "ipfs://bafybeigs5lojzzear4gyuizxgmdabdam7jftguarspv4rcxw665pkioxdy/";
        startTime= block.timestamp;
        endTime = block.timestamp + 20 days;
    }

    // -------------------------------------------------------------------------
    // MODIFIERS
    // -------------------------------------------------------------------------
    /**
     * @notice Validates basic mint conditions for local/admin mints.
     * @dev Keeps payment forwarding in modifier for parity with your original behavior.
     * @param _num Number of tokens to mint.
     * @param _checkPrice If true, handle payment forwarding/refund of overpayment.
     * @param _value The msg.value forwarded from caller.
     * @param _price Mint price used when charging.
     */
    modifier validateMint(
        uint256 _num,
        bool _checkPrice,
        uint256 _value,
        uint256 _price
    ) {
        if (block.timestamp < startTime || block.timestamp > endTime) revert SalePaused();
        if (contractPaused) revert SalePaused();
        if (_num == 0) revert InvalidMintAmount();
        if (totalSupply() + _num > MAX_SUPPLY) revert MaxSupplyExceeded();

        if (_checkPrice) {
            uint256 totalCost = _price * _num;
            if (_value < totalCost) revert ErrNotEnoughValue();

            // forward the required amount to the payment receiver
            (bool sent, ) = payable(paymentReceiver).call{value: totalCost}("");
            require(sent, "Payment transfer failed");

            // return overpayment
            if (_value > totalCost) {
                (bool refundSent, ) = payable(msg.sender).call{
                    value: _value - totalCost
                }("");
                require(refundSent, "Refund failed");
            }
        }

        _;
    }

    // -------------------------------------------------------------------------
    // EXTERNAL / PUBLIC: Local mint
    // -------------------------------------------------------------------------
    /**
     * @notice Mint NFTs locally (caller pays native value).
     * @param _to Recipient address.
     * @param _num Number of NFTs to mint.
     */
    function mintTo(
        address _to,
        uint256 _num
    )
        external
        payable
        nonReentrant
        validateMint(_num, true, msg.value, mintPrice)
    {
        _safeMint(_to, _num);
    }

    // -------------------------------------------------------------------------
    // INTERNAL: Cross-chain mint handler (called by _lzReceive)
    // -------------------------------------------------------------------------
    /**
     * @notice Internal function to perform mint triggered by LayerZero message.
     * @dev If mint cannot be completed (paused or sold out), record refund for the user in `pendingRefunds`.
     * @param _to Recipient address decoded from cross-chain message.
     * @param _num Number of tokens requested to mint.
     * @param _totalCost $PNKSTR amount paid by user on source chain (in wei).
     */
    function _mintFromRemote(
        address _to,
        uint256 _num,
        uint256 _totalCost
    ) internal {
        bool allowed = (
        !contractPaused &&
        block.timestamp >= startTime &&
        (endTime == 0 || block.timestamp <= endTime) && // endTime = 0 means no limit
        (totalSupply() + _num <= MAX_SUPPLY)
    );

        if (!allowed) {
            // store refund on-chain for user to claim later
            pendingRefunds[_to] += _totalCost;
            pendingRefundTotal+=_totalCost;
            string memory reason = contractPaused
                ? "Contract paused"
                : "Max supply reached";
            emit RefundRecorded(_to, _totalCost, reason);
            return;
        }

        _safeMint(_to, _num);
        emit CrossChainMint(_to, _num);
    }

    // -------------------------------------------------------------------------
    // LAYERZERO MESSAGE RECEIVER
    // -------------------------------------------------------------------------

    function _lzReceive(
        Origin calldata _origin,
        bytes32 /* _guid */,
        bytes calldata _message,
        address /* _executor */,
        bytes calldata /* _extraData */
    ) internal override {
        (uint256 _num, address _user, uint256 _totalCost) = abi.decode(
            _message,
            (uint256, address, uint256)
        );

        _mintFromRemote(_user, _num, _totalCost);
    }

    // -------------------------------------------------------------------------
    // CROSS-CHAIN QUOTE (HELPER)
    // -------------------------------------------------------------------------
    /**
     * @notice Returns LayerZero messaging fee (native/zro) for a payload to TARGET_EID.
     * @param _amount Number parameter used in message (example usage).
     * @param _options LayerZero options to combine.
     * @return fee MessagingFee struct with native and zro estimations.
     */
    function quoteClaim(
        uint256 _amount,
        bytes calldata _options
    ) external view returns (MessagingFee memory fee) {
        bytes memory message = abi.encode(_amount, msg.sender);
        fee = _quote(
            TARGET_EID,
            message,
            combineOptions(TARGET_EID, LZ_MSG_TYPE_SEND, _options),
            false
        );
    }

    // -------------------------------------------------------------------------
    // REFUND CLAIM
    // -------------------------------------------------------------------------
    /**
     * @notice Claim a pending refund back to the origin chain via LayerZero.
     * @dev The contract will send a LayerZero message to TARGET_EID containing (amount, user).
     *      Caller must provide sufficient native value to cover LayerZero messaging fee (msg.value).
     * @param _options LayerZero options to use for sending the refund message (gas/executor info).
     */
    function claimRefund(
        bytes calldata _options
    ) external payable nonReentrant {
        uint256 amount = pendingRefunds[msg.sender];
        if (amount == 0) revert ErrNoRefundAvailable();
        pendingRefunds[msg.sender] = 0;

        // payload: send amount & original user back to origin chain
        bytes memory payload = abi.encode(amount, msg.sender);

        _lzSend(
            TARGET_EID,
            payload,
            combineOptions(TARGET_EID, LZ_MSG_TYPE_SEND, _options),
            MessagingFee(msg.value, 0),
            payable(msg.sender)
        );

        emit RefundClaimed(msg.sender, amount);
    }

    // -------------------------------------------------------------------------
    // ADMIN / OWNER FUNCTIONS
    // -------------------------------------------------------------------------

    /**
     * @notice Owner-only mint helper.
     * @param _to Recipient address.
     * @param _num Number of NFTs to mint.
     */
    function adminMint(
        address _to,
        uint256 _num
    ) external onlyOwner validateMint(_num, false, 0, 0) {
        _safeMint(_to, _num);
    }

    /**
     * @notice Update the mint price (native token).
     * @param _price New price per NFT.
     */
    function setMintPrice(uint256 _price) external onlyOwner {
        if (_price == 0) revert ErrInvalidPrice();
        uint256 old = mintPrice;
        mintPrice = _price;
        emit MintPriceUpdated(old, _price);
    }

    /**
     * @notice Update the address that receives local mint payments.
     * @param _receiver New payment receiver.
     */
    function setPaymentReceiver(address _receiver) external onlyOwner {
        if (_receiver == address(0)) revert ErrZeroAddress();
        address old = paymentReceiver;
        paymentReceiver = _receiver;
        emit PaymentReceiverUpdated(old, _receiver);
    }

    /**
     * @notice Update the base token URI used for metadata.
     * @param _baseTokenURI New base URI.
     */
    function setBaseURI(string memory _baseTokenURI) external onlyOwner {
        baseTokenURI = _baseTokenURI;
        emit BaseURIUpdated(_baseTokenURI);
    }

    /**
     * @notice Pause cross-chain and local mint processing.
     */
    function pauseContract() external onlyOwner {
        contractPaused = true;
        emit ContractPaused(msg.sender);
    }

    /**
     * @notice Unpause cross-chain and local mint processing.
     */
    function unpauseContract() external onlyOwner {
        contractPaused = false;
        emit ContractUnpaused(msg.sender);
    }

    /**
 * @notice Update mint start time.
 * @param _startTime New start timestamp.
 */
function setStartTime(uint256 _startTime) external onlyOwner {
    startTime = _startTime;
}

/**
 * @notice Update mint end time.
 * @param _endTime New end timestamp.
 */
function setEndTime(uint256 _endTime) external onlyOwner {
    endTime = _endTime;
}


    /**
     * @notice Withdraw native balance from the contract to owner.
     */
    function withdraw() external onlyOwner nonReentrant {
        uint256 balance = address(this).balance;
        if (balance == 0) revert ErrWithdrawNoBalance();

        (bool ok, ) = payable(owner()).call{value: balance}("");
        require(ok, "Withdraw failed");
        emit Withdrawn(owner(), balance);
    }
    

    // -------------------------------------------------------------------------
    // VIEW HELPERS
    // -------------------------------------------------------------------------
    /**
     * @notice Return token URI for a given token ID.
     * @param _tokenId Token identifier.
     * @return URI string pointing to token metadata JSON.
     */
    function tokenURI(
        uint256 _tokenId
    ) public view override returns (string memory) {
        require(_exists(_tokenId), "Query for nonexistent token");
        return
            string(
                abi.encodePacked(baseTokenURI, _tokenId.toString(), ".json")
            );
    }

    /**
     * @notice Starting token id (1-based).
     * @return start token id
     */
    function _startTokenId() internal pure override returns (uint256) {
        return 1;
    }
}
