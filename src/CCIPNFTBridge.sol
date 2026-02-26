// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {IRouterClient} from "@chainlink/contracts-ccip/src/v0.8/ccip/interfaces/IRouterClient.sol";
import {OwnerIsCreator} from "@chainlink/contracts-ccip/src/v0.8/shared/access/OwnerIsCreator.sol";
import {Client} from "@chainlink/contracts-ccip/src/v0.8/ccip/libraries/Client.sol";
import {CCIPReceiver} from "@chainlink/contracts-ccip/src/v0.8/ccip/applications/CCIPReceiver.sol";
import {IERC20} from "@chainlink/contracts-ccip/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@chainlink/contracts-ccip/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/utils/SafeERC20.sol";

interface ICrossChainNFT {
    function mint(address to, uint256 tokenId, string memory tokenURI) external;
    function burn(uint256 tokenId) external;
    function tokenURI(uint256 tokenId) external view returns (string memory);
}

/**
 * @title CCIPNFTBridge
 * @dev Handles cross-chain NFT transfers using Chainlink CCIP.
 */
contract CCIPNFTBridge is CCIPReceiver, OwnerIsCreator {
    using SafeERC20 for IERC20;

    IRouterClient private i_router;
    IERC20 private i_linkToken;
    ICrossChainNFT private i_nft;

    mapping(uint64 => address) public s_destinationBridges;

    event NFTTransferInitiated(
        uint64 indexed destinationChainSelector,
        address indexed receiver,
        uint256 tokenId,
        bytes32 messageId
    );

    event NFTReceived(
        uint64 indexed sourceChainSelector,
        address indexed receiver,
        uint256 tokenId,
        bytes32 messageId
    );

    constructor(address router, address linkToken, address nft) CCIPReceiver(router) {
        i_router = IRouterClient(router);
        i_linkToken = IERC20(linkToken);
        i_nft = ICrossChainNFT(nft);
    }

    /**
     * @dev Sets the bridge address for a destination chain.
     */
    function setDestinationBridge(uint64 chainSelector, address bridge) external onlyOwner {
        s_destinationBridges[chainSelector] = bridge;
    }

    /**
     * @dev Initiates a cross-chain NFT transfer.
     */
    function sendNFT(
        uint64 destinationChainSelector,
        address receiver,
        uint256 tokenId
    ) external returns (bytes32 messageId) {
        address destinationBridge = s_destinationBridges[destinationChainSelector];
        require(destinationBridge != address(0), "Destination bridge not set");

        string memory uri = i_nft.tokenURI(tokenId);
        
        // Burn NFT on source chain
        i_nft.burn(tokenId);

        Client.EVM2AnyMessage memory evm2AnyMessage = Client.EVM2AnyMessage({
            receiver: abi.encode(destinationBridge),
            data: abi.encode(receiver, tokenId, uri),
            tokenAmounts: new Client.EVMTokenAmount[](0),
            extraArgs: Client._argsToBytes(
                Client.EVMExtraArgsV1({gasLimit: 400_000}) // Increased gas limit for minting
            ),
            feeToken: address(i_linkToken)
        });

        uint256 fees = i_router.getFee(destinationChainSelector, evm2AnyMessage);
        i_linkToken.safeTransferFrom(msg.sender, address(this), fees);
        i_linkToken.approve(address(i_router), fees);

        messageId = i_router.ccipSend(destinationChainSelector, evm2AnyMessage);

        emit NFTTransferInitiated(destinationChainSelector, receiver, tokenId, messageId);
    }

    /**
     * @dev Receives a cross-chain NFT transfer.
     */
    function _ccipReceive(Client.Any2EVMMessage memory message) internal override {
        (address receiver, uint256 tokenId, string memory tokenURI) = abi.decode(message.data, (address, uint256, string));

        i_nft.mint(receiver, tokenId, tokenURI);

        emit NFTReceived(message.sourceChainSelector, receiver, tokenId, message.messageId);
    }

    /**
     * @dev Estimates the cost of a cross-chain transfer.
     */
    function estimateTransferCost(uint64 destinationChainSelector) external view returns (uint256) {
        address destinationBridge = s_destinationBridges[destinationChainSelector];
        Client.EVM2AnyMessage memory evm2AnyMessage = Client.EVM2AnyMessage({
            receiver: abi.encode(destinationBridge),
            data: abi.encode(address(0), 0, ""),
            tokenAmounts: new Client.EVMTokenAmount[](0),
            extraArgs: Client._argsToBytes(
                Client.EVMExtraArgsV1({gasLimit: 400_000})
            ),
            feeToken: address(i_linkToken)
        });
        return i_router.getFee(destinationChainSelector, evm2AnyMessage);
    }
}
