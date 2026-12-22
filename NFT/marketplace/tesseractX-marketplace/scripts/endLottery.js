const { ethers } = require('ethers');
require('dotenv').config();
const fs = require('fs');
const path = require('path');

// Load ABI from the contract artifact
const contractABI = JSON.parse(
    fs.readFileSync(
        path.join(__dirname, '../artifacts/contracts/TesseractXLottery.sol/TesseractXLottery.json')
    )
).abi;

// Configuration
const CONFIG = {
    RPC_URL: process.env.RPC_URL,
    PRIVATE_KEY: process.env.PRIVATE_KEY,
    LOTTERY_CONTRACT_ADDRESS: process.env.LOTTERY_CONTRACT_ADDRESS,
    MAX_RETRIES: 3,
    RETRY_DELAY: 60 * 1000, // 1 minute
    GAS_PRICE_BUFFER: 20, // 20% buffer on gas price
};

// Validate environment variables
function validateConfig() {
    const requiredEnvVars = ['RPC_URL', 'PRIVATE_KEY', 'LOTTERY_CONTRACT_ADDRESS'];
    const missing = requiredEnvVars.filter(envVar => !CONFIG[envVar]);

    if (missing.length > 0) {
        throw new Error(`Missing required environment variables: ${missing.join(', ')}`);
    }
}

// Setup provider and contract instance
function setupContract() {
    try {
        const provider = new ethers.JsonRpcProvider(CONFIG.RPC_URL);
        const wallet = new ethers.Wallet(CONFIG.PRIVATE_KEY, provider);
        const contract = new ethers.Contract(CONFIG.LOTTERY_CONTRACT_ADDRESS, contractABI, wallet);
        return { provider, contract, wallet };
    } catch (error) {
        throw new Error(`Failed to setup contract: ${error.message}`);
    }
}

// Retry mechanism for contract calls
async function withRetry(operation) {
    let lastError;

    for (let attempt = 1; attempt <= CONFIG.MAX_RETRIES; attempt++) {
        try {
            return await operation();
        } catch (error) {
            lastError = error;
            console.error(`Attempt ${attempt} failed:`, error.message);

            if (attempt < CONFIG.MAX_RETRIES) {
                console.log(`Retrying in ${CONFIG.RETRY_DELAY / 1000} seconds...`);
                await new Promise(resolve => setTimeout(resolve, CONFIG.RETRY_DELAY));
            }
        }
    }

    throw new Error(`Operation failed after ${CONFIG.MAX_RETRIES} attempts. Last error: ${lastError.message}`);
}

// End the lottery
async function endLottery(contract, provider, lotteryId) {
    console.log(`Ending lottery ${lotteryId}...`);

    try {
        // Get current gas price and add buffer
        const gasPrice = await provider.getFeeData();
        const bufferedGasPrice = gasPrice.gasPrice * (100 + CONFIG.GAS_PRICE_BUFFER) / 100;

        // Prepare transaction with optimal gas settings
        const tx = await withRetry(() =>
            contract.endLottery(lotteryId, {
                gasLimit: 500000,
                gasPrice: bufferedGasPrice
            })
        );

        console.log(`End lottery transaction submitted: ${tx.hash}`);

        // Wait for transaction confirmation
        const receipt = await tx.wait();
        console.log(`Transaction confirmed in block ${receipt.blockNumber}`);

        // Check for winner event
        const winnerEvent = receipt.logs
            .filter(log => contract.interface.parseLog(log))
            .find(log => log.fragment.name === 'WinnerSelected');

        if (winnerEvent) {
            const { winner } = winnerEvent.args;
            console.log(`Winner selected: ${winner}`);
        }
    } catch (error) {
        console.error('Error ending lottery:', error);
        throw error;
    }
}

