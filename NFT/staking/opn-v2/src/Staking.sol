// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/math/SafeMath.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";
import "@openzeppelin/contracts/token/ERC721/utils/ERC721Holder.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";

contract OPNNftStaking is Ownable, ReentrancyGuard, ERC721Holder {
    using SafeMath for uint256;
    using EnumerableSet for EnumerableSet.UintSet;
    using SafeERC20 for IERC20;

    /** Staking NFT address */
    address public _stakeNftAddress;
    /** Reward Token address */
    address public _rewardTokenAddress;
    uint256 poolDuration = 200000;

    struct UserInfo {
        EnumerableSet.UintSet stakedNfts;
        uint256 rewards;
        uint256 lastRewardBlock;
    }

    struct Pool {
        uint256 startBlock;
        uint256 endBlock;
        uint256 rewardPerBlock;
    }

    // Info of each user that stakes LP tokens.
    mapping(uint256 => mapping(address => UserInfo)) private _userInfo;
    mapping(uint256 => Pool) private _poolInfo;
    uint256 numberOfPools;

    event RewardTokenUpdated(address oldToken, address newToken);
    event RewardPerBlockUpdated(uint256 oldValue, uint256 newValue);
    event Staked(address indexed account, uint256 tokenId);
    event Withdrawn(address indexed account, uint256 tokenId);
    event Harvested(address indexed account, uint256 amount);
    event InsufficientRewardToken(
        address indexed account,
        uint256 amountNeeded,
        uint256 balance
    );
    event NewPoolAdded(uint256 startBlock, uint256 endBlock);

    constructor(
        address __stakeNftAddress,
        address __rewardTokenAddress,
        address initialOwne
    ) Ownable(initialOwne) {
        IERC20(__rewardTokenAddress).balanceOf(address(this));
        IERC721(__stakeNftAddress).balanceOf(address(this));
        _stakeNftAddress = __stakeNftAddress;
        _rewardTokenAddress = __rewardTokenAddress;
    }

    function viewUserInfo(address __account, uint256 poolIndex)
        external
        view
        returns (
            uint256[] memory stakedNfts,
            uint256 rewards,
            uint256 lastRewardBlock
        )
    {
        UserInfo storage user = _userInfo[poolIndex][__account];
        rewards = user.rewards;
        lastRewardBlock = user.lastRewardBlock;
        uint256 countNfts = user.stakedNfts.length();
        if (countNfts == 0) {
            // Return an empty array
            stakedNfts = new uint256[](0);
        } else {
            stakedNfts = new uint256[](countNfts);
            uint256 index;
            for (index = 0; index < countNfts; index++) {
                stakedNfts[index] = tokenOfOwnerByIndex(
                    __account,
                    index,
                    poolIndex
                );
            }
        }
    }

    function tokenOfOwnerByIndex(
        address __account,
        uint256 __index,
        uint256 poolIndex
    ) public view returns (uint256) {
        UserInfo storage user = _userInfo[poolIndex][__account];
        return user.stakedNfts.at(__index);
    }

    function userStakedNFTCount(address __account, uint256 poolIndex)
        public
        view
        returns (uint256)
    {
        UserInfo storage user = _userInfo[poolIndex][__account];
        return user.stakedNfts.length();
    }

    // Add a new pool with specified parameters
    function addNewPool(uint256 _rewardPerBlock) external onlyOwner {
        if (numberOfPools > 0) {
            Pool storage previousPool = _poolInfo[numberOfPools - 1];
            require(
                block.number > previousPool.endBlock,
                "Previous pool is still active"
            );
        }

        uint256 endBlock = block.number.add(poolDuration);
        Pool storage pool = _poolInfo[numberOfPools];
        pool.startBlock = block.number;
        pool.endBlock = endBlock;
        pool.rewardPerBlock = _rewardPerBlock;
        numberOfPools++;
        emit NewPoolAdded(block.number, endBlock);
    }



    function isStaked(
        address __account,
        uint256 __tokenId,
        uint256 poolIndex
    ) public view returns (bool) {
        UserInfo storage user = _userInfo[poolIndex][__account];
        return user.stakedNfts.contains(__tokenId);
    }

    function pendingRewards(address __account, uint256 poolIndex)
        public
        view
        returns (uint256)
    {
        require(poolIndex < numberOfPools, "Invalid pool index");
        Pool storage pool = _poolInfo[poolIndex];

        UserInfo storage user = _userInfo[poolIndex][__account];

        if (block.number <= pool.endBlock && block.number >= pool.startBlock) {
            uint256 fromBlock = user.lastRewardBlock < pool.startBlock
                ? pool.startBlock
                : user.lastRewardBlock;
            uint256 toBlock = block.number >= pool.endBlock ? pool.endBlock: block.number;

            if (toBlock > fromBlock) {
                uint256 amount = toBlock
                    .sub(fromBlock)
                    .mul(userStakedNFTCount(__account, poolIndex))
                    .mul(pool.rewardPerBlock);

                return user.rewards.add(amount);
            }
        }

        return user.rewards;
    }

    function stake(uint256[] memory tokenIdList, uint256 poolIndex)
        external
        nonReentrant
    {
        require(
            IERC721(_stakeNftAddress).isApprovedForAll(
                _msgSender(),
                address(this)
            ),
            "Not approve nft to staker address"
        );

        UserInfo storage user = _userInfo[poolIndex][_msgSender()];
        uint256 pendingAmount = pendingRewards(_msgSender(), poolIndex);
        if (pendingAmount > 0) {
            uint256 amountSent = safeRewardTransfer(
                _msgSender(),
                pendingAmount
            );
            user.rewards = pendingAmount.sub(amountSent);
            emit Harvested(_msgSender(), amountSent);
        }

        for (uint256 i = 0; i < tokenIdList.length; i++) {
            IERC721(_stakeNftAddress).safeTransferFrom(
                _msgSender(),
                address(this),
                tokenIdList[i]
            );

            user.stakedNfts.add(tokenIdList[i]);

            emit Staked(_msgSender(), tokenIdList[i]);
        }
        user.lastRewardBlock = block.number;
    }

    function withdraw(uint256[] memory tokenIdList, uint256 poolIndex)
        external
        nonReentrant
    {
        UserInfo storage user = _userInfo[poolIndex][_msgSender()];
        uint256 pendingAmount = pendingRewards(_msgSender(), poolIndex);
        if (pendingAmount > 0) {
            uint256 amountSent = safeRewardTransfer(
                _msgSender(),
                pendingAmount
            );
            user.rewards = pendingAmount.sub(amountSent);
            emit Harvested(_msgSender(), amountSent);
        }

        for (uint256 i = 0; i < tokenIdList.length; i++) {
            require(tokenIdList[i] > 0, "Invaild token id");

            require(
                isStaked(_msgSender(), tokenIdList[i], poolIndex),
                "Not staked this nft"
            );

            IERC721(_stakeNftAddress).safeTransferFrom(
                address(this),
                _msgSender(),
                tokenIdList[i]
            );

            user.stakedNfts.remove(tokenIdList[i]);

            emit Withdrawn(_msgSender(), tokenIdList[i]);
        }
        user.lastRewardBlock = block.number;
    }

    function safeRewardTransfer(address __to, uint256 __amount)
        internal
        returns (uint256)
    {
        uint256 balance = IERC20(_rewardTokenAddress).balanceOf(address(this));
        if (balance >= __amount) {
            IERC20(_rewardTokenAddress).safeTransfer(__to, __amount);
            return __amount;
        }

        if (balance > 0) {
            IERC20(_rewardTokenAddress).safeTransfer(__to, balance);
        }
        emit InsufficientRewardToken(__to, __amount, balance);
        return balance;
    }

    function onERC721Received(
        address,
        address,
        uint256,
        bytes memory
    ) public virtual override returns (bytes4) {
        return this.onERC721Received.selector;
    }
}
