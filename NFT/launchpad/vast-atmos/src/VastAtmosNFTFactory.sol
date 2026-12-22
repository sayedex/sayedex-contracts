// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "./VastAtmosMultipleNFT.sol";
import "./VastAtmosSingleNFT.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";

interface ICollection {
    function mint(address minter, uint256 quantity) external;
}

library PaymentHandler {
    function handle(
        address royaltyReceiver,
        address platformTreasury,
        uint96 platformFeePerMint,
        uint256 quantity,
        uint256 amount
    ) internal {
        uint256 platformFee = uint256(platformFeePerMint) * quantity;
        if (platformFee > 0) {
            (bool s, ) = platformTreasury.call{value: platformFee}("");
            require(s, "Platform fee failed");
        }
        uint256 remaining = amount - platformFee;
        if (remaining > 0) {
            (bool s2, ) = royaltyReceiver.call{value: remaining}("");
            require(s2, "Creator payment failed");
        }
    }
}

contract VastAtmosNFTFactory {
    error NotOwner();

    event CollectionCreated(
        address indexed collection_address,
        bool isSingle, // true = single, false = multiple
        LaunchpadConfig launchpad,
        PublicSaleConfig publicSale,
        PresaleConfig presale
    );

    event PublicMint(
        address indexed collection,
        address indexed minter,
        uint256 quantity
    );

    event PresaleMint(
        address indexed collection,
        address indexed minter,
        uint256 quantity
    );

    struct PublicSaleConfig {
        uint104 price;
        uint32 maxPerWallet;
        uint64 startTime;
        uint64 endTime;
        bool disabled;
    }

    struct PresaleConfig {
        uint104 price;
        uint32 maxPerWallet;
        uint32 supply;
        uint32 minted;
        uint64 startTime;
        uint64 endTime;
        bytes32 merkleRoot;
    }

    struct LaunchpadConfig {
        string baseURI;
        string logoURI;
        string coverURI;
        uint256 maxSupply;
        address owner;
        uint96 royaltyBPS;
    }

    address public owner;
    uint96 private platformFeePerMint;

    mapping(address => PublicSaleConfig) public publicSale;
    mapping(address => PresaleConfig) public presale;
    mapping(address => LaunchpadConfig) public launchpadConfig;

    mapping(address => mapping(address => uint256)) public publicMinted;
    mapping(address => mapping(address => uint256)) public presaleMinted;

    constructor(address _owner) {
        owner = _owner;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    function createMultipleCollection(
        string memory name_,
        string memory symbol_,
        string memory uri_,
        LaunchpadConfig memory config_,
        PublicSaleConfig memory publicSaleConfig_,
        PresaleConfig memory presaleConfig_
    ) external {
        address collection = address(
            new VastAtmosMultipleNFT(
                name_,
                symbol_,
                uri_,
                config_.owner,
                config_.royaltyBPS,
                config_.maxSupply
            )
        );
        publicSale[collection] = publicSaleConfig_;
        presale[collection] = presaleConfig_;
        launchpadConfig[collection] = config_;

        emit CollectionCreated(
            collection,
            false,
            config_,
            publicSaleConfig_,
            presaleConfig_
        );
    }

    function createSingleCollection(
        string memory name_,
        string memory symbol_,
        string memory uri_,
        LaunchpadConfig memory config_,
        PublicSaleConfig memory publicSaleConfig_,
        PresaleConfig memory presaleConfig_
    ) external {
        address collection = address(
            new VastAtmosSingleNFT(
                name_,
                symbol_,
                uri_,
                config_.owner,
                config_.royaltyBPS,
                config_.maxSupply
            )
        );

        publicSale[collection] = publicSaleConfig_;
        presale[collection] = presaleConfig_;
        launchpadConfig[collection] = config_;

        emit CollectionCreated(
            collection,
            true,
            config_,
            publicSaleConfig_,
            presaleConfig_
        );
    }

    function mintPublic(address collection, uint256 quantity) external payable {
        PublicSaleConfig memory cfg = publicSale[collection];

        require(!cfg.disabled, "Public sale disabled");
        require(block.timestamp >= cfg.startTime, "Not started");
        require(cfg.endTime == 0 || block.timestamp <= cfg.endTime, "Ended");

        uint256 minted = publicMinted[collection][msg.sender];
        require(minted + quantity <= cfg.maxPerWallet, "Wallet limit");

        uint256 totalPrice = uint256(cfg.price) * quantity;
        require(msg.value >= totalPrice, "Insufficient ETH");

        publicMinted[collection][msg.sender] = minted + quantity;
        PaymentHandler.handle(
            launchpadConfig[collection].owner,
            owner,
            platformFeePerMint,
            quantity,
            msg.value
        );

        ICollection(collection).mint(msg.sender, quantity);
        emit PublicMint(collection, msg.sender, quantity);
    }
    function mintPresale(
        address collection,
        uint256 quantity,
        bytes32[] calldata proof
    ) external payable {
        PresaleConfig storage cfg = presale[collection];

        require(block.timestamp >= cfg.startTime, "Not started");
        require(cfg.endTime == 0 || block.timestamp <= cfg.endTime, "Ended");
        require(cfg.minted + quantity <= cfg.supply, "Presale sold out");

        uint256 minted = presaleMinted[collection][msg.sender];
        require(minted + quantity <= cfg.maxPerWallet, "Wallet limit");

        bytes32 leaf = keccak256(abi.encodePacked(msg.sender));
        require(
            MerkleProof.verify(proof, cfg.merkleRoot, leaf),
            "Invalid proof"
        );

        uint256 totalPrice = uint256(cfg.price) * quantity;
        require(msg.value >= totalPrice, "Insufficient ETH");

        presaleMinted[collection][msg.sender] = minted + quantity;
        cfg.minted += uint32(quantity);

        PaymentHandler.handle(
            launchpadConfig[collection].owner,
            owner,
            platformFeePerMint,
            quantity,
            msg.value
        );

        ICollection(collection).mint(msg.sender, quantity);
        emit PresaleMint(collection, msg.sender, quantity);
    }

    function setPlatformFeePerMint(uint96 _fee) external onlyOwner {
        platformFeePerMint = _fee;
    }
    function transferOwner(address _newOwner) public onlyOwner {
        owner = _newOwner;
    }
}
