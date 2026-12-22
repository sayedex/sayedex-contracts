// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;
import "@openzeppelin/contracts/utils/math/SafeMath.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";
import "./IStaking.sol";

abstract contract StakingState is IStaking, ReentrancyGuard, Ownable {
    using EnumerableSet for EnumerableSet.UintSet;
    // Staker user info
    struct Staker {
        // Amount of tokens staked by the staker
        uint256 amountStaked;
        // Staked token ids
        EnumerableSet.UintSet stakedTokens;
        // Last time of the rewards were calculated for this user
        uint256 timeOfLastUpdate;
        // Calculated, but unclaimed rewards for the User. The rewards are
        uint256 unclaimedRewards;
        uint256 conditionIdOflastUpdate;
    }

   

    ///@dev Mapping from condition Id to staking condition.
    mapping(uint256 => StakingCondition) private stakingConditions;

    // Mapping of User Address to Staker info
    mapping(address => Staker) private  stakers;

    /// @dev Mapping from staked token-id to staker address.
    mapping(uint256 => address) public stakerAddress;

    // Max tx limit
    uint256 public MaxTx;

    ///@dev Next staking condition Id. Tracks number of conditon updates so far.
    uint256 private nextConditionId;

    // staking nft 
    address public stakingToken;

    // reward token address 
    address public rewardToken;

    // total Staked
    uint256 public totalStaked;

    /*///////////////////////////////////////////////////////////////
                        External/Public Functions
    //////////////////////////////////////////////////////////////*/

    /**
     *  @notice    Stake ERC721 Tokens.
     *
     *  @dev       See {_stake}. Override that to implement custom logic.
     *
     *  @param _tokenIds    List of tokens to stake.
     */
    function stake( uint256[] calldata _tokenIds)
        external
        nonReentrant
    {
        _stake(_tokenIds);
    }

    /**
     *  @notice    Withdraw staked tokens.
     *
     *  @dev       See {_withdraw}. Override that to implement custom logic.
     *
     *  @param _tokenIds    List of tokens to withdraw.
     */
    function withdraw(uint256[] calldata _tokenIds)
        external
        nonReentrant
    {
        _withdraw(_tokenIds);
    }

    /**
     *  @notice    Claim accumulated rewards.
     *
     *  @dev       See {_claimRewards}. Override that to implement custom logic.
     *             See {_calculateRewards} for reward-calculation logic.
     */
    function claimRewards() external nonReentrant {
        _claimRewards();
    }

    // Function to update MaxTx
    function updateMaxTx(uint256 _newMaxTx) external onlyOwner {
        require(_newMaxTx != 0, "New MaxTx must be greater than zero");
        MaxTx = _newMaxTx;
    }

    /**
     *  @notice  Set time unit. Set as a number of seconds.
     *           Could be specified as -- x * 1 hours, x * 1 days, etc.
     *
     *  @dev     Only admin/authorized-account can call it.
     *
     *
     *  @param _timeUnit    New time unit.
     */
    function setTimeUnit( uint256 _timeUnit) external onlyOwner {
        StakingCondition memory condition = stakingConditions[nextConditionId - 1];
        require(_timeUnit != condition.timeUnit, "Time-unit unchanged.");

        _setStakingCondition(_timeUnit, condition.rewardsPerUnitTime);

       emit UpdatedTimeUnit(condition.timeUnit, _timeUnit);
    }

    /**
     *  @notice  Set rewards per unit of time.
     *           Interpreted as x rewards per second/per day/etc based on time-unit.
     *
     *  @dev     Only admin/authorized-account can call it.
     *
     *
     *  @param _rewardsPerUnitTime    New rewards per unit time.
     */
      function setRewardsPerUnitTime(uint256 _rewardsPerUnitTime) external virtual {
    
        StakingCondition memory condition = stakingConditions[nextConditionId - 1];
        require(_rewardsPerUnitTime != condition.rewardsPerUnitTime, "Reward unchanged.");

        _setStakingCondition(condition.timeUnit, _rewardsPerUnitTime);

        emit UpdatedRewardsPerUnitTime(condition.rewardsPerUnitTime, _rewardsPerUnitTime);
    }


    function getTimeUnit()
        public
        view
        returns (uint256 _timeUnit)
    {

        _timeUnit = stakingConditions[nextConditionId - 1].timeUnit;
    }

    function getRewardsPerUnitTime()
        public
        view
        returns (uint256 _rewardsPerUnitTime)
    {

        _rewardsPerUnitTime = stakingConditions[nextConditionId - 1]
            .rewardsPerUnitTime;
    }

    // @dev get Reward amd reward time

    function getPoolinfo()
        public
        view
        returns (
            uint256 _timeUnit,
            uint256 _rewardsPerUnitTime,
            uint256 _totalStaked
        )
    {
    
        _timeUnit = stakingConditions[nextConditionId - 1].timeUnit;
        _rewardsPerUnitTime = stakingConditions[nextConditionId - 1]
            .rewardsPerUnitTime;
        _totalStaked = totalStaked;
    }

     /// @dev Set staking conditions.
    function _setStakingCondition(uint256 _timeUnit, uint256 _rewardsPerUnitTime) internal virtual {
        require(_timeUnit != 0, "time-unit can't be 0");
        uint256 conditionId = nextConditionId;
        nextConditionId += 1;

        stakingConditions[conditionId] = StakingCondition({
            timeUnit: _timeUnit,
            rewardsPerUnitTime: _rewardsPerUnitTime,
            startTimestamp: block.timestamp,
            endTimestamp: 0
        });

        if (conditionId > 0) {
            stakingConditions[conditionId - 1].endTimestamp = block.timestamp;
        }
    }



    // If address already has ERC721 Token/s staked, calculate the rewards.
    // Increment the amountStaked and map _stakeMsgSender() to the Token Ids of the staked
    // Token to later send back on withdrawal. Finally give timeOfLastUpdate the
    // value of now.
    function _stake(uint256[] memory _tokenIds)
        internal
        virtual
    {
        uint256 len = _tokenIds.length;
        require(len != 0, "Staking 0 tokens");
        require(MaxTx >= len, "max limit reached");

       address _stakingToken = stakingToken;
   
        // If wallet has tokens staked, calculate the rewards before adding the new tokens
        if (stakers[_stakeMsgSender()].amountStaked > 0) {
            _updateUnclaimedRewardsForStaker(_stakeMsgSender());
        } else {
            stakers[_stakeMsgSender()].timeOfLastUpdate = block
                .timestamp;
            stakers[_stakeMsgSender()].conditionIdOflastUpdate =
                nextConditionId -
                1;
        }

        for (uint256 i = 0; i < _tokenIds.length; i++) {
            require(
                IERC721(_stakingToken).ownerOf(_tokenIds[i]) ==
                    _stakeMsgSender() &&
                    (IERC721(_stakingToken).getApproved(_tokenIds[i]) ==
                        address(this) ||
                        IERC721(_stakingToken).isApprovedForAll(
                            _stakeMsgSender(),
                            address(this)
                        )),
                "Not owned or approved"
            );

            // Transfer the token from the wallet to the Smart contract
            IERC721(_stakingToken).safeTransferFrom(
                _stakeMsgSender(),
                address(this),
                _tokenIds[i]
            );

            // Update the mapping of the tokenId to the staker's address
            stakerAddress[_tokenIds[i]] = _stakeMsgSender();
            // Add the token to the stakedTokens array
            stakers[_stakeMsgSender()].stakedTokens.add(_tokenIds[i]);
        }
        // Increment the amount staked
        stakers[_stakeMsgSender()].amountStaked += len;
        totalStaked += len;

        // Update the timeOfLastUpdate for the staker
        stakers[_stakeMsgSender()].timeOfLastUpdate = block.timestamp;
        emit TokensStaked(_stakeMsgSender(), _tokenIds);
    }

    // Check if user has any ERC721 Tokens Staked and if they tried to withdraw,
    // calculate the rewards and store them in the unclaimedRewards
    // decrement the amountStaked of the user and transfer the ERC721 token back to them
    function _withdraw(uint256[] memory _tokenIds)
        internal
        virtual
    {
        address _stakingToken = stakingToken;
    
        uint256 _amountStaked = stakers[_stakeMsgSender()].amountStaked;
        uint256 len = _tokenIds.length;
        require(MaxTx >= len, "max limit reached");
        require(len != 0, "Withdrawing 0 tokens");
        require(_amountStaked >= len, "Withdrawing more than staked");

        // Wallet must own the token they are trying to withdraw
        for (uint256 i = 0; i < _tokenIds.length; i++) {
            require(
                stakerAddress[_tokenIds[i]] == _stakeMsgSender(),
                "You don't own these tokens!"
            );
        }
        _updateUnclaimedRewardsForStaker( _stakeMsgSender());

        // Decrement the amount staked
        stakers[_stakeMsgSender()].amountStaked -= len;
        totalStaked -= len;

        for (uint256 i = 0; i < _tokenIds.length; i++) {
            stakers[_stakeMsgSender()].stakedTokens.remove(
                _tokenIds[i]
            );
            // Update the mapping of the tokenId to the be address(0) to indicate that the token is no longer staked
            stakerAddress[_tokenIds[i]] = address(0);

            // Transfer the token back to the withdrawer
            IERC721(_stakingToken).safeTransferFrom(
                address(this),
                _stakeMsgSender(),
                _tokenIds[i]
            );
        }
        emit TokensWithdrawn(_stakeMsgSender(), _tokenIds);
    }

    // Calculate rewards for the _stakeMsgSender(), check if there are any rewards
    // claim, set unclaimedRewards to 0 and transfer the ERC20 Reward token
    // to the user.
    function _claimRewards() internal virtual {

        address _rewardToken = rewardToken;
        uint256 rewards = stakers[_stakeMsgSender()].unclaimedRewards +
            _calculateRewards( _stakeMsgSender());

        require(rewards != 0, "No rewards");

        stakers[_stakeMsgSender()].timeOfLastUpdate = block.timestamp;
        stakers[_stakeMsgSender()].unclaimedRewards = 0;
        stakers[_stakeMsgSender()].conditionIdOflastUpdate =
            nextConditionId -
            1;
        _mintRewards(_rewardToken, _stakeMsgSender(), rewards);
        emit RewardsClaimed(_stakeMsgSender(), rewards);
    }

    /// @dev Update unclaimed rewards for a users. Called for every state change for a user.
    function _updateUnclaimedRewardsForStaker( address _staker)
        internal
        virtual
    {
     
        uint256 rewards = _calculateRewards( _staker);
        stakers[_staker].unclaimedRewards += rewards;
        stakers[_staker].timeOfLastUpdate = block.timestamp;
        stakers[_staker].conditionIdOflastUpdate =
            nextConditionId -
            1;
    }

    /// @dev Calculate rewards for a staker.
    function _calculateRewards( address _staker)
        internal
        view
        virtual
        returns (uint256 _rewards)
    {
        Staker storage staker = stakers[_staker];
        uint256 _stakerConditionId = staker.conditionIdOflastUpdate;
        uint256 _nextConditionId = nextConditionId;
        for (uint256 i = _stakerConditionId; i < _nextConditionId; i += 1) {
            StakingCondition memory condition = stakingConditions[i];

            uint256 startTime = i != _stakerConditionId
                ? condition.startTimestamp
                : staker.timeOfLastUpdate;
            uint256 endTime = condition.endTimestamp != 0
                ? condition.endTimestamp
                : block.timestamp;

            (bool noOverflowProduct, uint256 rewardsProduct) = SafeMath.tryMul(
                (endTime - startTime) * staker.amountStaked,
                condition.rewardsPerUnitTime
            );
            (bool noOverflowSum, uint256 rewardsSum) = SafeMath.tryAdd(
                _rewards,
                rewardsProduct / condition.timeUnit
            );

            _rewards = noOverflowProduct && noOverflowSum
                ? rewardsSum
                : _rewards;
        }
    }

    /// @dev View available rewards for a user.
    function availableRewards( address _user)
        public
        view
        returns (uint256 _rewards)
    {
        if (stakers[_user].amountStaked == 0) {
            _rewards = stakers[_user].unclaimedRewards;
        } else {
            _rewards =
                stakers[_user].unclaimedRewards +
                _calculateRewards(_user);
        }
    }

    // Function to get staker information  address
    function getStakerInfo(address _stakerAddress)
        external
        view
        returns (
            uint256 _totalStaked,
            uint256 _conditionid,
            uint256 _timeOfLastUpdate,
            uint256 _unclaimedRewards
        )
    {
        Staker storage user = stakers[_stakerAddress];
        _totalStaked = user.amountStaked;
        _conditionid = user.conditionIdOflastUpdate;
        _timeOfLastUpdate = user.timeOfLastUpdate;
        _unclaimedRewards = user.unclaimedRewards;
    }

    /// @dev view user info
    function getUser(address _user)
        public
        view
        returns (uint256 _rewards, uint256 _staked)
    {
        _rewards = availableRewards( _user);
        _staked = stakers[_user].amountStaked;
    }

    /// @dev view getStakedTokens
    function getStakedTokens( address _user)
        public
        view
        returns (uint256[] memory)
    {
        Staker storage user = stakers[_user];
        if (user.amountStaked != 0) {
            uint256[] memory _stakedTokenIds = new uint256[](user.amountStaked);
            uint256 index;
            for (index = 0; index < user.amountStaked; index++) {
                _stakedTokenIds[index] = tokenOfOwnerByIndex(
                    _user,
                    index
                );
            }
            return _stakedTokenIds;
        } else {
            return new uint256[](0);
        }
    }

    function tokenOfOwnerByIndex(
        address _stakerAddress,
        uint256 __index
    ) public view returns (uint256) {
        Staker storage user = stakers[_stakerAddress];
        return user.stakedTokens.at(__index);
    }

    function isStaked(
        address _stakerAddress,
        uint256 __tokenId
    ) public view returns (bool) {
        Staker storage user = stakers[_stakerAddress];
        return user.stakedTokens.contains(__tokenId);
    }

    /*////////////////////////////////////////////////////////////////////
        Optional hooks that can be implemented in the derived contract
    ///////////////////////////////////////////////////////////////////*/

    /// @dev Exposes the ability to override the msg sender -- support ERC2771.
    function _stakeMsgSender() internal virtual returns (address) {
        return msg.sender;
    }

    /**
     *  @dev    Mint/Transfer ERC20 rewards to the staker. Must override.
     *
     *  @param _staker    Address for which to calculated rewards.
     *  @param _rewards   Amount of tokens to be given out as reward.
     *
     *  For example, override as below to mint ERC20 rewards:
     *
     * ```
     *  function _mintRewards(address _staker, uint256 _rewards) internal override {
     *
     *      TokenERC20(rewardTokenAddress).mintTo(_staker, _rewards);
     *
     *  }
     * ```
     */
    function _mintRewards(
        address _rewardToken,
        address _staker,
        uint256 _rewards
    ) internal virtual;
}
