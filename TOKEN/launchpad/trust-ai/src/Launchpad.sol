// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from
    "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {ReentrancyGuard} from
    "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title Launchpad
 * @notice Manages token presales, purchases, vesting, refunds, and withdrawals.
 * @dev Formatted version of the supplied contract. Requires OpenZeppelin v5.
 *      This contract has not been audited and is not production-ready.
 */
contract Launchpad is ReentrancyGuard, Ownable {
    // -------------------------------------------------------------------------
    // Types
    // -------------------------------------------------------------------------

    enum LaunchpadStatus {
        Pending,
        Approved,
        Rejected,
        Ended
    }

    struct PresaleTokenInfo {
        uint256 tokenPrice;
        uint256 totalTokensSold;
        uint256 totalUSDTPurchases;
        address paymentToken;
        uint256 paymentTokenDecimals;
    }

    struct VestingInfo {
        uint256 vestingCycleBps;
        uint256 vestingCycle;
        uint256 tgeTimestamp;
        uint256 tgePercentageBps;
    }

    struct PresaleDetails {
        address owner;
        uint256 totalPaid;
        uint256 totalTokensOffered;
        uint256 minBuy;
        uint256 maxBuy;
        uint256 presaleStartTime;
        uint256 presaleEndTime;
    }

    struct LaunchpadSetting {
        LaunchpadStatus status;
        bool isPaused;
        uint256 feePercentage;
        bool withdrawn;
        bool isRefund;
        uint256 refundEndTime;
    }

    struct UserDetails {
        address token;
        address owner;
        uint256 tokensPurchased;
        uint256 amountSpent;
        uint256 lockDate;
        uint256 tgeDate;
        uint256 tgeBps;
        uint256 cycle;
        uint256 cycleBps;
        uint256 unlockedAmount;
    }

    struct LaunchpadParams {
        address tokenAddress;
        uint256 tokenPrice;
        address paymentToken;
        uint256 vestingCycleBps;
        uint256 vestingCycle;
        uint256 tgeTimestamp;
        uint256 tgePercentageBps;
        uint256 presaleStartTime;
        uint256 presaleEndTime;
        uint256 minBuy;
        uint256 maxBuy;
        uint256 totalTokensOffered;
    }

    struct Permissions {
        bool canChangeFeesTakes;
        bool canManageRefunds;
        bool canEditTokenPrice;
        bool canSetPaymentToken;
        bool canConfigureVesting;
        bool canSetMinMaxBuy;
        bool canSetPresaleTime;
        bool canSetTotalTokensOffered;
        bool canPauseLaunchpad;
        bool canApproveLaunchpad;
        bool canRejectLaunchpad;
        bool canSetGlobalFee;
        bool canSetLaunchpadFee;
    }

    struct AdminInfo {
        string displayName;
        bool isEnabled;
    }

    // -------------------------------------------------------------------------
    // State
    // -------------------------------------------------------------------------

    address public feeCollector;
    uint256 public globalFeeBps = 500;
    uint256 public totalLaunched;

    mapping(address => LaunchpadSetting) public launchpadSettings;
    mapping(address => PresaleTokenInfo) public presaleTokenInfo;
    mapping(address => PresaleDetails) public presaleRecords;
    mapping(address => VestingInfo) public presaleVestingInfo;

    mapping(address => uint256) private userPurchasesIndex;
    mapping(address => mapping(uint256 => UserDetails)) public userDetails;

    mapping(address => Permissions) public adminPermissions;
    mapping(address => AdminInfo) public admins;

    // -------------------------------------------------------------------------
    // Events
    // -------------------------------------------------------------------------

    event LaunchpadAdded(
        address indexed owner,
        address indexed tokenAddress,
        uint256 tokenPrice,
        address paymentToken,
        uint256 vestingCycleBps,
        uint256 vestingCycle,
        uint256 tgeTimestamp,
        uint256 tgePercentageBps,
        uint256 presaleStartTime,
        uint256 presaleEndTime,
        uint256 minBuy,
        uint256 maxBuy,
        uint256 totalTokensOffered
    );

    event UserDetailsUpdated(
        address indexed buyer,
        address indexed token,
        uint256 tokensPurchased,
        uint256 amountSpent,
        uint256 purchaseIndex,
        uint256 lockDate,
        uint256 tgeDate,
        uint256 tgeBps,
        uint256 cycle,
        uint256 cycleBps
    );

    event TokensRefunded(
        uint256 Id,
        address indexed user,
        address indexed token,
        uint256 amountRefunded,
        uint256 tokensRefunded
    );

    event LaunchpadPaused(address indexed token, bool isPaused);
    event LaunchpadApproval(address indexed token, LaunchpadStatus status);
    event TokenPriceUpdated(address indexed token, uint256 newPrice);
    event PaymentTokenUpdated(address indexed token, address newToken);

    event TGEUpdated(
        address indexed token,
        uint256 newTimestamp,
        uint256 newPercentage
    );

    event VestingCycleUpdated(
        address indexed token,
        uint256 newCycleBps,
        uint256 newCycleDuration
    );

    event MinMaxBuyUpdated(
        address indexed token,
        uint256 minBuy,
        uint256 maxBuy
    );

    event PresaleTimeUpdated(
        address indexed token,
        uint256 startTime,
        uint256 endTime
    );

    event TotalTokensOfferedUpdated(
        address indexed token,
        uint256 totalTokens
    );

    event TokensClaimed(
        address indexed claimer,
        uint256 lockId,
        uint256 amount,
        uint256 nextClaimTimestamp
    );

    event RoleUpdated(
        address indexed admin,
        string adminName,
        bool isAdded
    );

    event RefundEndTimeUpdated(address indexed token, uint256 newEndTime);
    event RefundStatusUpdated(address indexed token, bool isRefund);

    // -------------------------------------------------------------------------
    // Constructor and modifier
    // -------------------------------------------------------------------------

    constructor(address _mainOwner) Ownable(_mainOwner) {
        feeCollector = _mainOwner;
    }

    modifier isAdmin() {
        require(admins[msg.sender].isEnabled, "Caller is not the admin");
        _;
    }

    // -------------------------------------------------------------------------
    // Admin management
    // -------------------------------------------------------------------------

    function addAdmin(
        address _admin,
        string memory _displayName,
        Permissions calldata _data
    ) external onlyOwner {
        require(_admin != address(0), "Invalid admin address");
        require(!admins[_admin].isEnabled, "Admin already exists");

        admins[_admin] = AdminInfo({
            displayName: _displayName,
            isEnabled: true
        });
        adminPermissions[_admin] = _data;

        emit RoleUpdated(_admin, _displayName, true);
    }

    function removeAdmin(address _admin) external onlyOwner {
        require(_admin != address(0), "Invalid admin address");
        require(admins[_admin].isEnabled, "Admin already exists");

        admins[_admin].isEnabled = false;

        emit RoleUpdated(_admin, admins[_admin].displayName, false);
    }

    function updateAdminPermissions(
        address _admin,
        Permissions calldata _data
    ) external onlyOwner {
        require(_admin != address(0), "Invalid admin address");
        require(admins[_admin].isEnabled, "Admin does not exist");

        adminPermissions[_admin] = _data;
    }

    function getAdminPermissions(
        address user
    ) external view returns (Permissions memory) {
        return adminPermissions[user];
    }

    // -------------------------------------------------------------------------
    // Fee configuration
    // -------------------------------------------------------------------------

    function changeFeesTakes(address newFeesTakes) external isAdmin {
        require(
            adminPermissions[msg.sender].canChangeFeesTakes,
            "No permission for canChangeFeesTakes"
        );
        require(newFeesTakes != address(0), "New address cannot be zero");

        feeCollector = newFeesTakes;
    }

    function setGlobalFee(uint256 _newFeeBps) external isAdmin {
        require(
            adminPermissions[msg.sender].canSetGlobalFee,
            "No permission for canSetGlobalFee"
        );
        require(_newFeeBps <= 10_000, "Fee cannot exceed 100%");

        globalFeeBps = _newFeeBps;
    }

    function setLaunchpadFee(
        address _token,
        uint256 _feePercentage
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canSetLaunchpadFee,
            "No permission for canSetLaunchpadFee"
        );
        require(_token != address(0), "Invalid token address");
        require(
            launchpadSettings[_token].feePercentage > 0,
            "Launchpad does not exist"
        );
        require(_feePercentage <= 10_000, "Fee percentage too high");

        launchpadSettings[_token].feePercentage = _feePercentage;
    }

    // -------------------------------------------------------------------------
    // Refund configuration
    // -------------------------------------------------------------------------

    function updateRefundEndTime(
        address _token,
        uint256 _newEndTime
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canManageRefunds,
            "No permission for canManageRefunds"
        );

        launchpadSettings[_token].refundEndTime = _newEndTime;

        emit RefundEndTimeUpdated(_token, _newEndTime);
    }

    function setRefundStatus(
        address _token,
        bool _isRefund
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canManageRefunds,
            "No permission for canManageRefunds"
        );

        launchpadSettings[_token].isRefund = _isRefund;

        emit RefundStatusUpdated(_token, _isRefund);
    }

    // -------------------------------------------------------------------------
    // Presale configuration
    // -------------------------------------------------------------------------

    function setTokenPrice(
        address _tokenAddress,
        uint256 _newPrice
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canEditTokenPrice,
            "No permission for canEditTokenPrice"
        );

        presaleTokenInfo[_tokenAddress].tokenPrice = _newPrice;

        emit TokenPriceUpdated(_tokenAddress, _newPrice);
    }

    function setPaymentToken(
        address _tokenAddress,
        address _newToken
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canSetPaymentToken,
            "No permission for canSetPaymentToken"
        );

        uint256 decimals = IERC20Metadata(_newToken).decimals();

        presaleTokenInfo[_tokenAddress].paymentToken = _newToken;
        presaleTokenInfo[_tokenAddress].paymentTokenDecimals = decimals;

        emit PaymentTokenUpdated(_tokenAddress, _newToken);
    }

    function setTGE(
        address _tokenAddress,
        uint256 _newTgeTimestamp,
        uint256 _newTgePercentageBps
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canConfigureVesting,
            "No permission for canConfigureVesting"
        );
        require(
            presaleRecords[_tokenAddress].presaleEndTime < _newTgeTimestamp,
            "Presale end time must be before TGE timestamp"
        );
        require(
            _newTgePercentageBps > 0 && _newTgePercentageBps < 10_000,
            "Invalid bips for TGE"
        );

        presaleVestingInfo[_tokenAddress].tgeTimestamp = _newTgeTimestamp;
        presaleVestingInfo[_tokenAddress].tgePercentageBps =
            _newTgePercentageBps;

        emit TGEUpdated(_tokenAddress, _newTgeTimestamp, _newTgePercentageBps);
    }

    function setVestingCycle(
        address _tokenAddress,
        uint256 _newVestingCycleBps,
        uint256 _newVestingCycleDuration
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canConfigureVesting,
            "No permission for canConfigureVesting"
        );
        require(
            _newVestingCycleBps > 0 && _newVestingCycleBps < 10_000,
            "Invalid bips for cycle"
        );
        require(
            presaleVestingInfo[_tokenAddress].tgePercentageBps
                + _newVestingCycleBps <= 10_000,
            "Sum of TGE bps and cycle should be less than 10000"
        );

        presaleVestingInfo[_tokenAddress].vestingCycleBps =
            _newVestingCycleBps;
        presaleVestingInfo[_tokenAddress].vestingCycle =
            _newVestingCycleDuration;

        emit VestingCycleUpdated(
            _tokenAddress,
            _newVestingCycleBps,
            _newVestingCycleDuration
        );
    }

    function setMinMaxBuy(
        address _tokenAddress,
        uint256 _minBuy,
        uint256 _maxBuy
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canSetMinMaxBuy,
            "No permission for canSetMinMaxBuy"
        );
        require(_minBuy > 0 && _maxBuy >= _minBuy, "Invalid buy limits");

        presaleRecords[_tokenAddress].minBuy = _minBuy;
        presaleRecords[_tokenAddress].maxBuy = _maxBuy;

        emit MinMaxBuyUpdated(_tokenAddress, _minBuy, _maxBuy);
    }

    function setPresaleTime(
        address _tokenAddress,
        uint256 _startTime,
        uint256 _endTime
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canSetPresaleTime,
            "No permission for canSetPresaleTime"
        );
        require(_startTime < _endTime, "Start time must be before end time");

        presaleRecords[_tokenAddress].presaleStartTime = _startTime;
        presaleRecords[_tokenAddress].presaleEndTime = _endTime;

        emit PresaleTimeUpdated(_tokenAddress, _startTime, _endTime);
    }

    function setTotalTokensOffered(
        address _tokenAddress,
        uint256 _totalTokens
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canSetTotalTokensOffered,
            "No permission for canSetTotalTokensOffered"
        );
        require(_totalTokens > 0, "Total tokens must be greater than 0");

        presaleRecords[_tokenAddress].totalTokensOffered += _totalTokens;

        transferCurrency(
            _tokenAddress,
            msg.sender,
            address(this),
            _totalTokens
        );

        emit TotalTokensOfferedUpdated(_tokenAddress, _totalTokens);
    }

    function setLaunchpadPause(
        address _token,
        bool _isPaused
    ) external isAdmin {
        require(
            adminPermissions[msg.sender].canPauseLaunchpad,
            "No permission for canPauseLaunchpad"
        );

        launchpadSettings[_token].isPaused = _isPaused;

        emit LaunchpadPaused(_token, _isPaused);
    }

    // -------------------------------------------------------------------------
    // Launchpad lifecycle
    // -------------------------------------------------------------------------

    function addLaunchpad(LaunchpadParams memory params) external {
        require(params.tokenAddress != address(0), "Token address cannot be zero");
        require(
            params.paymentToken != address(0),
            "PaymentToken address cannot be zero"
        );
        require(
            params.presaleStartTime < params.presaleEndTime,
            "Invalid presale time range"
        );
        require(params.tokenPrice > 0, "Token price must be greater than zero");
        require(
            presaleRecords[params.tokenAddress].presaleStartTime == 0,
            "Presale already exists"
        );
        require(
            params.minBuy > 0 && params.maxBuy > params.minBuy,
            "Invalid min/max buy"
        );
        require(
            params.totalTokensOffered > 0,
            "Total tokens offered must be greater than zero"
        );

        launchpadSettings[params.tokenAddress].status = LaunchpadStatus.Pending;

        uint256 paymentTokenDecimals = IERC20Metadata(params.paymentToken)
            .decimals();

        presaleTokenInfo[params.tokenAddress] = PresaleTokenInfo({
            tokenPrice: params.tokenPrice,
            totalTokensSold: 0,
            totalUSDTPurchases: 0,
            paymentToken: params.paymentToken,
            paymentTokenDecimals: paymentTokenDecimals
        });

        if (params.tgePercentageBps > 0) {
            require(
                params.presaleEndTime < params.tgeTimestamp,
                "Presale end time must be before TGE timestamp"
            );
            require(
                params.tgePercentageBps > 0
                    && params.tgePercentageBps < 10_000,
                "Invalid bips for TGE"
            );
            require(
                params.vestingCycleBps > 0 && params.vestingCycleBps < 10_000,
                "Invalid bips for cycle"
            );
            require(
                params.tgePercentageBps + params.vestingCycleBps <= 10_000,
                "Sum of TGE bps and cycle should be less than 10000"
            );

            presaleVestingInfo[params.tokenAddress] = VestingInfo({
                vestingCycleBps: params.vestingCycleBps,
                vestingCycle: params.vestingCycle,
                tgeTimestamp: params.tgeTimestamp,
                tgePercentageBps: params.tgePercentageBps
            });
        }

        presaleRecords[params.tokenAddress] = PresaleDetails({
            owner: msg.sender,
            totalPaid: 0,
            totalTokensOffered: params.totalTokensOffered,
            minBuy: params.minBuy,
            maxBuy: params.maxBuy,
            presaleStartTime: params.presaleStartTime,
            presaleEndTime: params.presaleEndTime
        });

        transferCurrency(
            params.tokenAddress,
            msg.sender,
            address(this),
            params.totalTokensOffered
        );

        totalLaunched++;

        emit LaunchpadAdded(
            msg.sender,
            params.tokenAddress,
            params.tokenPrice,
            params.paymentToken,
            params.vestingCycleBps,
            params.vestingCycle,
            params.tgeTimestamp,
            params.tgePercentageBps,
            params.presaleStartTime,
            params.presaleEndTime,
            params.minBuy,
            params.maxBuy,
            params.totalTokensOffered
        );
    }

    function setLaunchpadApproval(address _token) external {
        require(
            adminPermissions[msg.sender].canApproveLaunchpad,
            "No permission for canApproveLaunchpad"
        );

        launchpadSettings[_token].status = LaunchpadStatus.Approved;

        emit LaunchpadApproval(_token, LaunchpadStatus.Approved);
    }

    function rejectLaunchpadProject(address _token) external isAdmin {
        require(
            adminPermissions[msg.sender].canRejectLaunchpad,
            "No permission for canRejectLaunchpad"
        );
        require(_token != address(0), "Invalid token address");

        PresaleDetails storage presale = presaleRecords[_token];
        LaunchpadSetting storage launchpad = launchpadSettings[_token];
        uint256 totalTokensOffered = presale.totalTokensOffered;

        require(
            launchpad.status == LaunchpadStatus.Pending,
            "Can only reject pending projects"
        );
        require(presale.owner != address(0), "Presale does not exist");

        if (totalTokensOffered > 0) {
            presale.totalTokensOffered = 0;

            require(
                IERC20(_token).transfer(presale.owner, totalTokensOffered),
                "Token transfer failed"
            );
        }

        launchpad.status = LaunchpadStatus.Rejected;

        emit LaunchpadApproval(_token, LaunchpadStatus.Rejected);
    }

    // -------------------------------------------------------------------------
    // Purchases and vesting
    // -------------------------------------------------------------------------

    function buyTokens(address _token, uint256 _paymentAmount) external {
        PresaleTokenInfo storage tokenInfo = presaleTokenInfo[_token];
        PresaleDetails storage presale = presaleRecords[_token];
        VestingInfo storage vestingInfo = presaleVestingInfo[_token];
        LaunchpadSetting storage launchpad = launchpadSettings[_token];

        require(tokenInfo.tokenPrice > 0, "Invalid presale option");
        require(
            launchpad.status == LaunchpadStatus.Approved,
            "Launchpad not approved"
        );
        require(!launchpad.isPaused, "Launchpad is disabled");
        require(_paymentAmount >= presale.minBuy, "Amount below minimum limit");
        require(_paymentAmount <= presale.maxBuy, "Amount exceeds maximum limit");

        uint256 purchasedTokens = (_paymentAmount * tokenInfo.tokenPrice)
            / 10 ** tokenInfo.paymentTokenDecimals;

        tokenInfo.totalTokensSold += purchasedTokens;
        tokenInfo.totalUSDTPurchases += _paymentAmount;
        presale.totalPaid += _paymentAmount;

        transferCurrency(
            tokenInfo.paymentToken,
            msg.sender,
            address(this),
            _paymentAmount
        );

        if (vestingInfo.vestingCycleBps == 0) {
            transferCurrency(_token, address(this), msg.sender, purchasedTokens);
        }

        recordUserPurchase(
            _token,
            msg.sender,
            purchasedTokens,
            _paymentAmount,
            vestingInfo
        );
    }

    function unlock(address user, uint256 lockId) external {
        UserDetails storage userInfo = userDetails[user][lockId];
        VestingInfo storage vesting = presaleVestingInfo[userInfo.token];

        require(userInfo.tokensPurchased > 0, "Lock does not exist");
        require(userInfo.owner == msg.sender, "TRT: Invalid owner");

        uint256 withdrawable = _withdrawableTokens(userInfo);
        require(withdrawable > 0, "Nothing to unlock");

        uint256 newTotalUnlockAmount = userInfo.unlockedAmount + withdrawable;
        require(
            newTotalUnlockAmount <= userInfo.tokensPurchased,
            "Exceeds locked amount"
        );

        userInfo.unlockedAmount = newTotalUnlockAmount;

        transferCurrency(
            userInfo.token,
            address(this),
            userInfo.owner,
            withdrawable
        );

        emit TokensClaimed(
            user,
            lockId,
            withdrawable,
            block.timestamp + vesting.vestingCycle * 1 days
        );
    }

    function withdrawableTokens(
        address user,
        uint256 lockId
    ) external view returns (uint256) {
        return _withdrawableTokens(userDetails[user][lockId]);
    }

    // -------------------------------------------------------------------------
    // Refunds and withdrawals
    // -------------------------------------------------------------------------

    function requestRefund(
        address _user,
        uint256 Id
    ) external nonReentrant {
        UserDetails storage userInfo = userDetails[_user][Id];
        PresaleDetails storage presale = presaleRecords[userInfo.token];
        PresaleTokenInfo storage tokenInfo = presaleTokenInfo[userInfo.token];
        LaunchpadSetting storage launchpadSetting =
            launchpadSettings[userInfo.token];

        uint256 refundAmount = userInfo.amountSpent;
        uint256 tokensPurchased = userInfo.tokensPurchased;
        uint256 refundTokens = userInfo.cycleBps > 0
            ? userInfo.unlockedAmount
            : userInfo.tokensPurchased;

        require(launchpadSetting.isRefund, "Refunds are disabled");
        require(
            block.timestamp < launchpadSetting.refundEndTime,
            "Refunds are no longer available"
        );
        require(refundTokens > 0, "No purchase to refund");
        require(
            tokenInfo.totalUSDTPurchases >= refundAmount,
            "Invalid payment record"
        );

        presale.totalPaid -= refundAmount;
        tokenInfo.totalTokensSold -= tokensPurchased;
        tokenInfo.totalUSDTPurchases -= refundAmount;

        userInfo.tokensPurchased = 0;
        userInfo.amountSpent = 0;

        if (refundAmount > 0) {
            transferCurrency(
                tokenInfo.paymentToken,
                address(this),
                msg.sender,
                refundAmount
            );
        }

        if (refundTokens > 0) {
            transferCurrency(
                userInfo.token,
                msg.sender,
                address(this),
                refundTokens
            );
        }

        emit TokensRefunded(
            Id,
            msg.sender,
            userInfo.token,
            refundAmount,
            refundTokens
        );
    }

    function withdraw(address _token) external {
        PresaleDetails storage presale = presaleRecords[_token];
        LaunchpadSetting storage launchpad = launchpadSettings[_token];
        PresaleTokenInfo storage presaleToken = presaleTokenInfo[_token];

        require(
            block.timestamp > presale.presaleEndTime,
            "Withdrawal unavailable: Presale still active"
        );
        require(!launchpad.withdrawn, "Already withdrawn");

        uint256 feeBps = launchpad.feePercentage > 0
            ? launchpad.feePercentage
            : globalFeeBps;

        uint256 feeAmount = (presale.totalPaid * feeBps) / 10_000;
        uint256 amountToWithdraw = presale.totalPaid - feeAmount;
        uint256 unsoldTokens = presale.totalTokensOffered
            - presaleToken.totalTokensSold;

        if (amountToWithdraw > 0) {
            transferCurrency(
                presaleToken.paymentToken,
                address(this),
                presale.owner,
                amountToWithdraw
            );
        }

        if (feeAmount > 0) {
            transferCurrency(
                presaleToken.paymentToken,
                address(this),
                feeCollector,
                feeAmount
            );
        }

        if (unsoldTokens > 0) {
            transferCurrency(
                _token,
                address(this),
                presale.owner,
                unsoldTokens
            );
        }

        presale.totalPaid = 0;
        launchpad.withdrawn = true;
        launchpad.status = LaunchpadStatus.Ended;

        emit LaunchpadApproval(_token, LaunchpadStatus.Ended);
    }

    // -------------------------------------------------------------------------
    // Internal helpers
    // -------------------------------------------------------------------------

    function recordUserPurchase(
        address _token,
        address _buyer,
        uint256 _tokensPurchased,
        uint256 _paymentAmount,
        VestingInfo memory vesting
    ) internal {
        require(_tokensPurchased > 0, "Cannot lock zero tokens");

        uint256 userPurchaseCount = userPurchasesIndex[_buyer];

        userDetails[_buyer][userPurchaseCount] = UserDetails({
            token: _token,
            owner: _buyer,
            tokensPurchased: _tokensPurchased,
            amountSpent: _paymentAmount,
            lockDate: block.timestamp,
            tgeDate: vesting.tgeTimestamp,
            tgeBps: vesting.tgePercentageBps,
            cycle: vesting.vestingCycle,
            cycleBps: vesting.vestingCycleBps,
            unlockedAmount: 0
        });

        userPurchasesIndex[_buyer]++;

        emit UserDetailsUpdated(
            _buyer,
            _token,
            _tokensPurchased,
            _paymentAmount,
            userPurchaseCount,
            block.timestamp,
            vesting.tgeTimestamp,
            vesting.tgePercentageBps,
            vesting.vestingCycle,
            vesting.vestingCycleBps
        );
    }

    function transferCurrency(
        address _currency,
        address _from,
        address _to,
        uint256 _amount
    ) internal {
        if (_amount == 0 || _from == _to) {
            return;
        }

        uint256 oldRecipientBalance = IERC20(_currency).balanceOf(_to);

        if (_from == address(this)) {
            IERC20(_currency).transfer(_to, _amount);
        } else {
            IERC20(_currency).transferFrom(_from, _to, _amount);
        }

        uint256 newRecipientBalance = IERC20(_currency).balanceOf(_to);

        require(
            newRecipientBalance - oldRecipientBalance == _amount,
            "Transfer failed: Incorrect token amount received"
        );
    }

    function _withdrawableTokens(
        UserDetails memory userDetailsData
    ) internal view returns (uint256) {
        if (
            userDetailsData.tokensPurchased == 0
                || userDetailsData.unlockedAmount >= userDetailsData.tokensPurchased
                || block.timestamp < userDetailsData.tgeDate
                || userDetailsData.cycle == 0
        ) {
            return 0;
        }

        uint256 tgeReleaseAmount =
            (userDetailsData.tokensPurchased * userDetailsData.tgeBps) / 10_000;

        uint256 cycleReleaseAmount =
            (userDetailsData.tokensPurchased * userDetailsData.cycleBps) / 10_000;

        uint256 currentTotal = (
            (block.timestamp - userDetailsData.tgeDate) / userDetailsData.cycle
        ) * cycleReleaseAmount + tgeReleaseAmount;

        return currentTotal > userDetailsData.tokensPurchased
            ? userDetailsData.tokensPurchased - userDetailsData.unlockedAmount
            : currentTotal - userDetailsData.unlockedAmount;
    }
}
