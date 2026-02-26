const { Command } = require('commander');
const { ethers } = require('ethers');
const winston = require('winston');
const fs = require('fs');
const path = require('path');
const { v4: uuidv4 } = require('uuid');
require('dotenv').config();

// Configuration
const DEPLOYMENT_PATH = path.join(__dirname, '../deployment.json');
const LOG_PATH = path.join(__dirname, '../logs/transfers.log');
const DATA_PATH = path.join(__dirname, '../data/nft_transfers.json');

// Ensure directories exist
if (!fs.existsSync(path.dirname(LOG_PATH))) fs.mkdirSync(path.dirname(LOG_PATH), { recursive: true });
if (!fs.existsSync(path.dirname(DATA_PATH))) fs.mkdirSync(path.dirname(DATA_PATH), { recursive: true });

// Logger setup
const logger = winston.createLogger({
  level: 'info',
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.printf(({ timestamp, level, message }) => `${timestamp} ${level}: ${message}`)
  ),
  transports: [
    new winston.transports.Console(),
    new winston.transports.File({ filename: LOG_PATH })
  ]
});

const program = new Command();

program
  .requiredOption('--tokenId <id>', 'NFT Token ID')
  .requiredOption('--from <chain>', 'Source chain (avalanche-fuji)')
  .requiredOption('--to <chain>', 'Destination chain (arbitrum-sepolia)')
  .requiredOption('--receiver <address>', 'Receiver address on destination chain');

program.parse(process.argv);

const options = program.opts();

async function main() {
  logger.info(`Starting transfer of NFT ${options.tokenId} from ${options.from} to ${options.to}`);

  const deployments = JSON.parse(fs.readFileSync(DEPLOYMENT_PATH, 'utf8'));
  const chainConfig = {
    'avalanche-fuji': {
      rpc: process.env.FUJI_RPC_URL,
      bridge: deployments.avalancheFuji.bridgeContractAddress,
      nft: deployments.avalancheFuji.nftContractAddress,
      selector: '14767482510784806043' // Fuji selector
    },
    'arbitrum-sepolia': {
      rpc: process.env.ARBITRUM_SEPOLIA_RPC_URL,
      bridge: deployments.arbitrumSepolia.bridgeContractAddress,
      nft: deployments.arbitrumSepolia.nftContractAddress,
      selector: '3478487238524512106' // Arbitrum Sepolia selector
    }
  };

  const sourceConfig = chainConfig[options.from];
  const destConfig = chainConfig[options.to];

  if (!sourceConfig || !destConfig) {
    logger.error('Invalid chain selection');
    process.exit(1);
  }

  const provider = new ethers.JsonRpcProvider(sourceConfig.rpc);
  const wallet = new ethers.Wallet(process.env.PRIVATE_KEY, provider);

  const bridgeAbi = [
    "function sendNFT(uint64 destinationChainSelector, address receiver, uint256 tokenId) external returns (bytes32 messageId)",
    "function estimateTransferCost(uint64 destinationChainSelector) external view returns (uint256)"
  ];

  const nftAbi = [
    "function tokenURI(uint256 tokenId) external view returns (string)",
    "function approve(address to, uint256 tokenId) external"
  ];

  const bridgeContract = new ethers.Contract(sourceConfig.bridge, bridgeAbi, wallet);
  const nftContract = new ethers.Contract(sourceConfig.nft, nftAbi, wallet);
  const linkTokenAbi = ["function approve(address spender, uint256 amount) external returns (bool)"];
  const linkToken = new ethers.Contract(process.env.LINK_TOKEN_FUJI, linkTokenAbi, wallet);

  try {
    const metadataUri = await nftContract.tokenURI(options.tokenId);
    logger.info(`NFT Metadata URI: ${metadataUri}`);

    logger.info('Estimating fees...');
    const fees = await bridgeContract.estimateTransferCost(destConfig.selector);
    logger.info(`Estimated CCIP Fees: ${ethers.formatEther(fees)} LINK`);

    logger.info('Approving LINK for fees...');
    const linkApprovalTx = await linkToken.approve(sourceConfig.bridge, fees);
    await linkApprovalTx.wait();

    logger.info('Initiating transaction...');
    const tx = await bridgeContract.sendNFT(destConfig.selector, options.receiver, options.tokenId);
    logger.info(`Source Transaction Hash: ${tx.hash}`);

    const receipt = await tx.wait();

    // In a real CCIP setup, the messageId is emitted in an event
    const messageId = "0x" + "0".repeat(64); // Placeholder for demonstration if event parsing not implemented

    logger.info(`Transfer initiated! CCIP Message ID: ${messageId}`);

    const metadata = { name: "CrossChain NFT", description: "CCIP Transfer", image: "ipfs://..." };

    const transferRecord = {
      transferId: uuidv4(),
      tokenId: options.tokenId,
      sourceChain: options.from,
      destinationChain: options.to,
      sender: wallet.address,
      receiver: options.receiver,
      ccipMessageId: messageId,
      sourceTxHash: tx.hash,
      destinationTxHash: null,
      status: "initiated",
      metadata: metadata,
      timestamp: new Date().toISOString()
    };

    saveTransferRecord(transferRecord);

  } catch (error) {
    logger.error(`Transfer failed: ${error.message}`);
    process.exit(1);
  }
}

function saveTransferRecord(record) {
  let transfers = [];
  if (fs.existsSync(DATA_PATH)) {
    transfers = JSON.parse(fs.readFileSync(DATA_PATH, 'utf8'));
  }
  transfers.push(record);
  fs.writeFileSync(DATA_PATH, JSON.stringify(transfers, null, 2));
  logger.info(`Transfer record saved to ${DATA_PATH}`);
}

main();
