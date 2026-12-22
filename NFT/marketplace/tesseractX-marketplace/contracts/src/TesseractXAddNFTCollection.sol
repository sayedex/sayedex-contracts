// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@thirdweb-dev/contracts/extension/Ownable.sol";

interface INFTCollection {
    function owner() external view returns (address);

    function supportsInterface(bytes4 interfaceId) external view returns (bool);
}

/**
 * @title TesseractXAddNFTCollection
 * @dev This contract allows users to import NFT collections, both ERC721 and ERC1155, and add them to a list of approved collections.
 */
contract TesseractXAddNFTCollection is Ownable {
    address[] public collections;
    uint256 public fee;
    bool public publicAdd;

    event CollectionAdded(
        address collection_address,
        address owner,
        uint256 nftType,
        string name,
        string uri
    );

    /**
     * @dev Constructor to initialize the contract.
     */
    constructor() {
        _setupOwner(msg.sender);
        fee = 0 ether;
        publicAdd = true;
    }

    /**
     * @dev Fallback function to receive Ether.
     */
    receive() external payable {}

    /**
     * @dev Sets the fee required to import collections.
     * @param _fee The new fee amount in WEI.
     */
    function setFee(uint256 _fee) external onlyOwner {
        fee = _fee;
    }

    /**
     * @dev Sets whether public users are allowed to add collections.
     * @param _publicAdd A boolean indicating whether public users can add collections.
     */
    function setPublicAdd(bool _publicAdd) external onlyOwner {
        publicAdd = _publicAdd;
    }

    /**
     * @dev Imports an NFT collection by its contract address.
     * @param _address The address of the NFT collection contract.
     * @param _name The name of the collection.
     * @param _uri The URI for the collection metadata.
     */
    function importCollection(
        address[] memory _address,
        string[] memory _name,
        string[] memory _uri
    ) external payable {
        require(
            _address.length == _name.length && _name.length == _uri.length,
            "Invalid Array Size"
        );

        if (publicAdd) {
            require(msg.value >= fee * _address.length, "Insufficient funds");
        } else {
            require(msg.sender == owner(), "only owner can import collection");
        }

        for (uint256 i = 0; i < _address.length; i++) {
            require(
                IsERC721(_address[i]) || IsERC1155(_address[i]),
                "Invalid Collection Address"
            );
            uint256 nftType = 0;
            if (IsERC1155(_address[i])) {
                nftType = 1;
            }
            address collectionOwner = getCollectionOwner(_address[i]);
            collections.push(_address[i]);
            emit CollectionAdded(
                _address[i],
                collectionOwner,
                nftType,
                _name[i],
                _uri[i]
            );
        }
    }

    /**
     * @dev Withdraws the contract's balance to the owner's address.
     */
    function withdraw() external onlyOwner {
        uint balance = address(this).balance;
        require(balance > 0, "insufficient balance");
        (bool result, ) = payable(owner()).call{value: balance}("");
        require(result, "Failed to withdraw balance");
    }

    /**
     * @dev Checks if the sender can set the owner of the contract.
     * @return A boolean indicating whether the sender can set the owner.
     */
    function _canSetOwner() internal view virtual override returns (bool) {
        return msg.sender == owner();
    }

    /**
     * @dev Retrieves the owner of an NFT collection contract.
     * @param collection The address of the NFT collection contract.
     * @return The address of the collection's owner.
     */
    function getCollectionOwner(
        address collection
    ) private view returns (address) {
        INFTCollection nft = INFTCollection(collection);
        try nft.owner() returns (address ownerAddress) {
            return ownerAddress;
        } catch {
            return address(0x0);
        }
    }

    /**
     * @dev Checks if an NFT collection supports the ERC721 interface.
     * @param collection The address of the NFT collection contract.
     * @return A boolean indicating whether the collection supports ERC721.
     */
    function IsERC721(address collection) private view returns (bool) {
        INFTCollection nft = INFTCollection(collection);
        try nft.supportsInterface(0x80ac58cd) returns (bool result) {
            return result;
        } catch {
            return false;
        }
    }

    /**
     * @dev Checks if an NFT collection supports the ERC1155 interface.
     * @param collection The address of the NFT collection contract.
     * @return A boolean indicating whether the collection supports ERC1155.
     */
    function IsERC1155(address collection) private view returns (bool) {
        INFTCollection nft = INFTCollection(collection);
        try nft.supportsInterface(0xd9b67a26) returns (bool result) {
            return result;
        } catch {
            return false;
        }
    }
}
