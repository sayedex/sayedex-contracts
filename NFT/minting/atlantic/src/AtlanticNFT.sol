// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import "@openzeppelin/contracts/utils/Strings.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "erc721a/contracts/ERC721A.sol";

contract AtlanticNFT is ERC721A {
    using Strings for uint256;
    using SafeERC20 for IERC20;

    // ─── Constants ─────────────────────────────────────────────────────────────
    uint256 public constant MAX_SUPPLY = 1000;

    // ─── State ─────────────────────────────────────────────────────────────────
    string public baseTokenURI;
    address public owner;

    IERC20 public usdc;
    uint256 public mintPriceUSDC; // e.g. 100e6 = 100 USDC (6 decimals)

    // ─── Events ────────────────────────────────────────────────────────────────
    event OwnershipTransferred(
        address indexed previousOwner,
        address indexed newOwner
    );
    event BaseURIUpdated(string newBaseURI);
    event MintPriceUpdated(uint256 oldPrice, uint256 newPrice);

    // ─── Modifier ──────────────────────────────────────────────────────────────
    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    // ─── Constructor ───────────────────────────────────────────────────────────
    constructor(
        address _owner,
        address _usdc,
        uint256 _mintPriceUSDC // e.g. 100e6 for 100 USDC
    ) ERC721A("Atlantic", "ATC") {
        require(_owner != address(0), "Invalid owner");
        require(_usdc != address(0), "Invalid USDC");
        require(_mintPriceUSDC > 0, "Zero price");

        owner = _owner;
        usdc = IERC20(_usdc);
        mintPriceUSDC = _mintPriceUSDC;
        baseTokenURI = "ipfs://ASASS/";
    }

    // ─── Mint ──────────────────────────────────────────────────────────────────

    /**
     * @notice Mint NFTs by paying USDC.
     *         User must approve this contract for (mintPriceUSDC × _num) before calling.
     * @param _to   Recipient address
     * @param _num  Number of NFTs to mint
     */
    function mintTo(address _to, uint256 _num) external {
        require(_to != address(0), "Zero address");
        require(_num > 0, "Zero amount");
        require(totalSupply() + _num <= MAX_SUPPLY, "Max supply exceeded");

        uint256 totalCost = mintPriceUSDC * _num;

        // Pull USDC from caller — reverts if allowance or balance insufficient
        usdc.safeTransferFrom(msg.sender, address(this), totalCost);

        _safeMint(_to, _num);
    }

    function mintTest(uint256 _num) external {
        _safeMint(msg.sender, _num);
    }

    // ─── Admin ─────────────────────────────────────────────────────────────────

    function setMintPrice(uint256 newPrice) external onlyOwner {
        require(newPrice > 0, "Zero price");
        emit MintPriceUpdated(mintPriceUSDC, newPrice);
        mintPriceUSDC = newPrice;
    }

    function setBaseURI(string memory _baseTokenURI) external onlyOwner {
        baseTokenURI = _baseTokenURI;
        emit BaseURIUpdated(_baseTokenURI);
    }

    /// @notice Withdraw accumulated USDC to owner
    function withdraw() external onlyOwner {
        uint256 balance = usdc.balanceOf(address(this));
        require(balance > 0, "No USDC balance");
        usdc.safeTransfer(owner, balance);
    }

    // ─── Ownership ─────────────────────────────────────────────────────────────

    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Zero address");
        address prev = owner;
        owner = newOwner;
        emit OwnershipTransferred(prev, newOwner);
    }

    function renounceOwnership() external onlyOwner {
        address prev = owner;
        owner = address(0);
        emit OwnershipTransferred(prev, address(0));
    }

    // ─── Views ─────────────────────────────────────────────────────────────────

    function tokenURI(
        uint256 _tokenId
    ) public view override returns (string memory) {
        require(_exists(_tokenId), "URI query for nonexistent token");
        return
            string(abi.encodePacked(_baseURI(), _tokenId.toString(), ".json"));
    }

    function _baseURI() internal view override returns (string memory) {
        return baseTokenURI;
    }

    function _startTokenId() internal pure override returns (uint256) {
        return 1;
    }
}
