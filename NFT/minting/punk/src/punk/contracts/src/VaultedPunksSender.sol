// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.22;

import {
    OApp,
    Origin,
    MessagingFee
} from "@layerzerolabs/oapp-evm/contracts/oapp/OApp.sol";
import {OAppOptionsType3} from "@layerzerolabs/oapp-evm/contracts/oapp/libs/OAppOptionsType3.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract VaultedPunksSender is OApp, OAppOptionsType3 {
    /// @notice ERC20 token used for payments
    IERC20 public paymentToken;

    /// @notice Price per NFT or action in PNKSTR token
    uint256 public mintPrice;

    /// @notice Address that receives payment tokens
    address public paymentReceiver;

    /// @notice Msg type for sending a string, for use in OAppOptionsType3
    uint16 public constant SEND = 1;

    /// @notice Target endpoint id
    uint32 public constant TARGET_EID= 30184;

    /// @notice Emitted when mint price is changed
    event MintPriceUpdated(uint256 oldPrice, uint256 newPrice);

    /// @notice Emitted when payment receiver is changed
    event PaymentReceiverUpdated(address oldReceiver, address newReceiver);

    /// @notice Emitted when a payment is received
    event PaymentReceived(
        address indexed payer,
        uint256 amount,
        uint256 totalPaid
    );

    constructor(
        address _endpoint,
        address _owner,
        address _paymentReceiver,
        address _paymentToken,
        uint256 _mintPrice
    ) OApp(_endpoint, _owner) Ownable(_owner) {
        require(_paymentToken != address(0), "Invalid token address");
        require(_paymentReceiver != address(0), "Invalid receiver");
        paymentToken = IERC20(_paymentToken);
        mintPrice = _mintPrice;
        paymentReceiver = _paymentReceiver;
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // 1. Update Mint Price / Receiver
    // ──────────────────────────────────────────────────────────────────────────────

    function changeMintPrice(uint256 _newPrice) external onlyOwner {
        require(_newPrice > 0, "Price must be greater than zero");
        uint256 oldPrice = mintPrice;
        mintPrice = _newPrice;
        emit MintPriceUpdated(oldPrice, _newPrice);
    }

    function setPaymentReceiver(address _newReceiver) external onlyOwner {
        require(_newReceiver != address(0), "Invalid receiver");
        address oldReceiver = paymentReceiver;
        paymentReceiver = _newReceiver;
        emit PaymentReceiverUpdated(oldReceiver, _newReceiver);
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // 1. Quote helper
    // ──────────────────────────────────────────────────────────────────────────────

    /// @notice Quote LayerZero messaging fee for sending a mint message to configured TARGET_EID
    /// @param _num number of units to encode in message (used for payload size)
    /// @param _options encoded OAppOptionsType3 bytes (use Options builder in JS)
    function quoteMint(
        uint256 _num,
        bytes calldata _options
    ) public view returns (MessagingFee memory fee) {
        require(TARGET_EID != 0, "TARGET_EID not set");
        bytes memory _message = abi.encode(_num, msg.sender);
        fee = _quote(
            TARGET_EID,
            _message,
            combineOptions(TARGET_EID, SEND, _options),
            false
        );
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // 2. Send Message + Payment
    // ──────────────────────────────────────────────────────────────────────────────

    function mintTo(uint256 _num, bytes calldata _options) external payable {
        require(_num > 0, "Invalid amount");
        // Calculate total cost
        uint256 _totalCost = mintPrice * _num;

        // Take payment in ERC20
        require(
            paymentToken.transferFrom(msg.sender, address(this), _totalCost),
            "Payment failed"
        );

        bytes memory _message = abi.encode(_num, msg.sender, _totalCost);

        emit PaymentReceived(msg.sender, _num, _totalCost);

        // Send via LayerZero
        _lzSend(
            TARGET_EID,
            _message,
            combineOptions(TARGET_EID, SEND, _options),
            MessagingFee(msg.value, 0), // only pay LZ gas in native token
            payable(msg.sender)
        );
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // 3. Receive Logic
    // ──────────────────────────────────────────────────────────────────────────────

    function _lzReceive(
        Origin calldata /*_origin*/,
        bytes32 /*_guid*/,
        bytes calldata _message,
        address /*_executor*/,
        bytes calldata /*_extraData*/
    ) internal override {
        (uint256 _totalCost, address _user) = abi.decode(
            _message,
            (uint256, address)
        );
        require(
            paymentToken.transferFrom(address(this), _user, _totalCost),
            "Payment failed"
        );
    }

    // ──────────────────────────────────────────────────────────────────────────────
    // 4.  Withdraw
    // ──────────────────────────────────────────────────────────────────────────────

    /// @notice Owner can withdraw tokens (safety)
    function adminWithdraw(address _token, address _to) external onlyOwner {
        require(_to != address(0), "Invalid recipient");
        uint256 balance = IERC20(_token).balanceOf(address(this));
        require(balance > 0, "No funds");
        require(IERC20(_token).transfer(_to, balance), "Transfer failed");
    }
}
