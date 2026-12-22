// SPDX-License-Identifier: MIT
pragma solidity ^0.8.16;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from
    "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {ERC721A} from "erc721a/contracts/ERC721A.sol";

/// @title KryptoPoker Season 1
/// @notice ERC-721A collection with whitelist and public minting.
contract KryptoPoker_S1 is Ownable, ERC721A {
    using Strings for uint256;
    using SafeERC20 for IERC20;

    // -------------------------------------------------------------------------
    // State: addresses and sale status
    // -------------------------------------------------------------------------

    address private signer;

    address public token;
    address public treasuryWallet;
    bool public contractPaused;

    // -------------------------------------------------------------------------
    // State: metadata and supply
    // -------------------------------------------------------------------------

    string public baseTokenURI;
    string private revealedBaseURI;

    uint256 public maxSupply;
    bool private isRevealed = false;

    // -------------------------------------------------------------------------
    // State: mint configuration
    // -------------------------------------------------------------------------

    uint256 public maxPerWallet = 1;
    uint256 public publicSaleMintPrice = 1;

    uint256 public wlMintStart;
    uint256 public wlMintEnd;
    uint256 public publicMintStart;
    uint256 public publicMintEnd;

    mapping(string => bool) public processedNonces;
    mapping(address => bool) private adminWallet;
    mapping(uint256 => uint256) public WlPrice;
    mapping(address => uint256) public spendLimit;

    // -------------------------------------------------------------------------
    // Events
    // -------------------------------------------------------------------------

    event Withdraw(uint256 amount, address indexed addr);

    // -------------------------------------------------------------------------
    // Constructor
    // -------------------------------------------------------------------------

    constructor(
        address _token,
        address _signer,
        address _owner
    ) ERC721A("TEST", "TEST") Ownable(msg.sender) {
        maxSupply = 300;
        token = _token;
        treasuryWallet = _owner;
        signer = _signer;

        baseTokenURI =
            "ipfs://QmXuS6kT36dNb4uhMtyogGcifFYt5EWEfiA7J93b5DYqyH/";

        WlPrice[0] = 50 * 10 ** 6;
        WlPrice[0] = 70 * 10 ** 6;
        publicSaleMintPrice = 100 * 10 ** 6;

        _safeMint(msg.sender, 1);
    }

    // -------------------------------------------------------------------------
    // Modifiers
    // -------------------------------------------------------------------------

    modifier whenNotPausedAndValidSupply(
        uint256 _num,
        address _user,
        bool _checkPrice,
        uint256 _tokenAmount
    ) {
        require(!contractPaused, "Sale Paused!");
        require(totalSupply() + _num <= maxSupply, "Max supply reached!");

        if (_checkPrice) {
            require(
                spendLimit[msg.sender] + _num <= maxPerWallet,
                "Exceeds maximum mint limit"
            );

            spendLimit[msg.sender] += _num;

            require(
                IERC20(token).balanceOf(_user) >= _tokenAmount * _num,
                "Not enough USDT sent, check price"
            );
        }

        _;
    }

    // -------------------------------------------------------------------------
    // Minting
    // -------------------------------------------------------------------------

    /// @notice Mints tokens during the whitelist sale.
    function WLMint(
        address _to,
        uint8 _num,
        bytes memory _signature,
        string memory _message,
        uint8 _whitelistNumber
    )
        external
        whenNotPausedAndValidSupply(
            _num,
            msg.sender,
            true,
            WlPrice[_whitelistNumber]
        )
    {
        require(isMessageValid(_signature, _to, _message), "signature invalid");
        require(processedNonces[_message] == false, "invalid nonce");
        require(
            block.timestamp >= wlMintStart && block.timestamp <= wlMintEnd,
            "Whitelist minting is not active"
        );

        IERC20(token).safeTransferFrom(
            msg.sender,
            treasuryWallet,
            WlPrice[_whitelistNumber] * _num
        );

        _safeMint(_to, _num);
    }

    /// @notice Mints tokens during the public sale.
    function publicMint(
        address _to,
        uint8 _num
    )
        external
        whenNotPausedAndValidSupply(
            _num,
            msg.sender,
            true,
            publicSaleMintPrice
        )
    {
        require(
            block.timestamp >= publicMintStart
                && block.timestamp <= publicMintEnd,
            "Public minting is not active"
        );

        IERC20(token).safeTransferFrom(
            msg.sender,
            treasuryWallet,
            publicSaleMintPrice * _num
        );

        _safeMint(_to, _num);
    }

    /// @notice Allows the owner to mint without a payment.
    function internalMint(
        address _to,
        uint256 _num
    )
        external
        onlyOwner
        whenNotPausedAndValidSupply(_num, msg.sender, false, 0)
    {
        _safeMint(_to, _num);
    }

    // -------------------------------------------------------------------------
    // Owner: sale configuration
    // -------------------------------------------------------------------------

    function changeMaxSupply(uint256 _maxSupply) external onlyOwner {
        maxSupply = _maxSupply;
    }

    function setMaxPerWallet(uint256 _maxPerWallet) external onlyOwner {
        maxPerWallet = _maxPerWallet;
    }

    function setWlPrice(uint256 wlID, uint256 price) external onlyOwner {
        WlPrice[wlID] = price;
    }

    function setPublicSaleMintPrice(uint256 _price) external onlyOwner {
        publicSaleMintPrice = _price;
    }

    function setWlMintingPeriod(
        uint256 start,
        uint256 end
    ) external onlyOwner {
        wlMintStart = start;
        wlMintEnd = end;
    }

    function setPublicMintingPeriod(
        uint256 start,
        uint256 end
    ) external onlyOwner {
        publicMintStart = start;
        publicMintEnd = end;
    }

    function pauseContract() external onlyOwner {
        contractPaused = true;
    }

    function unpauseContract() external onlyOwner {
        contractPaused = false;
    }

    // -------------------------------------------------------------------------
    // Owner: addresses and permissions
    // -------------------------------------------------------------------------

    function setTreasuryWallet(
        address _newTreasuryWallet
    ) external onlyOwner {
        require(
            _newTreasuryWallet != address(0),
            "Invalid treasury wallet address"
        );

        treasuryWallet = _newTreasuryWallet;
    }

    function updatesignerWallet(address _signer) external onlyOwner {
        require(_signer != address(0), "Invalid wallet address");

        signer = _signer;
    }

    function addAdminWallet(
        address _admin,
        bool value
    ) external onlyOwner {
        require(_admin != address(0), "Invalid address");

        adminWallet[_admin] = value;
    }

    // -------------------------------------------------------------------------
    // Owner: metadata
    // -------------------------------------------------------------------------

    function setBaseURI(string memory _baseTokenURI) public onlyOwner {
        baseTokenURI = _baseTokenURI;
    }

    function revealMetadata() external onlyOwner {
        isRevealed = true;
    }

    function unrevealMetadata() external onlyOwner {
        isRevealed = false;
    }

    // -------------------------------------------------------------------------
    // Owner: withdrawals
    // -------------------------------------------------------------------------

    /// @notice Withdraws the contract's native-currency balance to the owner.
    function withdraw() external payable onlyOwner {
        uint256 amount = address(this).balance;
        (bool success, ) = msg.sender.call{value: amount}("");

        require(success, "Withdraw failed.");

        emit Withdraw(amount, msg.sender);
    }

    // -------------------------------------------------------------------------
    // Metadata and ownership views
    // -------------------------------------------------------------------------

    function tokenURI(
        uint256 _tokenId
    ) public view virtual override returns (string memory) {
        require(
            _exists(_tokenId),
            "ERC721Metadata: URI query for nonexistent token"
        );

        if (isRevealed) {
            return revealedBaseURI;
        }

        string memory currentBaseURI = _baseURI();

        return bytes(currentBaseURI).length > 0
            ? string(
                abi.encodePacked(
                    currentBaseURI,
                    _tokenId.toString(),
                    ".json"
                )
            )
            : "";
    }

    /// @notice Returns the token IDs currently owned by an address.
    function walletOfOwner(
        address owner
    ) public view returns (uint256[] memory) {
        unchecked {
            uint256 tokenIdsIdx;
            address currOwnershipAddr;
            uint256 tokenIdsLength = balanceOf(owner);
            uint256[] memory tokenIds = new uint256[](tokenIdsLength);
            TokenOwnership memory ownership;

            for (
                uint256 i = _startTokenId();
                tokenIdsIdx != tokenIdsLength;
                ++i
            ) {
                ownership = _ownershipAt(i);

                if (ownership.burned) {
                    continue;
                }

                if (ownership.addr != address(0)) {
                    currOwnershipAddr = ownership.addr;
                }

                if (currOwnershipAddr == owner) {
                    tokenIds[tokenIdsIdx++] = i;
                }
            }

            return tokenIds;
        }
    }

    // -------------------------------------------------------------------------
    // Signature helpers
    // -------------------------------------------------------------------------

    function isMessageValid(
        bytes memory _signature,
        address _user,
        string memory _message
    ) public view returns (bool) {
        bytes32 messageHash = getMessageHash(_user, _message);
        bytes32 ethSignedMessageHash = getEthSignedMessageHash(messageHash);

        return recoverSigner(ethSignedMessageHash, _signature) == signer;
    }

    function getMessageHash(
        address _user,
        string memory _message
    ) public pure returns (bytes32) {
        return keccak256(abi.encodePacked(_message, _user));
    }

    function getEthSignedMessageHash(
        bytes32 _messageHash
    ) public pure returns (bytes32) {
        return keccak256(
            abi.encodePacked(
                "\x19Ethereum Signed Message:\n32",
                _messageHash
            )
        );
    }

    function recoverSigner(
        bytes32 _ethSignedMessageHash,
        bytes memory _signature
    ) public pure returns (address) {
        (bytes32 r, bytes32 s, uint8 v) = splitSignature(_signature);

        return ecrecover(_ethSignedMessageHash, v, r, s);
    }

    function splitSignature(
        bytes memory sig
    ) public pure returns (bytes32 r, bytes32 s, uint8 v) {
        require(sig.length == 65, "invalid signature length");

        assembly {
            r := mload(add(sig, 32))
            s := mload(add(sig, 64))
            v := byte(0, mload(add(sig, 96)))
        }
    }

    // -------------------------------------------------------------------------
    // Internal ERC721A overrides
    // -------------------------------------------------------------------------

    function _baseURI()
        internal
        view
        virtual
        override
        returns (string memory)
    {
        return baseTokenURI;
    }

    function _startTokenId()
        internal
        view
        virtual
        override
        returns (uint256)
    {
        return 1;
    }

    function _beforeTokenTransfers(
        address from,
        address to,
        uint256 startTokenId,
        uint256 quantity
    ) internal virtual override {
        require(adminWallet[from], "Token not transferable");

        super._beforeTokenTransfers(from, to, startTokenId, quantity);
    }
}