// Check for unclaimed prizes and handle rollovers
async function checkAndHandleRollovers(contract, provider) {
    try {
        const currentLotteryId = Number(await contract.getCurrentLotteryId());

        // Check previous lotteries for unclaimed prizes
        // We'll check from currentLotteryId-1 backwards
        for (let i = currentLotteryId - 1; i > 0; i--) {
            const lotteryInfo = await contract.getLotteryInfo(i);
            const currentTime = Math.floor(Date.now() / 1000);

            // If lottery has a winner, isn't claimed, and claim period has expired
            if (
                lotteryInfo.winner !== ethers.ZeroAddress &&
                !lotteryInfo.claimed &&
                currentTime > Number(lotteryInfo.claimDeadline)
            ) {
                console.log(`Found unclaimed prize for lottery ${i}. Processing rollover...`);

                try {
                    // Get current gas price and add buffer
                    const gasPrice = await provider.getFeeData();
                    const bufferedGasPrice = gasPrice.gasPrice * (100 + CONFIG.GAS_PRICE_BUFFER) / 100;

                    // Call rollover function
                    const tx = await withRetry(() =>
                        contract.rollover(i, {
                            gasLimit: 500000,
                            gasPrice: bufferedGasPrice
                        })
                    );

                    console.log(`Rollover transaction submitted: ${tx.hash}`);
                    const receipt = await tx.wait();
                    console.log(`Rollover confirmed in block ${receipt.blockNumber} for lottery ${i}`);
                } catch (error) {
                    console.error(`Error processing rollover for lottery ${i}:`, error);
                }
            }
        }
    } catch (error) {
        console.error('Error checking for rollovers:', error);
    }
}

// Modify the scheduleNextLotteryEnd function to include rollover checks
async function scheduleNextLotteryEnd(contract, provider) {
    try {
        const currentLotteryId = await contract.getCurrentLotteryId();
        const lotteryInfo = await contract.getLotteryInfo(currentLotteryId);
        const currentTime = Math.floor(Date.now() / 1000);
        const endTime = Number(lotteryInfo.endTime);

        // Check for rollovers first
        await checkAndHandleRollovers(contract, provider);

        if (currentTime >= endTime) {
            // If we're past end time, end the lottery immediately
            await endLottery(contract, provider, currentLotteryId);
            //check for rollovers after ending lottery
            await checkAndHandleRollovers(contract, provider);
            // Schedule next lottery end
            setTimeout(() => scheduleNextLotteryEnd(contract, provider), 300000);
        } else {
            // Calculate exact delay needed
            const delayMs = (endTime - currentTime) * 1000;
            console.log(`Current lottery ${currentLotteryId} will end in ${delayMs / 1000} seconds`);

            // Schedule the end lottery call
            setTimeout(async () => {
                try {
                    await endLottery(contract, provider, currentLotteryId);
                    // Check for rollovers after ending lottery
                    await checkAndHandleRollovers(contract, provider);
                    // Schedule next lottery end
                    setTimeout(() => scheduleNextLotteryEnd(contract, provider), 300000);
                } catch (error) {
                    console.error('Error in scheduled lottery end:', error);
                    // Retry after short delay if failed
                    setTimeout(() => scheduleNextLotteryEnd(contract, provider), 30000);
                }
            }, delayMs);
        }
    } catch (error) {
        console.error('Error scheduling next lottery:', error);
        // Retry after short delay if failed
        setTimeout(() => scheduleNextLotteryEnd(contract, provider), 30000);
    }
}

// Main function
async function main() {
    try {
        validateConfig();
        const { provider, contract } = setupContract();

        console.log('Starting lottery management script...');
        console.log('Checking for any pending rollovers...');

        // Check for rollovers on startup
        await checkAndHandleRollovers(contract, provider);

        // Start scheduling lottery ends
        await scheduleNextLotteryEnd(contract, provider);

    } catch (error) {
        console.error('Fatal error:', error);
        process.exit(1);
    }
}

// Handle process termination
process.on('SIGINT', () => {
    console.log('Process terminated. Cleaning up...');
    process.exit(0);
});

process.on('uncaughtException', (error) => {
    console.error('Uncaught exception:', error);
    process.exit(1);
});

// Start the script
main().catch(console.error);
