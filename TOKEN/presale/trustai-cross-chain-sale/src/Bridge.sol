// SPDX-License-Identifier: MIT

pragma solidity ^0.8.22;
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {OApp, MessagingFee, Origin} from "@layerzerolabs/lz-evm-oapp-v2/contracts/oapp/OApp.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract TOKENBRIDGE is OApp {
    using SafeERC20 for IERC20;
    address public token;
    address public treasuryWallet;

    event TokenSent(address indexed user, uint256 amount);
    event TokenReceived(address indexed user, uint256 amount);

    constructor(
        address _endpoint,
        address _owner,
        address _token,
        address _treasuryWallet
    ) OApp(_endpoint, _owner) Ownable(_owner) {
        token = _token;
        treasuryWallet = _treasuryWallet;
    }

    function sendToken(
        uint32 _dstEid,
        uint256 _amount,
        bytes calldata _options
    ) external payable {
        require(_amount > 0, "Amount must be greater than 0");
        transferCurrency(token, msg.sender, treasuryWallet, _amount);
        bytes memory _payload = abi.encode(_amount, msg.sender);
        _lzSend(
            _dstEid,
            _payload,
            _options,
            MessagingFee(msg.value, 0),
            payable(msg.sender)
        );
        emit TokenSent(msg.sender, _amount);
    }

    function _lzReceive(
        Origin calldata,
        bytes32,
        bytes calldata payload,
        address,
        bytes calldata
    ) internal override {
        (uint256 _amount, address _user) = abi.decode(
            payload,
            (uint256, address)
        );

        transferCurrency(token, treasuryWallet, _user, _amount);
        emit TokenReceived(_user, _amount);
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

    function setTreasuryWallet(address _newTreasuryWallet) external onlyOwner {
        require(
            _newTreasuryWallet != address(0),
            "Invalid treasury wallet address"
        );
        treasuryWallet = _newTreasuryWallet;
    }

    function withdrawTokens(address _to, uint256 _amount) external onlyOwner {
        require(_to != address(0), "Invalid address");
        require(_amount > 0, "Amount must be greater than 0");
        require(
            IERC20(token).balanceOf(address(this)) >= _amount,
            "Insufficient balance"
        );
        IERC20(token).safeTransfer(_to, _amount);
    }
}
