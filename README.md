# Cross-Chain NFT Bridge (Chainlink CCIP)

This project implements a production-ready cross-chain NFT bridge using Chainlink CCIP. It allows for the transfer of NFTs between Avalanche Fuji and Arbitrum Sepolia while preserving metadata.

## Prerequisites

- [Docker](https://www.docker.com/) and [Docker Compose](https://docs.docker.com/compose/)
- [Foundry](https://book.getfoundry.sh/getting-started/installation) (for contract development/testing)
- [Node.js](https://nodejs.org/) (for CLI tool)

## Project Structure

- `src/`: Solidity smart contracts.
    - `CrossChainNFT.sol`: ERC-721 token with bridge-only minting.
    - `CCIPNFTBridge.sol`: CCIP logic for sending and receiving NFTs.
- `cli/`: Node.js CLI tool for initiating transfers.
- `docker-compose.yml`: Docker configuration for the CLI.
- `deployment.json`: Deployed contract addresses.
- `logs/`: Transfer logs.
- `data/`: Structured transfer records.

## Setup

1. Clone the repository.
2. Create a `.env` file based on `.env.example` and populate it with your private key and RPC URLs.
3. Install dependencies:
   ```bash
   npm install
   ```

## Deployment

1. Deploy `CrossChainNFT.sol` to both Avalanche Fuji and Arbitrum Sepolia.
2. Deploy `CCIPNFTBridge.sol` to both chains, providing the CCIP Router and LINK token addresses.
3. Call `setBridge` on the `CrossChainNFT` contract to authorize the bridge for minting.
4. Update `deployment.json` with the deployed addresses.

## Usage

### Transfer an NFT

To transfer an NFT from Avalanche Fuji to Arbitrum Sepolia, run:

```bash
docker-compose run cli --tokenId=1 --from=avalanche-fuji --to=arbitrum-sepolia --receiver=0xYourReceiverAddress
```

Or using npm directly:

```bash
npm run transfer -- --tokenId=1 --from=avalanche-fuji --to=arbitrum-sepolia --receiver=0xYourReceiverAddress
```

## Monitoring

- **Logs**: Check `logs/transfers.log` for detailed operation logs.
- **Records**: Check `data/nft_transfers.json` for a structured history of all transfers.

## Verification

The initial NFT with `tokenId=1` is pre-minted on Avalanche Fuji to the deployer's wallet. Use the CLI to move it across chains!
