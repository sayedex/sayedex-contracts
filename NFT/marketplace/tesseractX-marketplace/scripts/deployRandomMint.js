const hre = require("hardhat");
require('dotenv').config();

const sleep = (delay) => new Promise((resolve) => setTimeout(resolve, delay * 1000));

async function main() {
    const [deployer] = await hre.ethers.getSigners();
    const feeAddress = process.env.FEE_ADDRESS;
    console.log("Deploying contracts with the account:", deployer.address);
    const RandomMint = await hre.ethers.getContractFactory(
        "TesseractXRandomMint"
    );
    const randommint = await RandomMint.deploy(feeAddress);
    await randommint.waitForDeployment();
    await randommint.deploymentTransaction().wait(6);
    console.log("TesseractXRandomMint address:", await randommint.getAddress());

    if (hre.network.name != "pulse") {
        await sleep(60);

        await hre.run("verify:verify", {
            address: await nftfactory.getAddress(),
            constructorArguments: [],
        });
    }

}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });
