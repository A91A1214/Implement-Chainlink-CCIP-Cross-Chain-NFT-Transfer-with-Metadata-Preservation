// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {ERC721URIStorage} from "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title CrossChainNFT
 * @dev ERC721 token with access-controlled minting for cross-chain transfers.
 */
contract CrossChainNFT is ERC721URIStorage, Ownable {
    address public bridge;

    modifier onlyBridge() {
        require(msg.sender == bridge, "Caller is not the bridge");
        _;
    }

    constructor(string memory name, string memory symbol) ERC721(name, symbol) Ownable(msg.sender) {}

    /**
     * @dev Mint a new NFT. Restricted to the bridge.
     */
    function mint(address to, uint256 tokenId, string memory tokenURI) external onlyBridge {
        _safeMint(to, tokenId);
        _setTokenURI(tokenId, tokenURI);
    }

    /**
     * @dev Sets the bridge address. Callable only by the owner.
     */
    function setBridge(address _bridge) external onlyOwner {
        bridge = _bridge;
    }

    /**
     * @dev Burns a token. Callable by the owner or authorized bridge.
     */
    function burn(uint256 tokenId) external {
        require(msg.sender == bridge || _isAuthorized(_ownerOf(tokenId), msg.sender, tokenId), "Not authorized to burn");
        _burn(tokenId);
    }
}
