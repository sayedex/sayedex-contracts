// SPDX-License-Identifier: MIT

pragma solidity ^0.8.22;
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {OAppReceiver, Origin} from "@layerzerolabs/lz-evm-oapp-v2/contracts/oapp/OAppReceiver.sol";
import {OAppCore} from "@layerzerolabs/lz-evm-oapp-v2/contracts/oapp/OAppCore.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract TrustAIPresale is OAppReceiver {
    using SafeERC20 for IERC20;
    address public token;
    address public treasuryWallet;

    struct Presale {
        uint256 tokenPrice;
        uint256 tokensSold;
        uint256 initialReleasePercentage;
        address paytokenaddress;
        uint8 payTokendecimals;
        uint256 lockPeriod;
        uint256 monthlyReleasePercentage;
    }

    struct Purchase {
        uint256 amount;
        uint256 remainingAmount;
        uint256 lastClaimTimestamp;
    }

    mapping(uint256 => Presale) public presalePool;
    mapping(address => mapping(uint256 => Purchase)) public purchases;

    event MessageSent(string message, uint32 dstEid);
    event TokensPurchased(
        address indexed buyer,
        uint256 amount,
        uint256 presaleOptionId
    );

    constructor(
        address _endpoint,
        address _owner,
        uint256[] memory price,
        address _token,
        address _payToken
    ) OAppCore(_endpoint, _owner) Ownable(msg.sender) {
        initializePresaleOptions(price, _payToken);
        token = _token;
        treasuryWallet = msg.sender;
    }

    function initializePresaleOptions(uint256[] memory price, address _payToken)
        internal
    {
        presalePool[0] = Presale({
            tokenPrice: price[0],
            tokensSold: 0,
            initialReleasePercentage: 10,
            paytokenaddress: _payToken,
            payTokendecimals: 18,
            lockPeriod: 30 days,
            monthlyReleasePercentage: 10
        });

        presalePool[1] = Presale({
            tokenPrice: price[1],
            tokensSold: 0,
            initialReleasePercentage: 33,
            paytokenaddress: _payToken,
            payTokendecimals: 18,
            lockPeriod: 30 days,
            monthlyReleasePercentage: 33
        });

        presalePool[2] = Presale({
            tokenPrice: price[2],
            tokensSold: 0,
            initialReleasePercentage: 100,
            paytokenaddress: _payToken,
            payTokendecimals: 18,
            lockPeriod: 0,
            monthlyReleasePercentage: 0
        });
    }

    function buyTokens(uint256 _tokenAmount, uint256 _poolId) external {
        Presale memory presale = presalePool[_poolId];
        require(presale.tokenPrice > 0, "Invalid presale option");

        transferCurrency(
            presale.paytokenaddress,
            msg.sender,
            treasuryWallet,
            _tokenAmount
        );
        _processPayment(msg.sender, _poolId, _tokenAmount);
    }

    function _processPayment(
        address _buyer,
        uint256 _poolId,
        uint256 _tokenAmount
    ) internal {
        Presale memory presale = presalePool[_poolId];
        uint256 amountTokens = (presale.tokenPrice * _tokenAmount) /
            10**presale.payTokendecimals;

        uint256 initialReleaseAmount = (amountTokens *
            presale.initialReleasePercentage) / 100;
        uint256 remainingAmount = amountTokens - initialReleaseAmount;

        if (remainingAmount > 0) {
            purchases[_buyer][_poolId] = Purchase({
                amount: amountTokens,
                remainingAmount: remainingAmount,
                lastClaimTimestamp: block.timestamp
            });
            transferCurrency(
                token,
                treasuryWallet,
                address(this),
                amountTokens
            );
            transferCurrency(
                token,
                address(this),
                _buyer,
                initialReleaseAmount
            );
        } else {
            transferCurrency(token, treasuryWallet, _buyer, amountTokens);
        }

        emit TokensPurchased(_buyer, amountTokens, _poolId);
    }

    function claimTokens(uint256 presaleOptionId) external {
        uint256 claimableAmount = getClaimableTokens(
            msg.sender,
            presaleOptionId
        );
        require(claimableAmount > 0, "No tokens to claim at this time");

        Purchase storage purchase = purchases[msg.sender][presaleOptionId];
        purchase.remainingAmount -= claimableAmount;
        purchase.lastClaimTimestamp = block.timestamp;

        transferCurrency(token, address(this), msg.sender, claimableAmount);
    }

    function getClaimableTokens(address user, uint256 presaleOptionId)
        public
        view
        returns (uint256)
    {
        Purchase memory purchase = purchases[user][presaleOptionId];
        if (purchase.remainingAmount == 0) {
            return 0;
        }

        Presale memory presale = presalePool[presaleOptionId];
        if (
            block.timestamp < purchase.lastClaimTimestamp + presale.lockPeriod
        ) {
            return 0;
        }

        uint256 monthsPassed = (block.timestamp - purchase.lastClaimTimestamp) /
            30 days;
        uint256 claimableAmount = (purchase.amount *
            presale.monthlyReleasePercentage *
            monthsPassed) / 100;
        if (claimableAmount > purchase.remainingAmount) {
            claimableAmount = purchase.remainingAmount;
        }

        return claimableAmount;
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

    function updatePresalePrice(uint256 presaleOptionId, uint256 newPrice)
        external
        onlyOwner
    {
        require(
            presalePool[presaleOptionId].tokenPrice > 0,
            "Invalid presale option"
        );
        require(newPrice > 0, "New price must be greater than 0");

        presalePool[presaleOptionId].tokenPrice = newPrice;
    }

    function _lzReceive(
        Origin calldata _origin,
        bytes32 _guid,
        bytes calldata payload,
        address, // Executor address as specified by the OApp.
        bytes calldata // Any extra data or options to trigger on receipt.
    ) internal override {
        (uint256 _amount, uint256 _pool, address _user) = abi.decode(
            payload,
            (uint256, uint256, address)
        );
        _processPayment(_user, _pool, _amount);
    }
}
