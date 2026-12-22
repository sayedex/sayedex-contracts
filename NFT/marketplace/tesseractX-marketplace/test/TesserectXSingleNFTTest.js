const { expect } = require("chai");
const { ethers } = require("hardhat");
//const singlenft_abi =
//    require("../artifacts/contracts/NFT/TesseractXSingleNFT.sol/TesseractXSingleNFT.json").abi;

describe("TesseractXSingleNFT", async function () {
    let nftfactory, singlenftcollection;
    let owner, user1, user2;
    beforeEach(async function () {
        [owner, user1, user2] = await ethers.getSigners();
        const NftFactory = await ethers.getContractFactory(
            "TesseractXNFTFactory"
        );
        nftfactory = await NftFactory.deploy();
        await nftfactory.waitForDeployment();

        const SingleNFT = await ethers.getContractFactory(
            "TesseractXSingleNFT"
        );
        await nftfactory.createSingleCollection("Test", "www.test.com", 0);
        //console.log(await nftfactory.collections(0));
        singlenftcollection = SingleNFT.attach(await nftfactory.collections(0));

        // singlenftcollection = await ethers.getContractAt(singlenft_abi);
    });

    it("should add item to collection", async function () {
        await singlenftcollection.addItem("www.token1.com".toString());
        //console.log("ownerof", await singlenftcollection.ownerOf(0));
        expect(await singlenftcollection.ownerOf(0)).to.be.equal(
            await owner.getAddress()
        );
        expect(
            await singlenftcollection.balanceOf(await owner.getAddress())
        ).to.equal(1);
    });

    it("only owner should be allow to addItem", async function () {
        await expect(
            singlenftcollection
                .connect(user1)
                .addItem("www.token1.com".toString())
        ).to.rejectedWith("caller is not the owner");
    });

    it("should set collection uri", async function () {
        await singlenftcollection.setCollectionURI("www.test1.com".toString());

        expect(await singlenftcollection.contractURI()).to.be.equal(
            "www.test1.com"
        );
    });

    it("should only allow owner to set collection uri", async function () {
        await expect(
            singlenftcollection
                .connect(user1)
                .setCollectionURI("www.test1.com".toString())
        ).to.rejectedWith("caller is not the owner");
    });

    // it("should set name of collection", async function () {
    //     await singlenftcollection.setName("test1".toString());

    //     expect(await singlenftcollection.collection_name()).to.be.equal(
    //         "test1"
    //     );
    // });

    it("should burn nft from collection", async function () {
        await singlenftcollection.addItem("www.token1.com".toString());
        await singlenftcollection.burn(0);

        expect(
            await singlenftcollection.balanceOf(await owner.getAddress())
        ).to.equal(0);
    });

    it("should only allow owner to burn nft from collection", async function () {
        await singlenftcollection.addItem("www.token1.com".toString());
        await expect(
            singlenftcollection.connect(user1).burn(0)
        ).to.revertedWith("only owner can burn");
    });

    it("should only allow owner to burn nft If that id exist", async function () {
        await singlenftcollection.addItem("www.token1.com".toString());
        await expect(
            singlenftcollection.connect(user1).burn(1)
        ).to.revertedWith("Token ID is invalid");
    });

    it("should set token uri", async function () {
        await singlenftcollection.addItem("www.token1.com".toString());
        await singlenftcollection.setTokenURI(0, "www.token0.com");
        expect(await singlenftcollection.tokenURI(0)).to.be.equal(
            "www.token0.com"
        );
    });

    it("should only allow owner to set uri If that id exist", async function () {
        await singlenftcollection.addItem("www.token1.com".toString());
        await expect(
            singlenftcollection.setTokenURI(2, "www.token0.com")
        ).to.revertedWith("ERC721Metadata: URI query for nonexistent token");
    });

    it("should only allow owner to set token uri", async function () {
        await expect(
            singlenftcollection.connect(user1).setTokenURI(0, "www.token0.com")
        ).to.revertedWith("caller is not the owner");
    });

    it("should revert if token id does not exist for tokenURI", async function () {
        await expect(singlenftcollection.tokenURI(2)).to.revertedWith(
            "ERC721Metadata: URI query for nonexistent token"
        );
    });

    it("should transfer ownership", async function () {
        await singlenftcollection.transferOwner(await user1.getAddress());
        expect(await singlenftcollection.owner()).to.be.equal(
            await user1.getAddress()
        );
    });

    it("should only allow owner to set new ownership", async function () {
        await expect(
            singlenftcollection
                .connect(user1)
                .transferOwner(await user1.getAddress())
        ).to.revertedWith("caller is not the owner");
    });
});
