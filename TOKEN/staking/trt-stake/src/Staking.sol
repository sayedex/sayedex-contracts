// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract Staking is Ownable {
    using SafeERC20 for IERC20;
    address public stakingToken;
    address public rewardToken;
    uint256 public PRECISION_FACTOR;
    address public treasuryWallet;
    uint256 public lockDuration = 30 minutes;
    uint256 public duration;
    uint256 public finishAt;
    uint256 public updatedAt;
    uint256 public rewardRate;
    uint256 public rewardPerTokenStored;
    uint256 public totalSupply;

    struct Stake {
        uint256 amount;
        uint256 startTime;
        uint256 endTime;
        bool active;
    }

    mapping(address => Stake[]) public userStakes;
    mapping(address => uint256) public userTotalStaked;
    mapping(address => uint256) public rewards;
    mapping(address => mapping(uint256 => uint256))
        public userRewardPerTokenPaid;

    event Staked(
        address indexed user,
        uint256 stakeId,
        uint256 amount,
        uint256 endTime
    );
    event Withdrawn(address indexed user, uint256 stakeId, uint256 amount);

    constructor(address _stakingToken, address _rewardToken) {
        stakingToken = (_stakingToken);
        rewardToken = (_rewardToken);
        PRECISION_FACTOR = uint256(10**(uint256(30) - 18));
        duration = 5 minutes;
        treasuryWallet = msg.sender;
    }

    function updateReward(address _account, uint256 _stakeId) internal {
        userRewardPerTokenPaid[_account][_stakeId] = rewardPerTokenStored;
    }

    modifier updatePool() {
        if (block.timestamp <= updatedAt) {
            return;
        }
        rewardPerTokenStored = calcRewardPerToken();
        updatedAt = block.timestamp;
        _;
    }

    function calcRewardPerToken() public view returns (uint256) {
        if (totalSupply == 0) {
            return rewardPerTokenStored;
        }

        uint256 multiplier = _getMultiplier(updatedAt, block.timestamp);
        uint256 reward = multiplier * rewardRate;

        return rewardPerTokenStored + (reward * PRECISION_FACTOR) / totalSupply;
    }

    function stake(uint256 _amount) external updatePool {
        require(_amount > 0, "Amount cannot be zero");
        require(block.timestamp < finishAt, "Staking period has ended");

        transferCurrency(stakingToken, msg.sender, address(this), _amount);
        userStakes[msg.sender].push(
            Stake({
                amount: _amount,
                startTime: block.timestamp,
                endTime: block.timestamp + lockDuration,
                active: true
            })
        );
        userTotalStaked[msg.sender] += _amount;
        totalSupply += _amount;

        updateReward(msg.sender, userStakes[msg.sender].length - 1);

        emit Staked(
            msg.sender,
            userStakes[msg.sender].length - 1,
            _amount,
            block.timestamp + lockDuration
        );
    }

    function withdraw(uint256 _stakeId) external updatePool {
        require(_stakeId < userStakes[msg.sender].length, "Invalid stake ID");
        _processStakeWithdrawal(msg.sender, _stakeId);
        updateReward(msg.sender, _stakeId);
    }

    function _processStakeWithdrawal(address _user, uint256 _stakeId) internal {
        Stake storage stakeDetails = userStakes[_user][_stakeId];
        require(stakeDetails.active, "Stake is not active");
        require(
            block.timestamp >= stakeDetails.endTime,
            "Lockup period not over"
        );
        stakeDetails.active = false;
        uint256 reward = (stakeDetails.amount * rewardPerTokenStored) /
            PRECISION_FACTOR;

        if (reward > 0) {
            transferCurrency(rewardToken, treasuryWallet, _user, reward);
        }

        if (stakeDetails.amount > 0) {
            transferCurrency(
                stakingToken,
                address(this),
                _user,
                stakeDetails.amount
            );
        }

        totalSupply -= stakeDetails.amount;
        userTotalStaked[_user] -= stakeDetails.amount;
        rewards[_user] += reward;
        emit Withdrawn(_user, _stakeId, stakeDetails.amount);
    }

    function withdrawAll() external updatePool {
        uint256 totalWithdrawnAmount = 0;
        uint256 totalReward = 0;

        for (uint256 i = 0; i < userStakes[msg.sender].length; i++) {
            Stake storage stakeDetails = userStakes[msg.sender][i];
            if (
                stakeDetails.active && block.timestamp >= stakeDetails.endTime
            ) {
                stakeDetails.active = false;
                uint256 reward = (stakeDetails.amount * rewardPerTokenStored) /
                    PRECISION_FACTOR;
                totalReward += reward;

                totalWithdrawnAmount += stakeDetails.amount;

                emit Withdrawn(msg.sender, i, stakeDetails.amount);
            }
        }

        require(totalWithdrawnAmount > 0, "No stakes available to withdraw");

        if (totalReward > 0) {
            transferCurrency(
                rewardToken,
                treasuryWallet,
                msg.sender,
                totalReward
            );
        }

        if (totalWithdrawnAmount > 0) {
            transferCurrency(
                stakingToken,
                address(this),
                msg.sender,
                totalWithdrawnAmount
            );
        }

        totalSupply -= totalWithdrawnAmount;
        userTotalStaked[msg.sender] -= totalWithdrawnAmount;
        rewards[msg.sender] += totalReward;
    }

    function unlockStakeAsOwner(address _user, uint256 _stakeId)
        external
        onlyOwner
        updatePool
    {
        require(_stakeId < userStakes[_user].length, "Invalid stake ID");
        _processStakeWithdrawal(_user, _stakeId);
        updateReward(_user, _stakeId);
    }

    function withdrawAllAsOwner(address _user) external onlyOwner updatePool {
        uint256 totalWithdrawnAmount = 0;
        uint256 totalReward = 0;

        for (uint256 i = 0; i < userStakes[_user].length; i++) {
            Stake storage stakeDetails = userStakes[_user][i];
            if (
                stakeDetails.active && block.timestamp >= stakeDetails.endTime
            ) {
                stakeDetails.active = false;

                uint256 reward = (stakeDetails.amount * rewardPerTokenStored) /
                    PRECISION_FACTOR;
                totalReward += reward;

                totalWithdrawnAmount += stakeDetails.amount;

                emit Withdrawn(_user, i, stakeDetails.amount);
            }
        }

        require(totalWithdrawnAmount > 0, "No stakes available to withdraw");

        if (totalReward > 0) {
            transferCurrency(rewardToken, treasuryWallet, _user, totalReward);
        }

        if (totalWithdrawnAmount > 0) {
            transferCurrency(
                stakingToken,
                address(this),
                _user,
                totalWithdrawnAmount
            );
        }

        totalSupply -= totalWithdrawnAmount;
        userTotalStaked[_user] -= totalWithdrawnAmount;

        rewards[_user] += totalReward;
    }

    function pendingReward(address _account, uint256 _stakeId)
        external
        view
        returns (uint256)
    {
        Stake memory stakeDetails = userStakes[_account][_stakeId];
        if (block.timestamp > updatedAt && totalSupply != 0) {
            return
                (stakeDetails.amount *
                    (calcRewardPerToken() -
                        userRewardPerTokenPaid[_account][_stakeId])) /
                PRECISION_FACTOR;
        } else {
            return
                (stakeDetails.amount * rewardPerTokenStored) / PRECISION_FACTOR;
        }
    }

    function _getMultiplier(uint256 _from, uint256 _to)
        internal
        view
        returns (uint256)
    {
        if (_to <= finishAt) {
            return _to - _from;
        } else if (_from >= finishAt) {
            return 0;
        } else {
            return finishAt - _from;
        }
    }

    function setRewardsDuration(uint256 _duration) external onlyOwner {
        require(finishAt < block.timestamp, "reward duration not finished");
        duration = _duration;
    }

    function updateTreasuryWallet(address _newWallet) external onlyOwner {
        require(_newWallet != address(0), "Invalid wallet address");
        treasuryWallet = _newWallet;
    }

    function updateLockDuration(uint256 _newLockDuration) external onlyOwner {
        lockDuration = _newLockDuration;
    }

    function notifyRewardAmount(uint256 _amount) external onlyOwner {
        rewardPerTokenStored = calcRewardPerToken();

        if (block.timestamp >= finishAt) {
            rewardRate = _amount / duration;
        } else {
            uint256 remainingRewards = (finishAt - block.timestamp) *
                rewardRate;
            rewardRate = (_amount + remainingRewards) / duration;
        }
        require(rewardRate > 0, "reward rate = 0");
        finishAt = block.timestamp + duration;
        updatedAt = block.timestamp;
    }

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
}
