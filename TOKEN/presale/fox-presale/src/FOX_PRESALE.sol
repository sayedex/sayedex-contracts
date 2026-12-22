// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from
    "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract FOX_PRESALE is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    struct PresaleRound {
        mapping(uint256 => uint256) tokenPrice;
        uint256 tokensSold;
        uint256 endTimestamp;
    }

    struct PaymentToken {
        address _tokenaddress;
        uint8 _decimals;
    }

    struct VestingRecord {
        uint256 amount;
        uint256 deadline;
        bool claimed;
    }

    struct WhiteListedUsers {
        uint256 Percentage;
        bool isWhiteListed;
        uint256 usdtPercentage;
    }

    struct User {
        uint256 tokenamount;
        uint256 referral;
    }

    struct VestingSchedule {
        uint256 immediateAmount;
        mapping(uint256 => VestingRecord) vestingRecords;
    }

    uint256 public constant FIVE_MONTHS = 10 minutes;
    uint256 public constant ONE_YEAR = 30 minutes;
    uint256 constant TotalRound = 2;

    address public token;

    uint256 public PRESALE_START = 0;
    uint256 public PRESALE_ENDTIME = 0;
    uint256 public totalSold;
    uint256 public totalRaised;
    uint256 public nextTokenId;

    address public treasuryWallet;
    address public taxwalletA;
    address public taxwalletB;

    mapping(uint256 => PresaleRound) public presalePool;
    mapping(uint256 => PaymentToken) public tokenInfo;
    mapping(address => VestingSchedule) public vestingSchedules;
    mapping(uint256 => uint256) public roundDeadline;

    mapping(uint256 => mapping(address => WhiteListedUsers))
        public WhiteListedUser;

    mapping(uint256 => uint256) public refferTokenPercentage;
    mapping(uint256 => uint256) public refferUSDTPercentage;
    mapping(uint256 => uint256) public RoundVestingPercentage;

    mapping(address => User) private userToken;
    mapping(uint256 => mapping(address => bool)) public WhiteListedTaxUser;

    event TokensPurchased(address indexed buyer, uint256 amount);
    event TokensReleased(address indexed beneficiary, uint256 amount);

    constructor(
        address _token,
        address _treasuryWallet,
        address _tokenAddress,
        address _taxwalletA,
        address _taxwalletB
    ) Ownable(msg.sender) {
        token = _token;
        treasuryWallet = _treasuryWallet;
        taxwalletA = _taxwalletA;
        taxwalletB = _taxwalletB;

        PRESALE_START = block.timestamp;
        PRESALE_ENDTIME = block.timestamp + 10 minutes;

        refferTokenPercentage[0] = 10;
        refferTokenPercentage[1] = 20;
        refferUSDTPercentage[0] = 10;
        refferUSDTPercentage[1] = 20;

        RoundVestingPercentage[0] = 30;
        RoundVestingPercentage[1] = 60;

        roundDeadline[0] = FIVE_MONTHS;
        roundDeadline[1] = ONE_YEAR;

        presalePool[0].tokenPrice[0] = 2_000_000_000_000_000_000;
        presalePool[1].tokenPrice[0] = 2_000_000_000_000_000_000;

        require(_tokenAddress != address(0), "Invalid token address");

        tokenInfo[nextTokenId] = PaymentToken({
            _tokenaddress: _tokenAddress,
            _decimals: IERC20Metadata(_tokenAddress).decimals()
        });

        nextTokenId++;
    }

    // Purchases

    function buyTokens(
        uint256 _tokenId,
        uint256 _tokenAmount,
        uint256 _poolId,
        address _referrer
    ) external nonReentrant {
        require(
            tokenInfo[_tokenId]._tokenaddress != address(0),
            "Payment token not set"
        );
        require(_poolId == 0, "_poolId not set");

        uint256 amountTokens =
            (presalePool[_poolId].tokenPrice[_tokenId] * _tokenAmount)
                / 10 ** tokenInfo[_tokenId]._decimals;

        transferCurrency(
            tokenInfo[_tokenId]._tokenaddress,
            msg.sender,
            address(this),
            _tokenAmount
        );

        presalePool[_poolId].tokensSold += amountTokens;
        totalSold += amountTokens;
        totalRaised += _tokenAmount;

        _processPayment_pool_1(
            msg.sender,
            _tokenId,
            _tokenAmount,
            _poolId,
            _referrer
        );

        transferCurrency(token, treasuryWallet, msg.sender, amountTokens);

        emit TokensPurchased(msg.sender, amountTokens);
    }

    function buyTokensVesting(
        uint256 _tokenId,
        uint256 _tokenAmount,
        uint256 _poolId,
        address _referrer
    ) external nonReentrant {
        require(
            tokenInfo[_tokenId]._tokenaddress != address(0),
            "Payment token not set"
        );
        require(_poolId == 1, "_poolId not set");

        transferCurrency(
            tokenInfo[_tokenId]._tokenaddress,
            msg.sender,
            address(this),
            _tokenAmount
        );

        _handleVesting(
            msg.sender,
            _tokenId,
            _tokenAmount,
            _poolId,
            _referrer
        );
    }

    function releaseTokens() external nonReentrant {
        VestingSchedule storage schedule = vestingSchedules[msg.sender];

        require(schedule.immediateAmount > 0, "No tokens to release");

        uint256 releasable;

        for (uint256 i = 0; i < TotalRound; i++) {
            VestingRecord storage record = schedule.vestingRecords[i];

            if (
                block.timestamp >= record.deadline + PRESALE_ENDTIME
                    && !record.claimed
            ) {
                releasable += record.amount;
                record.claimed = true;
            }
        }

        require(releasable > 0, "No tokens are due");

        transferCurrency(token, address(this), msg.sender, releasable);

        emit TokensReleased(msg.sender, releasable);
    }

    // Views

    function getTokenStatus(
        address beneficiary
    ) external view returns (uint256 claimable, uint256 locked) {
        VestingSchedule storage schedule = vestingSchedules[beneficiary];

        uint256 _claimable;
        uint256 _locked;

        for (uint256 i = 0; i < TotalRound; i++) {
            VestingRecord storage record = schedule.vestingRecords[i];

            if (
                block.timestamp >= record.deadline + PRESALE_ENDTIME
                    && !record.claimed
            ) {
                _claimable += record.amount;
            } else if (!record.claimed) {
                _locked += record.amount;
            }
        }

        return (_claimable, _locked);
    }

    function getUserpurchase(
        address user
    ) external view returns (uint256, uint256) {
        return (userToken[user].tokenamount, userToken[user].referral);
    }

    // Owner configuration

    function setPresaleEndTime(
        uint256 _PRESALE_ENDTIME
    ) external onlyOwner {
        require(block.timestamp < _PRESALE_ENDTIME, "time short");
        PRESALE_ENDTIME = _PRESALE_ENDTIME;
    }

    function setPresaleStartTime(
        uint256 _PRESALE_START
    ) external onlyOwner {
        require(block.timestamp > _PRESALE_START, "time short");
        PRESALE_START = _PRESALE_START;
    }

    function setPaymentToken(address _tokenAddress) external onlyOwner {
        require(_tokenAddress != address(0), "Invalid token address");

        tokenInfo[nextTokenId] = PaymentToken({
            _tokenaddress: _tokenAddress,
            _decimals: IERC20Metadata(_tokenAddress).decimals()
        });

        nextTokenId++;
    }

    function setPrice(
        uint256 _poolId,
        uint256 _tokenId,
        uint256 _price
    ) external onlyOwner {
        presalePool[_poolId].tokenPrice[_tokenId] = _price;
    }

    function setTreasuryWallet(
        address _newTreasuryWallet
    ) external onlyOwner {
        require(
            _newTreasuryWallet != address(0),
            "Invalid treasury wallet address"
        );

        treasuryWallet = _newTreasuryWallet;
    }

    function setTaxWalletA(address _taxwalletA) external onlyOwner {
        require(
            _taxwalletA != address(0),
            "Invalid _taxwalletA wallet address"
        );

        taxwalletA = _taxwalletA;
    }

    function setTaxWalletB(address _taxwalletB) external onlyOwner {
        require(
            _taxwalletB != address(0),
            "Invalid _taxwalletB wallet address"
        );

        taxwalletB = _taxwalletB;
    }

    function setRefferTokenPercentage(
        uint256 _poolId,
        uint256 value
    ) external onlyOwner {
        refferTokenPercentage[_poolId] = value;
    }

    function setRefferUSDTPercentage(
        uint256 _poolId,
        uint256 value
    ) external onlyOwner {
        refferUSDTPercentage[_poolId] = value;
    }

    function setWhiteListedUser(
        uint256 _poolId,
        address _user,
        uint256 _percentage,
        bool _isWhiteListed,
        uint256 _percentageusdt
    ) external onlyOwner {
        WhiteListedUser[_poolId][_user] = WhiteListedUsers({
            Percentage: _percentage,
            isWhiteListed: _isWhiteListed,
            usdtPercentage: _percentageusdt
        });
    }

    function setWhiteListedTaxUser(
        uint256 _poolId,
        address _user,
        bool value
    ) external onlyOwner {
        WhiteListedTaxUser[_poolId][_user] = value;
    }

    function withdrawEther(uint256 amount) external onlyOwner {
        payable(owner()).transfer(amount);
    }

    // Vesting

    function _handleVesting(
        address buyer,
        uint256 _tokenId,
        uint256 _tokenAmount,
        uint256 _poolId,
        address _referrer
    ) internal {
        uint256 amountTokens =
            (presalePool[_poolId].tokenPrice[_tokenId] * _tokenAmount)
                / 10 ** tokenInfo[_tokenId]._decimals;

        uint256 immediateAmount = (amountTokens * 10) / 100;
        VestingSchedule storage schedule = vestingSchedules[buyer];

        schedule.immediateAmount += immediateAmount;
        presalePool[_poolId].tokensSold += amountTokens;
        totalSold += amountTokens;
        totalRaised += _tokenAmount;

        _processPayment_pool_2(
            msg.sender,
            _tokenId,
            _tokenAmount,
            amountTokens,
            _poolId,
            _referrer
        );

        for (uint256 i = 0; i < TotalRound; i++) {
            schedule.vestingRecords[i] = VestingRecord({
                amount: (amountTokens * RoundVestingPercentage[i]) / 100,
                deadline: roundDeadline[i],
                claimed: false
            });
        }

        transferCurrency(token, treasuryWallet, buyer, immediateAmount);

        emit TokensPurchased(buyer, amountTokens);
    }

    // Payment distribution

    function _processPayment_pool_1(
        address _buyer,
        uint256 _tokenId,
        uint256 _tokenAmount,
        uint256 _poolId,
        address _referrer
    ) internal {
        uint256 _amount;
        uint256 _referrerAmount;

        if (_referrer == address(0)) {
            _amount = _tokenAmount;
        } else {
            if (WhiteListedUser[_poolId][_referrer].isWhiteListed) {
                _referrerAmount = (
                    _tokenAmount * WhiteListedUser[_poolId][_referrer].Percentage
                ) / 100;
            } else {
                _referrerAmount =
                    (_tokenAmount * refferUSDTPercentage[_poolId]) / 100;
            }

            _amount = _tokenAmount - _referrerAmount;

            transferCurrency(
                tokenInfo[_tokenId]._tokenaddress,
                address(this),
                _referrer,
                _referrerAmount
            );
        }

        if (!WhiteListedTaxUser[_poolId][_buyer]) {
            uint256 _tax1 = (_amount * 6) / 100;
            uint256 _tax2 = (_amount * 14) / 100;

            _amount = _amount - (_tax1 + _tax2);

            transferCurrency(
                tokenInfo[_tokenId]._tokenaddress,
                address(this),
                taxwalletA,
                _tax1
            );

            transferCurrency(
                tokenInfo[_tokenId]._tokenaddress,
                address(this),
                taxwalletA,
                _tax2
            );
        }

        transferCurrency(
            tokenInfo[_tokenId]._tokenaddress,
            address(this),
            treasuryWallet,
            _amount
        );
    }

    function _processPayment_pool_2(
        address _buyer,
        uint256 _tokenId,
        uint256 _tokenAmount,
        uint256 _amountTokens,
        uint256 _poolId,
        address _referrer
    ) internal {
        uint256 _amount;
        uint256 _referrerAmount;
        uint256 _reffer_usdt;
        uint256 _referrerImmediateAmount;

        if (_referrer == address(0)) {
            _amount = _tokenAmount;
        } else {
            if (WhiteListedUser[_poolId][_referrer].isWhiteListed) {
                _referrerAmount = (
                    _amountTokens
                        * WhiteListedUser[_poolId][_referrer].Percentage
                ) / 100;

                _reffer_usdt = (
                    _tokenAmount
                        * WhiteListedUser[_poolId][_referrer].usdtPercentage
                ) / 100;
            } else {
                _referrerAmount =
                    (_amountTokens * refferTokenPercentage[_poolId]) / 100;

                _reffer_usdt =
                    (_tokenAmount * refferUSDTPercentage[_poolId]) / 100;
            }

            _amount = _tokenAmount - _reffer_usdt;
            _referrerImmediateAmount = (_referrerAmount * 10) / 100;

            VestingSchedule storage referrerSchedule =
                vestingSchedules[_referrer];

            if (referrerSchedule.vestingRecords[0].amount == 0) {
                for (uint256 i = 0; i < TotalRound; i++) {
                    referrerSchedule.vestingRecords[i] = VestingRecord({
                        amount: (
                            _referrerAmount * RoundVestingPercentage[i]
                        ) / 100,
                        deadline: roundDeadline[i],
                        claimed: false
                    });
                }
            } else {
                for (uint256 i = 0; i < TotalRound; i++) {
                    referrerSchedule.vestingRecords[i].amount += (
                        _referrerAmount * RoundVestingPercentage[i]
                    ) / 100;
                }
            }

            transferCurrency(
                token,
                treasuryWallet,
                _referrer,
                _referrerImmediateAmount
            );

            transferCurrency(
                tokenInfo[_tokenId]._tokenaddress,
                address(this),
                _referrer,
                _reffer_usdt
            );
        }

        if (!WhiteListedTaxUser[_poolId][_buyer]) {
            uint256 _tax1 = (_amount * 6) / 100;
            uint256 _tax2 = (_amount * 14) / 100;

            _amount = _amount - (_tax1 + _tax2);

            transferCurrency(
                tokenInfo[_tokenId]._tokenaddress,
                address(this),
                taxwalletA,
                _tax1
            );

            transferCurrency(
                tokenInfo[_tokenId]._tokenaddress,
                address(this),
                taxwalletA,
                _tax2
            );
        }

        transferCurrency(
            tokenInfo[_tokenId]._tokenaddress,
            msg.sender,
            treasuryWallet,
            _amount
        );
    }

    // Retained from the original contract; neither helper is currently called.
    function _processPayment_pool_1_cross(
        uint256 _amount,
        uint256 _tokenId,
        address _user
    ) internal {
        transferCurrency(
            tokenInfo[_tokenId]._tokenaddress,
            address(this),
            _user,
            _amount
        );
    }

    function _processPayment_pool_2_cross(
        uint256 _amount,
        uint256 _tokenAmount,
        address _user,
        uint256 _poolId,
        address _referrer
    ) internal {
        uint256 immediateAmount = (_amount * 10) / 100;
        uint256 _referrerAmount;

        VestingSchedule storage schedule = vestingSchedules[_user];

        schedule.immediateAmount += immediateAmount;
        presalePool[_poolId].tokensSold += _amount;
        totalSold += _amount;
        totalRaised += _tokenAmount;

        for (uint256 i = 0; i < TotalRound; i++) {
            schedule.vestingRecords[i] = VestingRecord({
                amount: (_amount * RoundVestingPercentage[i]) / 100,
                deadline: roundDeadline[i],
                claimed: false
            });
        }

        transferCurrency(token, treasuryWallet, _user, immediateAmount);

        if (_referrer != address(0)) {
            if (WhiteListedUser[_poolId][_referrer].isWhiteListed) {
                _referrerAmount = (
                    _amount * WhiteListedUser[_poolId][_referrer].Percentage
                ) / 100;
            } else {
                _referrerAmount =
                    (_amount * refferTokenPercentage[_poolId]) / 100;
            }
        }

        uint256 _referrerTokens = (_referrerAmount * 10) / 100;
        VestingSchedule storage referrerSchedule = vestingSchedules[_referrer];

        if (referrerSchedule.vestingRecords[0].amount == 0) {
            for (uint256 i = 0; i < TotalRound; i++) {
                referrerSchedule.vestingRecords[i] = VestingRecord({
                    amount: (_referrerAmount * RoundVestingPercentage[i]) / 100,
                    deadline: roundDeadline[i],
                    claimed: false
                });
            }
        } else {
            for (uint256 i = 0; i < TotalRound; i++) {
                referrerSchedule.vestingRecords[i].amount += (
                    _referrerAmount * RoundVestingPercentage[i]
                ) / 100;
            }
        }

        transferCurrency(token, treasuryWallet, _referrer, _referrerTokens);
    }

    // Token transfers

    function transferCurrency(
        address _currency,
        address _from,
        address _to,
        uint256 _amount
    ) internal {
        if (_amount == 0) {
            return;
        }

        safeTransferERC20(_currency, _from, _to, _amount);
    }

    function safeTransferERC20(
        address _currency,
        address _from,
        address _to,
        uint256 _amount
    ) internal {
        if (_from == _to) {
            return;
        }

        if (_from == address(this)) {
            IERC20(_currency).safeTransfer(_to, _amount);
        } else {
            IERC20(_currency).safeTransferFrom(_from, _to, _amount);
        }
    }

    receive() external payable {}
}