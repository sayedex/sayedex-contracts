require("@nomicfoundation/hardhat-toolbox");
require("dotenv").config();

/** @type import('hardhat/config').HardhatUserConfig */
module.exports = {
    solidity: {
        version: "0.8.23",
        settings: {
            optimizer: {
                enabled: true,
                runs: 200,
            },
        },
    },
    networks: {
        pulse: {
            url: process.env.PULSE_NODE_URL,
            accounts: [process.env.PRIVATE_KEY],
        },
        ethereum: {
            url: process.env.ETHEREUM_NODE_URL,
            accounts: [process.env.PRIVATE_KEY],
        },
        base: {
            url: process.env.BASE_NODE_URL,
            accounts: [process.env.PRIVATE_KEY],
        },
        baseSepolia: {
            url: process.env.BASE_NODE_URL,
            accounts: [process.env.PRIVATE_KEY],
        },
        mumbai: {
            url: process.env.MUMBAI_RPC,
            accounts: [process.env.PRIVATE_KEY],
        }
    },
    etherscan: {
        apiKey: {
            pulse: process.env.PULSE_API_KEY,
            mainnet: process.env.ETHEREUM_API_KEY,
            ethereum: process.env.ETHEREUM_API_KEY,
            base: process.env.BASE_API_KEY,
            baseSepolia: process.env.BASE_API_KEY,
            polygonMumbai: process.env.MUMBAI_API_KEY,
            sepolia: process.env.ETHEREUM_API_KEY
        },
        customChains: [
            {
                network: "pulse",
                chainId: 943,
                urls: {
                    apiURL: "https://scan.v4.testnet.pulsechain.com/api",
                    browserURL: "https://scan.v4.testnet.pulsechain.com/",
                },
            },
            {
                network: "baseSepolia",
                chainId: 84532,
                urls: {
                    apiURL: "https://api-sepolia.basescan.org/api",
                    browserURL: "https://sepolia.basescan.org/",
                },
            },
        ],
    },
};
