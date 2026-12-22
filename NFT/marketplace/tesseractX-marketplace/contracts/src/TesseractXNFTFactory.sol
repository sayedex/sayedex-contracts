// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "./TesseractXMultipleNFT.sol";
import "./TesseractXSingleNFT.sol";

/**
 * @title TesseractXNFTFactory
 * @dev This contract allows users to create and manage NFT collections, both single and multiple, using TesseractXSingleNFT and TesseractXMultipleNFT contracts.
 */
contract TesseractXNFTFactory {
    address[] public collections;

    event MultiCollectionCreated(
        address collection_address,
        address owner,
        string name,
        string uri,
        uint128 royaltyBps
    );
    event SingleCollectionCreated(
        address collection_address,
        address owner,
        string name,
        string uri,
        uint128 royaltyBps
    );

    constructor() {}

    /**
     * @dev Retrieves the list of created NFT collections.
     * @return An array of collection addresses.
     */
    function getCollections() public view returns (address[] memory) {
        return collections;
    }

    /**
     * @dev Creates a new multiple NFT collection.
     * @param _name The name of the collection.
     * @param _uri The URI for the collection metadata.
     * @param _royaltyBps The royalty percentage in basis points (1/10,000).
     * @return The address of the newly created collection contract.
     */
    function createMultipleCollection(
        string memory _name,
        string memory _uri,
        uint128 _royaltyBps
    ) public returns (address) {
        address collection = address(
            new TesseractXMultipleNFT(_name, _uri, msg.sender, _royaltyBps)
        );

        collections.push(collection);

        emit MultiCollectionCreated(
            collection,
            msg.sender,
            _name,
            _uri,
            _royaltyBps
        );
        return collection;
    }

    /**
     * @dev Creates a new single NFT collection.
     * @param _name The name of the collection.
     * @param _uri The URI for the collection metadata.
     * @param _royaltyBps The royalty percentage in basis points (1/10,000).
     * @return The address of the newly created collection contract.
     */
    function createSingleCollection(
        string memory _name,
        string memory _uri,
        uint128 _royaltyBps
    ) public returns (address) {
        address collection = address(
            new TesseractXSingleNFT(_name, _uri, msg.sender, _royaltyBps)
        );

        collections.push(collection);

        emit SingleCollectionCreated(
            collection,
            msg.sender,
            _name,
            _uri,
            _royaltyBps
        );
        return collection;
    }
}
