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

contract NFT_COLLECTOR is
    ERC721A,
    Ownable,
    ReentrancyGuard,
    OApp,
    OAppOptionsType3
{
    using Strings for uint256;

    // ──────────────────────────────────────────────────────────────────────────────
    // STATE CONSTANTS
    // ──────────────────────────────────────────────────────────────────────────────
    uint256 public constant MAX_SUPPLY = 10;
    uint16 public constant SEND = 1;
    uint32 public constant targetEid = 30109;

    // ──────────────────────────────────────────────────────────────────────────────
    // STATE VARIABLES
    // ──────────────────────────────────────────────────────────────────────────────
    bool public contractPaused;
    string public baseTokenURI;
    uint256 public mintPrice;
    address public paymentReceiver;

    // ──────────────────────────────────────────────────────────────────────────────
    // EVENTS
    // ──────────────────────────────────────────────────────────────────────────────
    event Withdraw(uint256 amount, address indexed receiver);
    event CrossChainMint(address indexed to, uint256 quantity);
    event MintPriceUpdated(uint256 oldPrice, uint256 newPrice);
    event BaseURIUpdated(string newBaseURI);
    event RefundRecorded(address indexed user, uint256 amount);
    event RefundClaimed(address indexed user, uint256 amount);

    mapping(address => uint256) public pendingRefunds;

    // ──────────────────────────────────────────────────────────────────────────────
    // CONSTRUCTOR
    // ──────────────────────────────────────────────────────────────────────────────

    constructor(
        address _endpoint,
        uint256 _mintPrice,
        address _initialOwner,
        address _paymentReceiver
    )
        ERC721A("NFT", "SY")
        Ownable(_initialOwner)
        OApp(_endpoint, _initialOwner)
    {
        require(_mintPrice > 0, "Invalid mint price");
        mintPrice = _mintPrice;
        baseTokenURI = "ipfs://bafybeigs5lojzzear4gyuizxgmdabdam7jftguarspv4rcxw665pkioxdy/";
        paymentReceiver = _paymentReceiver;
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // MODIFIERS
    // ──────────────────────────────────────────────────────────────────────────────

    modifier whenNotPausedAndValid(
        uint256 _num,
        bool _checkPrice,
        uint256 _value,
        uint256 _price
    ) {
        require(!contractPaused, "Sale is paused");
        require(totalSupply() + _num <= MAX_SUPPLY, "Max supply reached!");
        require(_num > 0, "Mint amount must be > 0");

        if (_checkPrice) {
            uint256 totalCost = _price * _num;
            require(_value >= totalCost, "Insufficient ETH sent");
            (bool success, ) = payable(paymentReceiver).call{value: totalCost}(
                ""
            );
            require(success, "Payment transfer failed");

            if (_value > totalCost) {
                (bool refundSuccess, ) = payable(msg.sender).call{
                    value: _value - totalCost
                }("");
                require(refundSuccess, "Refund failed");
            }
        }
        _;
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // MINT FUNCTIONS
    // ──────────────────────────────────────────────────────────────────────────────

    /// @notice Public mint function (payable)
    function mintTo(
        address _to,
        uint256 _num
    )
        external
        payable
        nonReentrant
        whenNotPausedAndValid(_num, true, msg.value, mintPrice)
    {
        _safeMint(_to, _num);
    }

    /// @dev Internal mint function triggered by LayerZero cross-chain message
    function _mintFromRemote(
        address _to,
        uint256 _num,
        uint256 _totalCost
    ) internal {
        if (contractPaused || totalSupply() + _num > MAX_SUPPLY) {
            pendingRefunds[_to] += _totalCost;
            emit RefundRecorded(_to, _totalCost);
            return;
        }

        _safeMint(_to, _num);
        emit CrossChainMint(_to, _num);
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // LAYERZERO  HANDLER
    // ──────────────────────────────────────────────────────────────────────────────

    function _lzReceive(
        Origin calldata _origin,
        bytes32 /*_guid*/,
        bytes calldata _message,
        address /*_executor*/,
        bytes calldata /*_extraData*/
    ) internal override {
        (uint256 _num, address _user, uint256 _totalCost) = abi.decode(
            _message,
            (uint256, address, uint256)
        );
        _mintFromRemote(_user, _num, _totalCost);
    }

    function quoteSendString(
        uint256 _amount,
        bytes calldata _options
    ) public view returns (MessagingFee memory fee) {
        require(targetEid != 0, "targetEid not set");
        bytes memory _message = abi.encode(_amount, msg.sender);
        fee = _quote(
            targetEid,
            _message,
            combineOptions(targetEid, SEND, _options),
            false
        );
    }

    function claimRefund(
        bytes calldata _options
    ) external payable nonReentrant {
        uint256 amount = pendingRefunds[msg.sender];
        require(amount > 0, "No refund available");

        pendingRefunds[msg.sender] = 0;
        bytes memory _message = abi.encode(amount, msg.sender);

        _lzSend(
            targetEid,
            _message,
            combineOptions(targetEid, SEND, _options),
            MessagingFee(msg.value, 0), // only pay LZ gas in native token
            payable(msg.sender)
        );

        emit RefundClaimed(msg.sender, amount);
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // ADMIN FUNCTIONS
    // ──────────────────────────────────────────────────────────────────────────────

    /// @notice Owner can mint NFTs to any address
    function adminMint(
        address _to,
        uint256 _num
    ) external onlyOwner whenNotPausedAndValid(_num, false, 0, 0) {
        _safeMint(_to, _num);
    }

    function changeMintPrice(uint256 _price) external onlyOwner {
        require(_price > 0, "Price must be > 0");
        uint256 old = mintPrice;
        mintPrice = _price;
        emit MintPriceUpdated(old, _price);
    }

    function setBaseURI(string memory _baseTokenURI) public onlyOwner {
        baseTokenURI = _baseTokenURI;
        emit BaseURIUpdated(_baseTokenURI);
    }

    function pauseContract() external onlyOwner {
        contractPaused = true;
    }

    function unpauseContract() external onlyOwner {
        contractPaused = false;
    }

    function withdraw() external onlyOwner {
        uint256 amount = address(this).balance;
        require(amount > 0, "No balance to withdraw");

        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Withdraw failed");

        emit Withdraw(amount, msg.sender);
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // VIEW FUNCTIONS
    // ──────────────────────────────────────────────────────────────────────────────

    function tokenURI(
        uint256 _tokenId
    ) public view override returns (string memory) {
        require(_exists(_tokenId), "URI query for nonexistent token");

        string memory currentBaseURI = _baseURI();
        return
            bytes(currentBaseURI).length > 0
                ? string(
                    abi.encodePacked(
                        currentBaseURI,
                        _tokenId.toString(),
                        ".json"
                    )
                )
                : "";
    }

    function _baseURI() internal view override returns (string memory) {
        return baseTokenURI;
    }

    function _startTokenId() internal view override returns (uint256) {
        return 1;
    }
}
