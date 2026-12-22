const hre = require("hardhat");

const sleep = (delay) => new Promise((resolve) => setTimeout(resolve, delay * 1000));

async function main() {
    const [deployer] = await hre.ethers.getSigners();

    console.log("Deploying contracts with the account:", deployer.address);
    const NftFactory = await hre.ethers.getContractFactory(
        "TesseractXDropFactory"
    );
    const nftfactory = await NftFactory.deploy();
    //const token = await ethers.deployContract("Token");
    await nftfactory.waitForDeployment();
    //console.log("token123", token);
    await nftfactory.deploymentTransaction().wait(3);
    //await token.wait(6);
    console.log("DropFactory address:", await nftfactory.getAddress());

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
