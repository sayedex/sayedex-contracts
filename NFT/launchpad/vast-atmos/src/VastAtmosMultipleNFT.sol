// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@thirdweb-dev/contracts/eip/ERC1155.sol";
import "@thirdweb-dev/contracts/extension/Royalty.sol";

contract VastAtmosMultipleNFT is ERC1155, Royalty {
    error MaxSupplyReached();
    error NotOwner();
    error NotFactory();

    struct Item {
        uint256 id;
        string uri;
        uint256 supply;
    }

    address public owner;
    uint256 public currentID;
    uint256 public maxSupply;
    address public factory;

    mapping(uint256 => Item) public Items;

    constructor(
        string memory _name,
        string memory _symbol,
        string memory _uri,
        address _owner,
        uint128 _royaltyBps,
        uint256 _maxSupply
    ) ERC1155(_name, _symbol) {
        owner = _owner;
        _setupDefaultRoyaltyInfo(_owner, _royaltyBps);
        Items[0].uri = _uri;
        maxSupply = _maxSupply;
        factory =  msg.sender;
    }

    modifier onlyOwner() {
        if (msg.sender!= owner) revert NotOwner();
        _;
    }

    modifier onlyFactory() {
        if (msg.sender != factory) revert NotFactory();
        _;
    }

    modifier validMint(uint256 quantity) {
        if (currentID + quantity >= maxSupply) {
            revert MaxSupplyReached();
        }
        _;
    }
    function supportsInterface(
        bytes4 interfaceId
    ) public view virtual override(ERC1155, IERC165) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function uri(uint256 tokenId) public view override returns (string memory) {
        require(_exists(tokenId), "ERC1155Tradable#uri: NONEXISTENT_TOKEN");
        return Items[tokenId].uri;
    }

    function transferOwner(address _newOwner) public onlyOwner {
        owner = _newOwner;
    }

    function setCustomURI(
        string memory _newURI
    ) public onlyOwner {
        Items[0].uri = _newURI;
    }

    function totalSupply(uint256 _id) public view returns (uint256) {
        require(_exists(_id), "ERC1155Tradable#supply: NONEXISTENT_TOKEN");
        return Items[_id].supply;
    }

    function mint(
        address minter,
        uint256 quantity
    ) external onlyFactory {
        if (quantity > 0) {
            _mint(minter, 0, quantity, "Mint");
        }
        currentID++;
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

    function _exists(uint256 _id) internal view returns (bool) {
        return _id < currentID;
    }
}
