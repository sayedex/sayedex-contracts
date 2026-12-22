// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@thirdweb-dev/contracts/base/ERC721Drop.sol";
import "@thirdweb-dev/contracts/extension/interface/IClaimCondition.sol";

contract TesseractXDropFactory {
    address[] public drops;

    event DropCreated(
        address defaultAdmin,
        address dropAddress,
        string name,
        string symbol,
        string uri,
        address royaltyRecipient,
        uint128 royaltyBps,
        address primarySaleRecipient
    );

    function getDrops() public view returns (address[] memory) {
        return drops;
    }

    function createDrop(
        address _defaultAdmin,
        string memory _name,
        string memory _symbol,
        string memory _uri,
        address _royaltyRecipient,
        uint128 _royaltyBps,
        address _primarySaleRecipient,
        IClaimCondition.ClaimCondition calldata _condition,
        bool _resetClaimEligibility
    ) public returns (address) {
        address drop = address(
            new ERC721Drop(
                address(this),
                _name,
                _symbol,
                _royaltyRecipient,
                _royaltyBps,
                _primarySaleRecipient
            )
        );

        ERC721Drop(drop).setContractURI(_uri);
        ERC721Drop(drop).setClaimConditions(_condition, _resetClaimEligibility);
        ERC721Drop(drop).setOwner(_defaultAdmin);

        drops.push(drop);

        emit DropCreated(
            _defaultAdmin,
            drop,
            _name,
            _symbol,
            _uri,
            _royaltyRecipient,
            _royaltyBps,
            _primarySaleRecipient
        );

        return drop;
    }
}
