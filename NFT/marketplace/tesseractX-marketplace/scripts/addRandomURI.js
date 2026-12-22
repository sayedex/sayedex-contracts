const hre = require("hardhat");
let ipfsdata = require("./metadatahash.json");
const whitelistAddr = require("./whitelist_address.json");
require('dotenv').config();

// let ipfsdata = [
//     "QmZUsLCM2scXaJRQWg4SckGPnA5t7k6Ly5PQNaSCeFcRGZ",
//     "QmVWCnXunzmujGw2rHvrgEgZBiqnmcAuJXfLYoaHQhxhtp",
//     "QmT8uLFf8v7RpsnUbtjGXSrFVdY1saJoTFPvhDHDAcYyeg",
//     "QmVEoAX9nn6xtuG4oU9CeQCoTDopvK9atSGLnubhkQReSx",
//     "QmWoNNH8mEXezfQFRpT5GepvoJMK5Qjrva9bvbFaAGTotT",
//     "Qmbv4MVH7TQpmLyyTV1YYk31Q6VDBHWoY98sKNTP4rTkUW",
//     "QmahtAaEnTuL96Xz564Np8X7TZSdGfw818zvWUSCkJ5uhZ",
//     "QmeixgjEQkKyD3yK8FEibJpMk2Wc247T15dtgVvTePpU3P",
//     "QmXEMe2DNkA87gxC7J2faAC8MXCcmnwEehdfkztiqzj4mq",
//     "QmaQGELzb7C3gtzcVoBhGDdHuAzKPu8gMxUsFsWhtZ5Zyk",
//     "QmVczGwxgsBHnbcWbYHrWeqgksRgj7ajWK1VUZ8k1RMTip",
//     "QmbyhcY3wBSkucv5eotEm9XKrsxum74QPnVhuequyKfzSJ"
// ]

let supply = [4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4]

function shuffleArray(array) {
    for (let i = array.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [array[i], array[j]] = [array[j], array[i]];
    }
    return array;
}

// Function to repeat each element based on the corresponding number
function repeatElements(arr, counts) {
    const result = [];
    arr.forEach((element, index) => {
        for (let i = 0; i < counts[index]; i++) {
            result.push(element);
        }
    });
    return result;
}

async function main() {
    const randommintaddress = process.env.RANDOMMINT_ADDRESS;
    const randommintcontract = await ethers.getContractAt("TesseractXRandomMint", randommintaddress);

    // const repeatedArray = repeatElements(ipfsdata, supply);
    // const shuffledArray = shuffleArray(repeatedArray);
    // const shuffledArray = ipfsdata;

    console.log("transaction intiated...", randommintcontract.address);

    // console.log("tokeURIbefore", await randommintcontract.tokenURI(0));
    // let tx = await randommintcontract.addToWhitelist(["0xBB4f31cc232b1DD960F843FEae770A374e06F34f"]);
    // let tx = await randommintcontract.safeMintWithRandomTokenURI(2, { value: hre.ethers.parseEther("0.01") });
    // await tx.wait(1);
    // console.log("tx", tx);
    // console.log("tokeURI_0", await randommintcontract.whiteListed("0xBB4f31cc232b1DD960F843FEae770A374e06F34f"));
    console.log("tokeURI_5", await randommintcontract.tokenURI(369));

    // const index = await randommintcontract.uriIndex();
    // for (let i = Number(index); i < shuffledArray.length; i += 200) {
    //     const chunk = shuffledArray.slice(i, i + 200);
    //     //console.log("chunk", chunk, i);

    //     let tx = await randommintcontract.addRandomTokenURIs(chunk);
    //     //console.log("transaction response", tx);
    //     await tx.wait(1);
    //     //console.log("wait over");
    //     console.log("uriindex", await randommintcontract.uriIndex());
    // }

    // For whitelist
    // for (let i = 0; i < whitelistAddr.length; i += 500) {
    //     const chunk = whitelistAddr.slice(i, i + 500);
    //     //console.log("chunk", chunk, i);

    //     let tx = await randommintcontract.addToWhitelist(chunk);
    //     //console.log("transaction response", tx);
    //     await tx.wait(1);
    //     //console.log("wait over");
    //     console.log("white listed", i + chunk.length);
    // }


    // console.log("uriindex", await randommintcontract.safeMintWithRandomTokenURI(2, { value: ethers.parseEther("0.02") }));
    // console.log("uriindex", await randommintcontract.tokenURI(3));
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
