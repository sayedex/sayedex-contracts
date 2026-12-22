// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@thirdweb-dev/contracts/extension/interface/IMulticall.sol";

contract Multicall is IMulticall {
    /**
     *  @notice Receives and executes a batch of function calls on this contract.
     *  @dev Receives and executes a batch of function calls on this contract.
     *
     *  @param data The bytes data that makes up the batch of function calls to execute.
     *  @return results The bytes data that makes up the result of the batch of function calls executed.
     */
    function multicall(
        bytes[] calldata data
    ) external returns (bytes[] memory results) {
        results = new bytes[](data.length);
        address sender = _msgSender();
        bool isForwarder = msg.sender != sender;
        for (uint256 i = 0; i < data.length; i++) {
            if (isForwarder) {
                results[i] = Address.functionDelegateCall(
                    address(this),
                    abi.encodePacked(data[i], sender)
                );
            } else {
                results[i] = Address.functionDelegateCall(
                    address(this),
                    data[i]
                );
            }
        }
        return results;
    }

    /// @notice Returns the sender in the given execution context.
    function _msgSender() internal view virtual returns (address) {
        return msg.sender;
    }
}

contract TesseractXRandomMint is ERC721, ERC721URIStorage, Multicall, Ownable {
    uint256 private _nextTokenId;

    mapping(uint256 => string) public randomURI;
    mapping(address => bool) public whiteListed;
    uint256 public uriIndex;

    address public feeaddress;
    uint256 public nftprice = 1000000 ether;
    uint256 public totalrandommint;

    event TokenUriUpdated(uint256 id, string uri);

    constructor(address _feeaddress) ERC721("HyperCubes", "HC") {
        feeaddress = _feeaddress;
    }

    function removeTokenURI(uint256 _randomindex) internal {
        randomURI[_randomindex] = randomURI[uriIndex - 1];
        delete randomURI[uriIndex - 1];
        uriIndex--;
    }

    function addRandomTokenURIs(
        string[] memory newTokenURIs
    ) external onlyOwner {
        require(newTokenURIs.length > 0, "Empty array");
        for (uint256 i = uriIndex; i < uriIndex + newTokenURIs.length; i++) {
            randomURI[i] = newTokenURIs[i - uriIndex];
        }
        uriIndex = uriIndex + newTokenURIs.length;
    }

    function getRandomTokenURI() internal view returns (uint256) {
        require(uriIndex > 0, "No token URIs available");

        uint256 randomIndex = uint256(
            keccak256(
                abi.encodePacked(
                    block.timestamp,
                    block.prevrandao,
                    msg.sender,
                    _nextTokenId
                )
            )
        ) % uriIndex;
        return randomIndex;
    }

    function setNftPrice(uint256 newPrice) public onlyOwner {
        nftprice = newPrice;
    }

    function safeMintWithRandomTokenURI(uint256 _amount) external payable {
        require(_amount <= uriIndex, "Provided amount not available");
        uint256 totalfees;
        if (!whiteListed[msg.sender]) {
            totalfees = nftprice * _amount;
            require(msg.value >= totalfees, "Not enough fees");
        } else {
            whiteListed[msg.sender] = false;
            totalfees = nftprice * (_amount - 1);
            require(msg.value >= totalfees, "Not enough fees");
        }

        payable(feeaddress).transfer(totalfees);
        if (msg.value - totalfees > 0) {
            payable(msg.sender).transfer(msg.value - totalfees);
        }

        for (uint256 i = 0; i < _amount; i++) {
            uint256 _randomindex = getRandomTokenURI();
            uint256 tokenId = safeMint(randomURI[_randomindex]);
            totalrandommint++;

            removeTokenURI(_randomindex);
        }
    }

    function safeMint(string memory uri) internal returns (uint256) {
        uint256 tokenId = _nextTokenId++;
        _safeMint(msg.sender, tokenId);
        _setTokenURI(tokenId, uri);

        return tokenId;
    }

    function setTokenURI(
        uint256 tokenId,
        string memory newMetadataUrl
    ) public onlyOwner {
        require(_exists(tokenId), "URI query for nonexistent token");
        _setTokenURI(tokenId, newMetadataUrl);
        emit TokenUriUpdated(tokenId, newMetadataUrl);
    }

    function tokenURI(
        uint256 tokenId
    ) public view override(ERC721, ERC721URIStorage) returns (string memory) {
        return super.tokenURI(tokenId);
    }

    function supportsInterface(
        bytes4 interfaceId
    ) public view virtual override(ERC721, ERC721URIStorage) returns (bool) {
        return
            ERC721.supportsInterface(interfaceId) ||
            ERC721URIStorage.supportsInterface(interfaceId);
    }

    function _baseURI() internal view virtual override returns (string memory) {
        return "https://ipfs.tesseractx.com/ipfs/";
    }

    function _burn(
        uint256 tokenId
    ) internal virtual override(ERC721, ERC721URIStorage) {
        super._burn(tokenId);
    }

    function setFeeAddress(address _feeaddress) external onlyOwner {
        feeaddress = _feeaddress;
    }

    function addToWhitelist(address[] calldata _user) external onlyOwner {
        for (uint256 i = 0; i < _user.length; i++) {
            whiteListed[_user[i]] = true;
        }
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
