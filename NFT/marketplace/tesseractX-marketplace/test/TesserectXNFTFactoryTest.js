const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("TesserectXNFTFactory", async function () {
    let nftfactory;
    let owner, user1, user2;
    beforeEach(async function () {
        [owner, user1, user2] = await ethers.getSigners();
        const NftFactory = await ethers.getContractFactory(
            "TesseractXNFTFactory"
        );
        nftfactory = await NftFactory.deploy();
        await nftfactory.waitForDeployment();
    });

    it("should create multiplenft collection smart contract", async function () {
        const collection = await nftfactory.createMultipleCollection(
            "Test",
            "www.test.com",
            0
        );
        //console.log("collection", await nftfactory.collections(0));
        expect(await nftfactory.collections(0)).to.not.equal(
            "0x0000000000000000000000000000000000000000"
        );
    });

    it("should create singlenft collection smart contract", async function () {
        const collection = await nftfactory.createSingleCollection(
            "Test",
            "www.test.com",
            0
        );
        expect(await nftfactory.collections(0)).to.not.equal(
            "0x0000000000000000000000000000000000000000"
        );
    });

    it("should return collection array", async function () {
        await nftfactory.createMultipleCollection("Test", "www.test.com", 0);
        await nftfactory.createSingleCollection("Test1", "www.test1.com", 0);
        const result = await nftfactory.getCollections();
        //console.log("length", { ...result });
        expect(Object.keys({ ...result }).length).to.be.equal(2);
    });
});
