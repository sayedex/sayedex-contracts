const hre = require("hardhat");
const { MerkleTree } = require('merkletreejs');
const { keccak256, AbiCoder } = hre.ethers;
const dropabi = [
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_defaultAdmin",
                "type": "address"
            },
            {
                "internalType": "string",
                "name": "_name",
                "type": "string"
            },
            {
                "internalType": "string",
                "name": "_symbol",
                "type": "string"
            },
            {
                "internalType": "address",
                "name": "_royaltyRecipient",
                "type": "address"
            },
            {
                "internalType": "uint128",
                "name": "_royaltyBps",
                "type": "uint128"
            },
            {
                "internalType": "address",
                "name": "_primarySaleRecipient",
                "type": "address"
            }
        ],
        "stateMutability": "nonpayable",
        "type": "constructor"
    },
    {
        "inputs": [],
        "name": "ApprovalCallerNotOwnerNorApproved",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "ApprovalQueryForNonexistentToken",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "ApprovalToCurrentOwner",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "ApproveToCaller",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "BalanceQueryForZeroAddress",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "index",
                "type": "uint256"
            }
        ],
        "name": "BatchMintInvalidBatchId",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "BatchMintInvalidTokenId",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "batchId",
                "type": "uint256"
            }
        ],
        "name": "BatchMintMetadataFrozen",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "ContractMetadataUnauthorized",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "recipient",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "value",
                "type": "uint256"
            }
        ],
        "name": "CurrencyTransferLibFailedNativeTransfer",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "bytes32",
                "name": "expected",
                "type": "bytes32"
            },
            {
                "internalType": "bytes32",
                "name": "actual",
                "type": "bytes32"
            }
        ],
        "name": "DelayedRevealIncorrectResultHash",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "DelayedRevealNothingToReveal",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "expected",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "actual",
                "type": "uint256"
            }
        ],
        "name": "DropClaimExceedLimit",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "expected",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "actual",
                "type": "uint256"
            }
        ],
        "name": "DropClaimExceedMaxSupply",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "expectedCurrency",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "expectedPricePerToken",
                "type": "uint256"
            },
            {
                "internalType": "address",
                "name": "actualCurrency",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "actualExpectedPricePerToken",
                "type": "uint256"
            }
        ],
        "name": "DropClaimInvalidTokenPrice",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "expected",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "actual",
                "type": "uint256"
            }
        ],
        "name": "DropClaimNotStarted",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "DropExceedMaxSupply",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "DropNoActiveCondition",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "DropUnauthorized",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "LazyMintInvalidAmount",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "LazyMintUnauthorized",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "MintToZeroAddress",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "MintZeroQuantity",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "OwnableUnauthorized",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "OwnerQueryForNonexistentToken",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "recipient",
                "type": "address"
            }
        ],
        "name": "PrimarySaleInvalidRecipient",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "PrimarySaleUnauthorized",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "max",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "actual",
                "type": "uint256"
            }
        ],
        "name": "RoyaltyExceededMaxFeeBps",
        "type": "error"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "recipient",
                "type": "address"
            }
        ],
        "name": "RoyaltyInvalidRecipient",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "RoyaltyUnauthorized",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "TransferCallerNotOwnerNorApproved",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "TransferFromIncorrectOwner",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "TransferToNonERC721ReceiverImplementer",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "TransferToZeroAddress",
        "type": "error"
    },
    {
        "inputs": [],
        "name": "URIQueryForNonexistentToken",
        "type": "error"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "owner",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "address",
                "name": "approved",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "Approval",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "owner",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "address",
                "name": "operator",
                "type": "address"
            },
            {
                "indexed": false,
                "internalType": "bool",
                "name": "approved",
                "type": "bool"
            }
        ],
        "name": "ApprovalForAll",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": false,
                "internalType": "uint256",
                "name": "_fromTokenId",
                "type": "uint256"
            },
            {
                "indexed": false,
                "internalType": "uint256",
                "name": "_toTokenId",
                "type": "uint256"
            }
        ],
        "name": "BatchMetadataUpdate",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "components": [
                    {
                        "internalType": "uint256",
                        "name": "startTimestamp",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "maxClaimableSupply",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "supplyClaimed",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "quantityLimitPerWallet",
                        "type": "uint256"
                    },
                    {
                        "internalType": "bytes32",
                        "name": "merkleRoot",
                        "type": "bytes32"
                    },
                    {
                        "internalType": "uint256",
                        "name": "pricePerToken",
                        "type": "uint256"
                    },
                    {
                        "internalType": "address",
                        "name": "currency",
                        "type": "address"
                    },
                    {
                        "internalType": "string",
                        "name": "metadata",
                        "type": "string"
                    }
                ],
                "indexed": false,
                "internalType": "struct IClaimCondition.ClaimCondition",
                "name": "condition",
                "type": "tuple"
            },
            {
                "indexed": false,
                "internalType": "bool",
                "name": "resetEligibility",
                "type": "bool"
            }
        ],
        "name": "ClaimConditionUpdated",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": false,
                "internalType": "string",
                "name": "prevURI",
                "type": "string"
            },
            {
                "indexed": false,
                "internalType": "string",
                "name": "newURI",
                "type": "string"
            }
        ],
        "name": "ContractURIUpdated",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "newRoyaltyRecipient",
                "type": "address"
            },
            {
                "indexed": false,
                "internalType": "uint256",
                "name": "newRoyaltyBps",
                "type": "uint256"
            }
        ],
        "name": "DefaultRoyalty",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [],
        "name": "MetadataFrozen",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "prevOwner",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "address",
                "name": "newOwner",
                "type": "address"
            }
        ],
        "name": "OwnerUpdated",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "recipient",
                "type": "address"
            }
        ],
        "name": "PrimarySaleRecipientUpdated",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            },
            {
                "indexed": true,
                "internalType": "address",
                "name": "royaltyRecipient",
                "type": "address"
            },
            {
                "indexed": false,
                "internalType": "uint256",
                "name": "royaltyBps",
                "type": "uint256"
            }
        ],
        "name": "RoyaltyForToken",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "uint256",
                "name": "index",
                "type": "uint256"
            },
            {
                "indexed": false,
                "internalType": "string",
                "name": "revealedURI",
                "type": "string"
            }
        ],
        "name": "TokenURIRevealed",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "claimer",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "address",
                "name": "receiver",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "uint256",
                "name": "startTokenId",
                "type": "uint256"
            },
            {
                "indexed": false,
                "internalType": "uint256",
                "name": "quantityClaimed",
                "type": "uint256"
            }
        ],
        "name": "TokensClaimed",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "uint256",
                "name": "startTokenId",
                "type": "uint256"
            },
            {
                "indexed": false,
                "internalType": "uint256",
                "name": "endTokenId",
                "type": "uint256"
            },
            {
                "indexed": false,
                "internalType": "string",
                "name": "baseURI",
                "type": "string"
            },
            {
                "indexed": false,
                "internalType": "bytes",
                "name": "encryptedBaseURI",
                "type": "bytes"
            }
        ],
        "name": "TokensLazyMinted",
        "type": "event"
    },
    {
        "anonymous": false,
        "inputs": [
            {
                "indexed": true,
                "internalType": "address",
                "name": "from",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "address",
                "name": "to",
                "type": "address"
            },
            {
                "indexed": true,
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "Transfer",
        "type": "event"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "to",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "approve",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "owner",
                "type": "address"
            }
        ],
        "name": "balanceOf",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "name": "batchFrozen",
        "outputs": [
            {
                "internalType": "bool",
                "name": "",
                "type": "bool"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_tokenId",
                "type": "uint256"
            }
        ],
        "name": "burn",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_receiver",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "_quantity",
                "type": "uint256"
            },
            {
                "internalType": "address",
                "name": "_currency",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "_pricePerToken",
                "type": "uint256"
            },
            {
                "components": [
                    {
                        "internalType": "bytes32[]",
                        "name": "proof",
                        "type": "bytes32[]"
                    },
                    {
                        "internalType": "uint256",
                        "name": "quantityLimitPerWallet",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "pricePerToken",
                        "type": "uint256"
                    },
                    {
                        "internalType": "address",
                        "name": "currency",
                        "type": "address"
                    }
                ],
                "internalType": "struct IDropSinglePhase.AllowlistProof",
                "name": "_allowlistProof",
                "type": "tuple"
            },
            {
                "internalType": "bytes",
                "name": "_data",
                "type": "bytes"
            }
        ],
        "name": "claim",
        "outputs": [],
        "stateMutability": "payable",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "claimCondition",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "startTimestamp",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "maxClaimableSupply",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "supplyClaimed",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "quantityLimitPerWallet",
                "type": "uint256"
            },
            {
                "internalType": "bytes32",
                "name": "merkleRoot",
                "type": "bytes32"
            },
            {
                "internalType": "uint256",
                "name": "pricePerToken",
                "type": "uint256"
            },
            {
                "internalType": "address",
                "name": "currency",
                "type": "address"
            },
            {
                "internalType": "string",
                "name": "metadata",
                "type": "string"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "contractURI",
        "outputs": [
            {
                "internalType": "string",
                "name": "",
                "type": "string"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "bytes",
                "name": "data",
                "type": "bytes"
            },
            {
                "internalType": "bytes",
                "name": "key",
                "type": "bytes"
            }
        ],
        "name": "encryptDecrypt",
        "outputs": [
            {
                "internalType": "bytes",
                "name": "result",
                "type": "bytes"
            }
        ],
        "stateMutability": "pure",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "name": "encryptedData",
        "outputs": [
            {
                "internalType": "bytes",
                "name": "",
                "type": "bytes"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "getApproved",
        "outputs": [
            {
                "internalType": "address",
                "name": "",
                "type": "address"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "getBaseURICount",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_index",
                "type": "uint256"
            }
        ],
        "name": "getBatchIdAtIndex",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "getDefaultRoyaltyInfo",
        "outputs": [
            {
                "internalType": "address",
                "name": "",
                "type": "address"
            },
            {
                "internalType": "uint16",
                "name": "",
                "type": "uint16"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_batchId",
                "type": "uint256"
            },
            {
                "internalType": "bytes",
                "name": "_key",
                "type": "bytes"
            }
        ],
        "name": "getRevealURI",
        "outputs": [
            {
                "internalType": "string",
                "name": "revealedURI",
                "type": "string"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_tokenId",
                "type": "uint256"
            }
        ],
        "name": "getRoyaltyInfoForToken",
        "outputs": [
            {
                "internalType": "address",
                "name": "",
                "type": "address"
            },
            {
                "internalType": "uint16",
                "name": "",
                "type": "uint16"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_claimer",
                "type": "address"
            }
        ],
        "name": "getSupplyClaimedByWallet",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "owner",
                "type": "address"
            },
            {
                "internalType": "address",
                "name": "operator",
                "type": "address"
            }
        ],
        "name": "isApprovedForAll",
        "outputs": [
            {
                "internalType": "bool",
                "name": "",
                "type": "bool"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_batchId",
                "type": "uint256"
            }
        ],
        "name": "isEncryptedBatch",
        "outputs": [
            {
                "internalType": "bool",
                "name": "",
                "type": "bool"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_amount",
                "type": "uint256"
            },
            {
                "internalType": "string",
                "name": "_baseURIForTokens",
                "type": "string"
            },
            {
                "internalType": "bytes",
                "name": "_data",
                "type": "bytes"
            }
        ],
        "name": "lazyMint",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "batchId",
                "type": "uint256"
            }
        ],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "bytes[]",
                "name": "data",
                "type": "bytes[]"
            }
        ],
        "name": "multicall",
        "outputs": [
            {
                "internalType": "bytes[]",
                "name": "results",
                "type": "bytes[]"
            }
        ],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "name",
        "outputs": [
            {
                "internalType": "string",
                "name": "",
                "type": "string"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "nextTokenIdToClaim",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "nextTokenIdToMint",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "owner",
        "outputs": [
            {
                "internalType": "address",
                "name": "",
                "type": "address"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "ownerOf",
        "outputs": [
            {
                "internalType": "address",
                "name": "",
                "type": "address"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "primarySaleRecipient",
        "outputs": [
            {
                "internalType": "address",
                "name": "",
                "type": "address"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_index",
                "type": "uint256"
            },
            {
                "internalType": "bytes",
                "name": "_key",
                "type": "bytes"
            }
        ],
        "name": "reveal",
        "outputs": [
            {
                "internalType": "string",
                "name": "revealedURI",
                "type": "string"
            }
        ],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            },
            {
                "internalType": "uint256",
                "name": "salePrice",
                "type": "uint256"
            }
        ],
        "name": "royaltyInfo",
        "outputs": [
            {
                "internalType": "address",
                "name": "receiver",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "royaltyAmount",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "from",
                "type": "address"
            },
            {
                "internalType": "address",
                "name": "to",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "safeTransferFrom",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "from",
                "type": "address"
            },
            {
                "internalType": "address",
                "name": "to",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            },
            {
                "internalType": "bytes",
                "name": "_data",
                "type": "bytes"
            }
        ],
        "name": "safeTransferFrom",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "operator",
                "type": "address"
            },
            {
                "internalType": "bool",
                "name": "approved",
                "type": "bool"
            }
        ],
        "name": "setApprovalForAll",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "components": [
                    {
                        "internalType": "uint256",
                        "name": "startTimestamp",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "maxClaimableSupply",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "supplyClaimed",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "quantityLimitPerWallet",
                        "type": "uint256"
                    },
                    {
                        "internalType": "bytes32",
                        "name": "merkleRoot",
                        "type": "bytes32"
                    },
                    {
                        "internalType": "uint256",
                        "name": "pricePerToken",
                        "type": "uint256"
                    },
                    {
                        "internalType": "address",
                        "name": "currency",
                        "type": "address"
                    },
                    {
                        "internalType": "string",
                        "name": "metadata",
                        "type": "string"
                    }
                ],
                "internalType": "struct IClaimCondition.ClaimCondition",
                "name": "_condition",
                "type": "tuple"
            },
            {
                "internalType": "bool",
                "name": "_resetClaimEligibility",
                "type": "bool"
            }
        ],
        "name": "setClaimConditions",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "string",
                "name": "_uri",
                "type": "string"
            }
        ],
        "name": "setContractURI",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_royaltyRecipient",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "_royaltyBps",
                "type": "uint256"
            }
        ],
        "name": "setDefaultRoyaltyInfo",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_newOwner",
                "type": "address"
            }
        ],
        "name": "setOwner",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_saleRecipient",
                "type": "address"
            }
        ],
        "name": "setPrimarySaleRecipient",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_tokenId",
                "type": "uint256"
            },
            {
                "internalType": "address",
                "name": "_recipient",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "_bps",
                "type": "uint256"
            }
        ],
        "name": "setRoyaltyInfoForToken",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "bytes4",
                "name": "interfaceId",
                "type": "bytes4"
            }
        ],
        "name": "supportsInterface",
        "outputs": [
            {
                "internalType": "bool",
                "name": "",
                "type": "bool"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "symbol",
        "outputs": [
            {
                "internalType": "string",
                "name": "",
                "type": "string"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "uint256",
                "name": "_tokenId",
                "type": "uint256"
            }
        ],
        "name": "tokenURI",
        "outputs": [
            {
                "internalType": "string",
                "name": "",
                "type": "string"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [],
        "name": "totalSupply",
        "outputs": [
            {
                "internalType": "uint256",
                "name": "",
                "type": "uint256"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "from",
                "type": "address"
            },
            {
                "internalType": "address",
                "name": "to",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "tokenId",
                "type": "uint256"
            }
        ],
        "name": "transferFrom",
        "outputs": [],
        "stateMutability": "nonpayable",
        "type": "function"
    },
    {
        "inputs": [
            {
                "internalType": "address",
                "name": "_claimer",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "_quantity",
                "type": "uint256"
            },
            {
                "internalType": "address",
                "name": "_currency",
                "type": "address"
            },
            {
                "internalType": "uint256",
                "name": "_pricePerToken",
                "type": "uint256"
            },
            {
                "components": [
                    {
                        "internalType": "bytes32[]",
                        "name": "proof",
                        "type": "bytes32[]"
                    },
                    {
                        "internalType": "uint256",
                        "name": "quantityLimitPerWallet",
                        "type": "uint256"
                    },
                    {
                        "internalType": "uint256",
                        "name": "pricePerToken",
                        "type": "uint256"
                    },
                    {
                        "internalType": "address",
                        "name": "currency",
                        "type": "address"
                    }
                ],
                "internalType": "struct IDropSinglePhase.AllowlistProof",
                "name": "_allowlistProof",
                "type": "tuple"
            }
        ],
        "name": "verifyClaim",
        "outputs": [
            {
                "internalType": "bool",
                "name": "isOverride",
                "type": "bool"
            }
        ],
        "stateMutability": "view",
        "type": "function"
    }
]


const abiCoder = new AbiCoder();
const data = [
    { claimer: '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266', quantityLimitPerWallet: 5, pricePerToken: hre.ethers.parseEther("0.1"), currency: "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE" },
    { claimer: '0x70997970C51812dc3A010C7d01b50e0d17dc79C8', quantityLimitPerWallet: 3, pricePerToken: hre.ethers.parseEther("0.2"), currency: "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE" },
    { claimer: '0xfA4CE42aC4717C5bA525035c6c547df34Ac63e1b', quantityLimitPerWallet: 2, pricePerToken: hre.ethers.parseEther("0.15"), currency: "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE" },
    { claimer: '0x085426Ca3958bD760F4817f7cF139Ce0CbB9F7AF', quantityLimitPerWallet: 10, pricePerToken: hre.ethers.parseEther("0.15"), currency: "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE" }
];

const sleep = (delay) => new Promise((resolve) => setTimeout(resolve, delay * 1000));

/**
 * Encrypts or decrypts data using a key, similar to the Solidity `encryptDecrypt` function.
 * @param {Buffer} data - The data to encrypt or decrypt (Buffer format).
 * @param {Buffer} key - The encryption/decryption key (Buffer format).
 * @returns {Buffer} - The encrypted or decrypted data as a Buffer.
 */
function encryptDecrypt(data, key) {
    const result = Buffer.alloc(data.length);

    for (let i = 0; i < data.length; i += 32) {
        const offsetBuffer = Buffer.alloc(32);
        offsetBuffer.writeUInt32BE(i, 28); // Offset for keccak256 hashing

        const offsetHash = ethers.keccak256(Buffer.concat([key, offsetBuffer]));
        const hashBytes = Buffer.from(offsetHash.slice(2), 'hex');

        for (let j = 0; j < 32 && i + j < data.length; j++) {
            result[i + j] = data[i + j] ^ hashBytes[j];
        }
    }
    return result;

}


/**
 * Encodes encrypted data and provenance hash for Solidity contract storage.
 * @param {Buffer} encryptedData - The encrypted data.
 * @param {Buffer} key - The key used for encryption.
 * @returns {Buffer} - Encoded data for on-chain storage.
 */
function prepareForStorage(uri, encryptedData, key) {
    console.log("chainid", hre.network.config.chainId);
    const chainId = hre.network.config.chainId;
    const provenanceHash = hre.ethers.solidityPackedKeccak256(
        ["string", "bytes", "uint256"],
        [uri, key, chainId]
    ); // Example chainId
    return abiCoder.encode(
        ["bytes", "bytes32"],
        [encryptedData, provenanceHash]
    );
}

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
    // await nftfactory.deploymentTransaction().wait(3);
    //await token.wait(6);
    console.log("NftDropFactory address:", await nftfactory.getAddress());

    // if (hre.network.name != "pulse") {
    //     await sleep(60);

    //     await hre.run("verify:verify", {
    //         address: await nftfactory.getAddress(),
    //         constructorArguments: [],
    //     });
    // }

    // Create leaf nodes by hashing each row with keccak256
    const leaves = data.map(item => {
        return hre.ethers.solidityPackedKeccak256(

            ["address", "uint256", "uint256", "address"],
            [item.claimer, item.quantityLimitPerWallet, item.pricePerToken, item.currency]

        )
    }
    );

    // Generate the Merkle tree from the hashed leaves
    const merkleTree = new MerkleTree(leaves, keccak256, { sortPairs: true });

    // Get the Merkle root
    const merkleRoot = merkleTree.getHexRoot();

    //get the proof
    // const proof = leaves.map(leave => merkleTree.getHexProof(leave));
    // console.log("drop address", merkleTree.getHexProof(leaves[0]));

    const claimcondition = {
        startTimestamp: (Math.floor(new Date().getTime() / 1000) + 100),
        maxClaimableSupply: 1000,
        supplyClaimed: 0,
        quantityLimitPerWallet: 0,
        merkleRoot: merkleRoot,
        pricePerToken: hre.ethers.parseEther("0.1"),
        currency: "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE",
        metadata: ""
    }

    let tx = await nftfactory.createDrop(deployer.address, "name", "sym", "uri", deployer.address, 0, deployer.address, claimcondition, true);
    // console.log("drop created", tx);

    let drop = await nftfactory.getDrops();
    // console.log("drop address", drop);
    const dop = await hre.ethers.getContractAt(
        dropabi, drop[0]
    );
    let tx1 = await dop.setClaimConditions(claimcondition, true);


    const uris = "https://ipfs.tesseractx.com/ipfs/QmahtAaEnTuL96Xz564Np8X7TZSdGfw818zvWUSCkJ5uhZ/";
    const keyString = "riddhish";
    const key = Buffer.from(keyString, 'utf8'); // Replace with your encryption key
    const uri = Buffer.from(uris, 'utf8');

    const uriBytes = hre.ethers.hexlify(uri);
    const keyBytes = hre.ethers.hexlify(key);

    console.log("uribytes", "keybytes", uriBytes, keyBytes);

    const encryptedURI = encryptDecrypt(uri, key); // Encrypt the URI
    const onChainData = prepareForStorage(uris, hre.ethers.hexlify(encryptedURI), hre.ethers.hexlify(key)); // Encode for storage on-chain

    console.log("Encrypted URI for Solidity:", hre.ethers.hexlify(encryptedURI));
    console.log("On-chain storage data:", onChainData);

    let tx2 = await dop.lazyMint(1000, "https://ipfs.tesseractx.com/ipfs/abcd/", onChainData);
    // console.log("tx2", tx2)
    await sleep(101);
    const allowlistproof = { proof: merkleTree.getHexProof(leaves[0]), quantityLimitPerWallet: 5, pricePerToken: hre.ethers.parseEther("0.1"), currency: "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE", }
    let tx3 = await dop.claim(deployer.address, 2, "0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE", hre.ethers.parseEther("0.1"), allowlistproof, "0x", { value: hre.ethers.parseEther("0.2") });
    // console.log("tx3", tx3);

    let tokenuri = await dop.tokenURI(0);
    console.log("token uri before: ", tokenuri);

    await dop.reveal(0, hre.ethers.hexlify(key));

    let tokenuri2 = await dop.tokenURI(0);
    console.log("token uri after: ", tokenuri2);
}

main()
    .then(() => process.exit(0))
    .catch((error) => {
        console.error(error);
        process.exit(1);
    });

