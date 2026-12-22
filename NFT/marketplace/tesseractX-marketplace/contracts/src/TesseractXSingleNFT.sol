// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@thirdweb-dev/contracts/eip/ERC721A.sol";
import "@thirdweb-dev/contracts/extension/Royalty.sol";
import "@thirdweb-dev/contracts/extension/Multicall.sol";

/**
 * @title TesseractXSingleNFT
 * @dev This contract represents a single NFT collection with royalty functionality.
 */
contract TesseractXSingleNFT is ERC721A, Multicall, Royalty {
    string public collection_name;
    string private collection_uri;
    address public owner;

    mapping(uint256 => string) public Items;

    event CollectionUriUpdated(string collection_uri);
    event CollectionNameUpdated(string collection_name);
    event TokenUriUpdated(uint256 id, string uri);
    event ItemCreated(uint256 id, address creator, string uri);
    event Burned(address owner, uint nftID);
    event OwnerUpdated(address newowner);

    /**
     * @dev Constructor to initialize the contract.
     * @param _name The name of the collection.
     * @param _uri The URI for the collection metadata.
     * @param _owner The owner of the collection.
     * @param _royaltyBps The royalty percentage in basis points (1/10,000).
     */
    constructor(
        string memory _name,
        string memory _uri,
        address _owner,
        uint128 _royaltyBps
    ) ERC721A(_name, "TXSN") {
        collection_uri = _uri;
        collection_name = _name;
        owner = _owner;
        _setupDefaultRoyaltyInfo(_owner, _royaltyBps);
    }

    modifier onlyOwner() {
        require(owner == _msgSender(), "caller is not the owner");
        _;
    }

    /**
     * @dev Sets the collection URI.
     * @param newURI The new collection URI.
     */
    function setCollectionURI(string memory newURI) public onlyOwner {
        collection_uri = newURI;
        emit CollectionUriUpdated(newURI);
    }

    /**
     * @dev Returns the contract's collection URI.
     * @return The collection URI.
     */
    function contractURI() public view returns (string memory) {
        return collection_uri;
    }

    /**
     * @dev Adds a new item to the collection.
     * @param _tokenURI The URI for the item.
     * @return The ID of the newly created item.
     */
    function addItem(
        string memory _tokenURI
    ) public onlyOwner returns (uint256) {
        _safeMint(msg.sender, 1);
        uint256 currentID = _currentIndex - 1;
        Items[currentID] = _tokenURI;
        emit ItemCreated(currentID, msg.sender, _tokenURI);
        return currentID;
    }

    /**
     * @dev Burns a specific NFT.
     * @param _tokenId The ID of the NFT to be burned.
     * @return A boolean indicating whether the burn was successful.
     */
    function burn(uint _tokenId) public returns (bool) {
        require(_exists(_tokenId), "Token ID is invalid");
        require(ERC721A.ownerOf(_tokenId) == msg.sender, "only owner can burn");
        _burn(_tokenId);
        emit Burned(msg.sender, _tokenId);
        return true;
    }

    /**
     * @dev Sets the token URI for a specific NFT.
     * @param _tokenId The ID of the NFT.
     * @param _newURI The new URI for the NFT.
     */
    function setTokenURI(
        uint256 _tokenId,
        string memory _newURI
    ) public onlyOwner {
        require(
            _exists(_tokenId),
            "ERC721Metadata: URI query for nonexistent token"
        );
        Items[_tokenId] = _newURI;
        emit TokenUriUpdated(_tokenId, _newURI);
    }

    /**
     * @dev Retrieves the token URI for a specific NFT.
     * @param tokenId The ID of the NFT.
     * @return The token URI.
     */
    function tokenURI(
        uint256 tokenId
    ) public view override returns (string memory) {
        require(
            _exists(tokenId),
            "ERC721Metadata: URI query for nonexistent token"
        );
        return Items[tokenId];
    }

    /**
     * @dev Transfers ownership of the contract to a new address.
     * @param _newOwner The address of the new owner.
     */
    function transferOwner(address _newOwner) public onlyOwner {
        owner = _newOwner;
        emit OwnerUpdated(_newOwner);
    }

    /**
     * @dev Checks if the sender can set royalty info, restricted to the owner.
     * @return A boolean indicating whether the sender can set royalty info.
     */
    function _canSetRoyaltyInfo()
        internal
        view
        virtual
        override
        returns (bool)
    {
        return msg.sender == owner;
    }

    /// @notice Returns the sender in the given execution context.
    function _msgSender()
        internal
        view
        override(Multicall, Context)
        returns (address)
    {
        return msg.sender;
    }
}
