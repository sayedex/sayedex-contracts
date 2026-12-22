const hre = require("hardhat");
const sleep = (delay) => new Promise((resolve) => setTimeout(resolve, delay * 1000));

async function main() {
    const [deployer] = await hre.ethers.getSigners();

    console.log("Deploying contracts with the account:", deployer.address);
    const ImportNFT = await hre.ethers.getContractFactory(
        "TesseractXAddNFTCollection"
    );
    const importnft = await ImportNFT.deploy();
    //const token = await ethers.deployContract("Token");
    await importnft.waitForDeployment();
    //console.log("token123", token);
    await importnft.deploymentTransaction().wait(6);
    //await token.wait(6);
    console.log("TesseractXAddNFTCollection address:", await importnft.getAddress());

    // let tx = await importnft.importCollection(["0x4e1f41613c9084fdb9e34e11fae9412427480e56", "0x7bd29408f11d2bfc23c34f18275bbf23bb716bc7"], ["Terraforms", "Meebits"], ["http://mathcastles.xyz", "https://meebits.app/"]);
    if (hre.network.name != "pulse") {
        await sleep(60);

        await hre.run("verify:verify", {
            address: await importnft.getAddress(),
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
