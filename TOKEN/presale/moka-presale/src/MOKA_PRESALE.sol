// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

/// @title MOKA Token Presale Contract
/// @notice Buy MOKA tokens using PALM, USDT or any supported ERC20
contract MOKA_PRESALE is ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;

    // ================= STATE VARIABLES =================

    IERC20 public immutable mokaToken; // MOKA token
    address public treasuryWallet;

    uint256 public presaleStartTime;
    uint256 public presaleEndTime;

    uint256 public totalSold;
    uint256 public MAX_TOKENS_SOLD = 20_000_000 * 1e18;

    bool public paused;

    // paymentToken => price (amount of payment token for 1 MOKA)
    mapping(address => uint256) public pricePerToken;
    mapping(address => bool) public supportedPaymentToken;

    // paymentToken => total raised
    mapping(address => uint256) public totalRaised;

    struct Purchase {
        uint256 tokensClaimed;
        mapping(address => uint256) spentPerToken;
    }

    mapping(address => Purchase) private userPurchases;

    // ================= EVENTS =================

    event TokensPurchased(
        address indexed buyer,
        address indexed paymentToken,
        uint256 paymentAmount,
        uint256 mokaAmount
    );

    event PresaleTimesUpdated(uint256 startTime, uint256 endTime);
    event TreasuryWalletUpdated(address newTreasury);
    event PaymentTokenUpdated(address token, uint256 price);
    event Paused(bool status);

    // ================= CONSTRUCTOR =================

    constructor(
        address _owner,
        address _treasuryWallet,
        address _mokaToken,
        address _palmToken,
        address _usdtToken,
        uint256 _presaleStartTime,
        uint256 _presaleEndTime
    ) Ownable(_owner) {
        require(_mokaToken != address(0), "Invalid MOKA token");
        require(_treasuryWallet != address(0), "Invalid treasury");
        require(_presaleStartTime < _presaleEndTime, "Invalid presale time");

        mokaToken = IERC20(_mokaToken);
        treasuryWallet = _treasuryWallet;
        presaleStartTime = _presaleStartTime;
        presaleEndTime = _presaleEndTime;

        // Enable payment tokens
        supportedPaymentToken[_palmToken] = true;
        supportedPaymentToken[_usdtToken] = true;

        // Prices (both tokens have 18 decimals)
        pricePerToken[_palmToken] = 1e17; // 0.1 PALM per MOKA
        pricePerToken[_usdtToken] = 1e15; // 0.001 USDT per MOKA
    }

    // ================= MODIFIERS =================

    modifier onlyDuringPresale() {
        require(!paused, "Presale paused");
        require(block.timestamp >= presaleStartTime, "Presale not started");
        require(block.timestamp <= presaleEndTime, "Presale ended");
        _;
    }

    // ================= PURCHASE =================

    function purchaseWithToken(
        address paymentToken,
        uint256 paymentAmount
    ) external nonReentrant onlyDuringPresale {
        require(supportedPaymentToken[paymentToken], "Token not supported");
        require(paymentAmount > 0, "Invalid amount");

        uint256 price = pricePerToken[paymentToken];
        require(price > 0, "Price not set");

        // mokaAmount = paymentAmount / price (decimal-safe)
        uint256 mokaAmount = (paymentAmount / price) * 1e18;

        require(mokaAmount > 0, "Amount too small");
        require(totalSold + mokaAmount <= MAX_TOKENS_SOLD, "Sold out");

        // Collect payment
        IERC20(paymentToken).safeTransferFrom(
            msg.sender,
            treasuryWallet,
            paymentAmount
        );

        // Send MOKA
        mokaToken.safeTransferFrom(treasuryWallet, msg.sender, mokaAmount);

        totalSold += mokaAmount;
        totalRaised[paymentToken] += paymentAmount;

        Purchase storage p = userPurchases[msg.sender];
        p.tokensClaimed += mokaAmount;
        p.spentPerToken[paymentToken] += paymentAmount;

        emit TokensPurchased(
            msg.sender,
            paymentToken,
            paymentAmount,
            mokaAmount
        );
    }

    // ================= OWNER FUNCTIONS =================

    function setPaymentToken(
        address _token,
        uint256 _price
    ) external onlyOwner {
        require(_token != address(0), "Invalid token");
        require(_price > 0, "Invalid price");

        supportedPaymentToken[_token] = true;
        pricePerToken[_token] = _price;

        emit PaymentTokenUpdated(_token, _price);
    }

    function removePaymentToken(address _token) external onlyOwner {
        supportedPaymentToken[_token] = false;
    }

    function setPresaleTimes(uint256 _start, uint256 _end) external onlyOwner {
        require(_start < _end, "Invalid time");
        presaleStartTime = _start;
        presaleEndTime = _end;

        emit PresaleTimesUpdated(_start, _end);
    }

    function setTreasuryWallet(address _wallet) external onlyOwner {
        require(_wallet != address(0), "Invalid address");
        treasuryWallet = _wallet;

        emit TreasuryWalletUpdated(_wallet);
    }

    function setMaxTokensSold(uint256 _max) external onlyOwner {
        require(_max >= totalSold, "Too low");
        MAX_TOKENS_SOLD = _max;
    }

    function pause() external onlyOwner {
        paused = true;
        emit Paused(true);
    }

    function unpause() external onlyOwner {
        paused = false;
        emit Paused(false);
    }

    // ================= VIEW =================

    function getUserPurchase(
        address user,
        address paymentToken
    ) external view returns (uint256 tokensBought, uint256 spent) {
        Purchase storage p = userPurchases[user];
        return (p.tokensClaimed, p.spentPerToken[paymentToken]);
    }

    // ================= EMERGENCY =================

    function rescueTokens(
        address _token,
        address _to,
        uint256 _amount
    ) external onlyOwner {
        require(_to != address(0), "Invalid address");
        IERC20(_token).safeTransfer(_to, _amount);
    }
}
