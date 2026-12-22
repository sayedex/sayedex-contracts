// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@thirdweb-dev/contracts/eip/ERC1155.sol";
import "@thirdweb-dev/contracts/extension/Royalty.sol";
import "@thirdweb-dev/contracts/extension/Multicall.sol";
/**
 * @title TesseractXMultipleNFT
 * @dev This contract represents a collection of multiple NFTs using the ERC1155 standard with royalty functionality.
 */
contract TesseractXMultipleNFT is ERC1155, Multicall, Royalty {
    struct Item {
        uint256 id;
        string uri;
        uint256 supply;
    }

    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    address public owner;
    uint256 public currentID;
    string private collection_uri;
    mapping(uint256 => Item) public Items;

    event MultiItemCreated(
        uint256 id,
        string uri,
        uint256 supply,
        address creator
    );
    event CollectionUriUpdated(string collection_uri);
    event CollectionNameUpdated(string collection_name);
    event TokenUriUpdated(uint256 id, string uri);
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
    ) ERC1155(_name, "TXMN") {
        collection_uri = _uri;
        owner = _owner;

        _setupDefaultRoyaltyInfo(_owner, _royaltyBps);
    }

    modifier onlyOwner() {
        require(owner == msg.sender, "caller is not the owner");
        _;
    }

    function supportsInterface(
        bytes4 interfaceId
    ) public view virtual override(ERC1155, IERC165) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    /**
     * @dev Returns the URI for a specific token ID.
     * @param tokenId The ID of the token.
     * @return The token URI.
     */
    function uri(uint256 tokenId) public view override returns (string memory) {
        require(_exists(tokenId), "ERC1155Tradable#uri: NONEXISTENT_TOKEN");
        return Items[tokenId].uri;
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
     * @dev Transfers ownership of the contract to a new address.
     * @param _newOwner The address of the new owner.
     */
    function transferOwner(address _newOwner) public onlyOwner {
        owner = _newOwner;
        emit OwnerUpdated(_newOwner);
    }

    /**
     * @dev Sets the name of the collection.
     * @param newname The new name for the collection.
     */
    function setName(string memory newname) public onlyOwner {
        name = newname;
        emit CollectionNameUpdated(newname);
    }

    /**
     * @dev Sets a custom URI for a specific token.
     * @param _tokenId The ID of the token.
     * @param _newURI The new URI for the token.
     */
    function setCustomURI(
        uint256 _tokenId,
        string memory _newURI
    ) public onlyOwner {
        require(_exists(_tokenId), "ERC1155Tradable#uri: NONEXISTENT_TOKEN");
        Items[_tokenId].uri = _newURI;
        emit TokenUriUpdated(_tokenId, _newURI);
    }

    /**
     * @dev Returns the total supply of a specific token ID.
     * @param _id The ID of the token.
     * @return The total supply.
     */
    function totalSupply(uint256 _id) public view returns (uint256) {
        require(_exists(_id), "ERC1155Tradable#supply: NONEXISTENT_TOKEN");
        return Items[_id].supply;
    }

    /**
     * @dev Adds a new item to the collection.
     * @param supply The supply of the item.
     * @param _uri The URI for the item.
     * @return The ID of the newly created item.
     */
    function addItem(
        uint256 supply,
        string memory _uri
    ) public onlyOwner returns (uint256) {
        require(supply > 0, "supply can not be 0");

        if (supply > 0) {
            _mint(msg.sender, currentID, supply, "Mint");
        }
        Items[currentID] = Item(currentID, _uri, supply);
        emit MultiItemCreated(currentID, _uri, supply, msg.sender);
        currentID = currentID + 1;

        return currentID - 1;
    }

    /**
     * @dev Burns a specific amount of a token owned by the caller.
     * @param id The ID of the token.
     * @param amount The amount to burn.
     * @return A boolean indicating whether the burn was successful.
     */
    function burn(uint256 id, uint256 amount) public returns (bool) {
        uint256 nft_token_balance = balanceOf[msg.sender][id];
        require(nft_token_balance > 0, "Only owner can burn");
        require(
            nft_token_balance >= amount,
            "invalid amount : amount have to be smaller than the balance"
        );
        _burn(msg.sender, id, amount);
        Items[id].supply = Items[id].supply - amount;
        return true;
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

    /**
     * @dev Checks if a token with a given ID exists.
     * @param _id The ID of the token.
     * @return A boolean indicating whether the token exists.
     */
    function _exists(uint256 _id) internal view returns (bool) {
        return _id < currentID;
    }

    /// @notice Returns the sender in the given execution context.
    function _msgSender() internal view override(Multicall) returns (address) {
        return msg.sender;
    }
}
