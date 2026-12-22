const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("TesseractXSingleNFT", async function () {
    let nftfactory, multiplenftcollection;
    let owner, user1, user2;

    beforeEach(async function () {
        [owner, user1, user2] = await ethers.getSigners();
        const NftFactory = await ethers.getContractFactory(
            "TesseractXNFTFactory"
        );
        nftfactory = await NftFactory.deploy();
        await nftfactory.waitForDeployment();

        const MultipleNFT = await ethers.getContractFactory(
            "TesseractXMultipleNFT"
        );
        await nftfactory.createMultipleCollection("Test", "www.test.com", 0);
        multiplenftcollection = MultipleNFT.attach(
            await nftfactory.collections(0)
        );
    });

    it("should add item to collection", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        expect(
            await multiplenftcollection.balanceOf(await owner.getAddress(), 0)
        ).to.equal(100);
    });

    it("only owner should be allow to addItem", async function () {
        await expect(
            multiplenftcollection
                .connect(user1)
                .addItem(100, "www.token1.com".toString())
        ).to.rejectedWith("caller is not the owner");
    });

    it("only allow to add if supply is greater than zero", async function () {
        await expect(
            multiplenftcollection.addItem(0, "www.token1.com".toString())
        ).to.rejectedWith("supply can not be 0");
    });

    it("should set collection uri", async function () {
        await multiplenftcollection.setCollectionURI(
            "www.test1.com".toString()
        );

        expect(await multiplenftcollection.contractURI()).to.be.equal(
            "www.test1.com"
        );
    });

    it("should only allow owner to set collection uri", async function () {
        await expect(
            multiplenftcollection
                .connect(user1)
                .setCollectionURI("www.test1.com".toString())
        ).to.rejectedWith("caller is not the owner");
    });

    it("should set name of collection", async function () {
        await multiplenftcollection.setName("test1".toString());

        expect(await multiplenftcollection.name()).to.be.equal("test1");
    });

    it("should return contract URI", async function () {
        expect(await multiplenftcollection.contractURI()).to.equal(
            "www.test.com"
        );
    });

    it("should set coustomURI", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await multiplenftcollection.setCustomURI(0, "www.test1.com".toString());
        expect(await multiplenftcollection.uri(0)).to.be.equal("www.test1.com");
    });

    it("should only allow owner to set coustomURI", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await expect(
            multiplenftcollection
                .connect(user1)
                .setCustomURI(0, "www.test1.com".toString())
        ).to.revertedWith("caller is not the owner");
    });

    it("should only allow owner to set coustomURI if token exist", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await expect(
            multiplenftcollection.setCustomURI(1, "www.test1.com".toString())
        ).to.revertedWith("ERC1155Tradable#uri: NONEXISTENT_TOKEN");
    });

    it("should return coustomURI", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        expect(await multiplenftcollection.uri(0)).to.equal("www.token1.com");
    });

    it("should only return coustomURI if token exist", async function () {
        await expect(multiplenftcollection.uri(1)).to.revertedWith(
            "ERC1155Tradable#uri: NONEXISTENT_TOKEN"
        );
    });

    it("should transfer ownership", async function () {
        await multiplenftcollection.transferOwner(await user1.getAddress());
        expect(await multiplenftcollection.owner()).to.be.equal(
            await user1.getAddress()
        );
    });

    it("should only allow owner to set new ownership", async function () {
        await expect(
            multiplenftcollection
                .connect(user1)
                .transferOwner(await user1.getAddress())
        ).to.revertedWith("caller is not the owner");
    });

    it("shoud return total supply of token", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        const result = await multiplenftcollection.totalSupply(0);
        expect(result).to.be.equal(100);
    });

    it("shoud only return total supply of token if token exist", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await expect(multiplenftcollection.totalSupply(1)).to.revertedWith(
            "ERC1155Tradable#uri: NONEXISTENT_TOKEN"
        );
    });

    it("should burn nft from collection", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await multiplenftcollection.burn(0, 50);
        expect(
            await multiplenftcollection.balanceOf(await owner.getAddress(), 0)
        ).to.equal(50);
    });

    it("should only allow owner to burn nft from collection", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await expect(
            multiplenftcollection.connect(user1).burn(0, 50)
        ).to.be.revertedWith("Only owner can burn");
    });

    it("should only allow owner to burn nft from collection if it has that balance", async function () {
        await multiplenftcollection.addItem(100, "www.token1.com".toString());
        await expect(multiplenftcollection.burn(0, 150)).to.be.revertedWith(
            "invalid amount : amount have to be smaller than the balance"
        );
    });

    it("should return true for supported interface", async function () {
        expect(await multiplenftcollection.supportsInterface("0x01ffc9a7")).to
            .be.true;
    });
});
