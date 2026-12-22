// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@thirdweb-dev/contracts/eip/ERC721A.sol";
import "@thirdweb-dev/contracts/extension/Royalty.sol";

contract VastAtmosSingleNFT is ERC721A, Royalty {
    using Strings for uint256;
    address public owner;
    string public baseURI;
    address public factory;
    uint256 public maxSupply;

    error MaxSupplyReached();
    error NotOwner();
    error NotFactory();

    constructor(
        string memory _name,
        string memory _symbol,
        string memory _uri,
        address _owner,
        uint128 _royaltyBps,
        uint256 _maxSupply
    ) ERC721A(_name, _symbol) {
        baseURI = _uri;
        _setupDefaultRoyaltyInfo(_owner, _royaltyBps);
        owner = _owner;
        maxSupply = _maxSupply;
        factory = msg.sender;
    }

    modifier onlyOwner() {
        if (_msgSender() != owner) revert NotOwner();
        _;
    }

    modifier onlyFactory() {
        if (_msgSender() != factory) revert NotFactory();
        _;
    }

    modifier validMint(uint256 quantity) {
        if (totalSupply() + quantity >= maxSupply) {
            revert MaxSupplyReached();
        }
        _;
    }

    function mint(
        address minter,
        uint256 quantity
    ) external payable onlyFactory validMint(quantity) {
        _safeMint(minter, quantity);
    }

    function tokenURI(
        uint256 tokenId
    ) public view override returns (string memory) {
        require(_exists(tokenId), "Query for nonexistent token");
        return string(abi.encodePacked(baseURI, tokenId.toString(), ".json"));
    }

    function _startTokenId() internal pure override returns (uint256) {
        return 1;
    }

    function transferOwner(address _newOwner) public onlyOwner {
        owner = _newOwner;
    }

    function _canSetRoyaltyInfo()
        internal
        view
        virtual
        override
        returns (bool)
    {
        return msg.sender == owner;
    }
}
