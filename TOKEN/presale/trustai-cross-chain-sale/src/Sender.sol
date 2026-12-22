// SPDX-License-Identifier: MIT

pragma solidity ^0.8.22;
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {OAppSender, MessagingFee} from "@layerzerolabs/lz-evm-oapp-v2/contracts/oapp/OAppSender.sol";
import {OAppCore} from "@layerzerolabs/lz-evm-oapp-v2/contracts/oapp/OAppCore.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract TrustAIPresale is OAppSender {
    using SafeERC20 for IERC20;
    address public treasuryWallet;
    uint8 public mainDecimals;
    struct Presale {
        uint256 tokenPrice;
        address paytokenaddress;
        uint8 payTokendecimals;
    }
    mapping(uint256 => Presale) public presalePool;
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
        address _payToken
    ) OAppCore(_endpoint, _owner) Ownable(msg.sender) {
        initializePresaleOptions(price, _payToken);
        treasuryWallet = msg.sender;
    }

    function initializePresaleOptions(uint256[] memory price, address _payToken)
        internal
    {
        presalePool[0] = Presale({
            tokenPrice: price[0],
            paytokenaddress: _payToken,
            payTokendecimals: 18
        });

        presalePool[1] = Presale({
            tokenPrice: price[1],
            paytokenaddress: _payToken,
            payTokendecimals: 18
        });

        presalePool[2] = Presale({
            tokenPrice: price[2],
            paytokenaddress: _payToken,
            payTokendecimals: 18
        });
    }

    function quote(
        uint32 _dstEid,
        uint256 _tokenAmount,
        uint256 _poolId,
        bytes memory _options,
        bool _payInLzToken
    ) public view returns (MessagingFee memory fee) {
        bytes memory _payload = abi.encode(_tokenAmount, _poolId);
        fee = _quote(_dstEid, _payload, _options, _payInLzToken);
    }

    function buyTokens(
        uint32 _dstEid,
        uint256 _tokenAmount,
        uint256 _poolId,
        bytes calldata _options
    ) external payable {
        Presale memory presale = presalePool[_poolId];
        require(presale.tokenPrice > 0, "Invalid presale option");
        transferCurrency(
            presale.paytokenaddress,
            msg.sender,
            treasuryWallet,
            _tokenAmount
        );
        uint256 amount = (_tokenAmount / 10**presale.payTokendecimals) *
            10**mainDecimals;
        bytes memory _payload = abi.encode(amount, _poolId,msg.sender);
        _lzSend(
            _dstEid,
            _payload,
            _options,
            MessagingFee(msg.value, 0),
            payable(msg.sender)
        );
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
}
