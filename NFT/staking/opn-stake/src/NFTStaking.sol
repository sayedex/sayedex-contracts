// SPDX-License-Identifier: MIT
pragma solidity ^0.8.17;

import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC721/utils/ERC721Holder.sol";
import "./StakingState.sol";

contract NFTStaking is ERC721Holder, StakingState {
    using SafeERC20 for IERC20;

    // treasury wallet
    address public treasuryWallet;

    // Constructor function to set the rewards token and the NFT collection addresses
    constructor() {
        MaxTx = 50;
        treasuryWallet = 0x5B38Da6a701c568545dCfcB03FcB875f56beddC4;
        stakingToken = 0xd9145CCE52D386f254917e481eB44e9943F39138;
        rewardToken = 0xd8b934580fcE35a11B58C6D73aDeE468a2833fa8;
        _setStakingCondition(60,1000000000000000000);
    }

    /// @dev Mint/Transfer ERC20 rewards to the staker.
    function _mintRewards(
        address _rewardToken,
        address _staker,
        uint256 _rewards
    ) internal override {
        IERC20 rewardToken = IERC20(_rewardToken);
        require(
            rewardToken.allowance(treasuryWallet, address(this)) >= _rewards,
            "Insufficient allowance"
        );
        require(
            rewardToken.balanceOf(treasuryWallet) >= _rewards,
            "Insufficient balance"
        );
        transferCurrency(_rewardToken, treasuryWallet, _staker, _rewards);
    }

    /// @dev Transfers a given amount of currency.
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

    // @dev Transfer `amount` of ERC20 token from `from` to `to`.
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

    // Function to update the treasuryWallet address
    function setTreasuryWallet(address _newTreasuryWallet) external onlyOwner {
        require(
            _newTreasuryWallet != address(0),
            "Invalid treasury wallet address"
        );
        treasuryWallet = _newTreasuryWallet;
    }

    // Receive Funds from external
    receive() external payable {
        // React to receiving ether
    }



    /*///////////////////////////////////////////////////////////////
                            Miscellaneous
    //////////////////////////////////////////////////////////////*/

    function _stakeMsgSender()
        internal
        view
        virtual
        override
        returns (address)
    {
        return _msgSender();
    }
}

