const hre = require("hardhat");
require('dotenv').config();

const sleep = (delay) => new Promise((resolve) => setTimeout(resolve, delay * 1000));

async function main() {
    const subcription_id = process.env.SUBSCRIPTION_ID;
    const vrfcoordinator = process.env.VRFCOORDINATOR;
    const keyhash = process.env.KEYHASH;
    const feeAddress = process.env.MARKETPLACEADDRESS;
    const endAddress = process.env.END_ADDRESS;

    const [deployer] = await hre.ethers.getSigners();

    console.log("Deploying contracts with the account:", deployer.address);
    const TesseractXLottery = await hre.ethers.getContractFactory(
        "TrustlessLottery"
    );
    const tesseractxlottery = await TesseractXLottery.deploy(subcription_id, vrfcoordinator, keyhash, feeAddress, endAddress);

    await tesseractxlottery.waitForDeployment();

    await tesseractxlottery.deploymentTransaction().wait(3);

    console.log("TrustlessLottery address:", await tesseractxlottery.getAddress());

    // const Lottery = await hre.ethers.getContractAt("TrustlessLottery", "0xdAFf13AcEe42fd2Aa81328469647f0deB7d5212d");

    //const tx = await Lottery.connect(deployer).endLottery(1);
    // const tx = await Lottery.connect(deployer).enterLottery(2000, "0x0000000000000000000000000000000000000000", { value: hre.ethers.parseEther("0.02000") });
    // await tx.wait();
    // const gasEstimate = await Lottery.connect(deployer).enterLottery.estimateGas(
    //     2000,
    //     "0x0000000000000000000000000000000000000000",
    //     { value: hre.ethers.parseEther("0.02000") }
    // );

    // console.log(`Estimated Gas: ${gasEstimate.toString()}`);
    // console.log("Lottery ended");

    if (hre.network.name != "pulse") {
        await sleep(120);

        await hre.run("verify:verify", {
            address: await tesseractxlottery.getAddress(),
            constructorArguments: [subcription_id, vrfcoordinator, keyhash, feeAddress, endAddress],
        });
    }

}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });
