# Punk NFT and Vault Contracts

## Overview

This project contains the supplied Punk-related ERC-721, vault, and sender contracts.

## Source files

- [`erc721.sol`](src/punk/contracts/erc721.sol)
- [`VaultPunksSender.sol`](src/punk/contracts/VaultedPunksSender.sol)
- [`VaultPunksNFT.sol`](src/punk/contracts/VaultPunksNFT.sol)

## Layout

- `src/` — supplied Solidity source, retaining its original internal `punk/contracts/` grouping.
- `test/` — no project tests were supplied in the archive.
- `script/` — no deployment scripts were supplied in the archive.
- `docs/` — project documentation.

## Build and security

Review imports, compiler pragmas, and dependencies before building. This code has not been independently audited as part of this repository cleanup. Validate custody, authorization, transfer, and recovery behavior before any deployment.
