# Sayedex Smart Contract Portfolio

A structured portfolio of Solidity smart-contract projects covering token infrastructure, NFT systems, staking, vesting, token sales, launchpads, marketplaces, and bridge-related components.

> **Important:** This repository is a source-code portfolio, not an assertion that every contract is audited, tested, production-ready, or currently deployed. Each project must be reviewed and verified independently before use.

## Repository at a glance

| Area | Contents |
| --- | --- |
| [`NFT/`](NFT/) | NFT minting, staking, marketplaces, launchpad, and related token sources |
| [`TOKEN/`](TOKEN/) | Token staking, vesting, launchpad, and presale implementations |
| [`Bridge/`](Bridge/) | Bridge and cross-chain-related Solidity source collection |

## Repository structure

```text
sayedex-contracts/
├── Bridge/
│   ├── src/
│   └── README.md
├── NFT/
│   ├── launchpad/
│   ├── marketplace/
│   ├── meme-token/
│   ├── minting/
│   └── staking/
├── TOKEN/
│   ├── launchpad/
│   ├── presale/
│   ├── staking/
│   └── vesting/
├── .gitignore
├── LICENSE
└── README.md
```

Most individual projects use the following layout:

```text
project-name/
├── src/          # Solidity source files
├── test/         # Automated tests (when supplied)
├── script/       # Deployment/maintenance scripts (when supplied)
├── docs/         # Project-specific documentation
├── foundry.toml  # Foundry config (Foundry projects only)
└── README.md     # Project-specific guide
```

The `tesseractX-marketplace` collection retains its supplied Hardhat layout (`contracts/`, `scripts/`, `test/`, `hardhat.config.js`, and `package.json`) rather than being mixed into the Foundry convention.

## Project directory

### NFT

| Category | Project | Path |
| --- | --- | --- |
| Launchpad | Vast Atmos | [`NFT/launchpad/vast-atmos/`](NFT/launchpad/vast-atmos/) |
| Marketplace | HeroChain | [`NFT/marketplace/herochain-marketplace/`](NFT/marketplace/herochain-marketplace/) |
| Marketplace | Hex Marketplace | [`NFT/marketplace/hex-marketplace/`](NFT/marketplace/hex-marketplace/) |
| Marketplace | TesseractX | [`NFT/marketplace/tesseractX-marketplace/`](NFT/marketplace/tesseractX-marketplace/) |
| Minting | Atlantic | [`NFT/minting/atlantic/`](NFT/minting/atlantic/) |
| Minting | Fox NFT | [`NFT/minting/fox-nft/`](NFT/minting/fox-nft/) |
| Minting | Hex Toys | [`NFT/minting/hex-toys/`](NFT/minting/hex-toys/) |
| Minting | Krypto Poker | [`NFT/minting/krypto-poker/`](NFT/minting/krypto-poker/) |
| Minting | Mintify AI NFT | [`NFT/minting/mintify-ai-nft/`](NFT/minting/mintify-ai-nft/) |
| Minting | Punk / Vaulted Punks | [`NFT/minting/punk/`](NFT/minting/punk/) |
| Staking | Hex Stake | [`NFT/staking/hex-stake/`](NFT/staking/hex-stake/) |
| Staking | NEO Stake | [`NFT/staking/neo-stake/`](NFT/staking/neo-stake/) |
| Staking | OPN Stake | [`NFT/staking/opn-stake/`](NFT/staking/opn-stake/) |
| Staking | OPN V2 | [`NFT/staking/opn-v2/`](NFT/staking/opn-v2/) |
| Staking | Zombabie Stake | [`NFT/staking/zombabie-stake/`](NFT/staking/zombabie-stake/) |
| Meme token | Meme Season X | [`NFT/meme-token/`](NFT/meme-token/) |

### Token

| Category | Project | Path |
| --- | --- | --- |
| Launchpad | Trust AI | [`TOKEN/launchpad/trust-ai/`](TOKEN/launchpad/trust-ai/) |
| Presale | Fox Presale | [`TOKEN/presale/fox-presale/`](TOKEN/presale/fox-presale/) |
| Presale | MOKA Presale | [`TOKEN/presale/moka-presale/`](TOKEN/presale/moka-presale/) |
| Presale | TrustAI Cross-Chain Sale | [`TOKEN/presale/trustai-cross-chain-sale/`](TOKEN/presale/trustai-cross-chain-sale/) |
| Staking | TRDC Stake | [`TOKEN/staking/trdc-stake/`](TOKEN/staking/trdc-stake/) |
| Staking | TRT Stake | [`TOKEN/staking/trt-stake/`](TOKEN/staking/trt-stake/) |
| Vesting | Vorscyx | [`TOKEN/vesting/vorscyx/`](TOKEN/vesting/vorscyx/) |

### Bridge

- [`Bridge/`](Bridge/) — supplied bridge/presale-related source files. See its local README for the file inventory.

## Tooling and build guidance

The repository contains both Foundry-style project directories and one Hardhat project. They are not one monolithic build.

### Foundry projects

Install [Foundry](https://book.getfoundry.sh/), enter the individual project directory, review its `foundry.toml`, compiler pragmas, imports, and remappings, then run:

```bash
forge build
forge test
```

A project may require dependencies that are not included in this archive. Install only the versions compatible with that project's imports. For example, OpenZeppelin Contracts v4 and v5 use different import paths and are not automatically interchangeable.

### Hardhat project

For `NFT/marketplace/tesseractX-marketplace/`:

```bash
cd NFT/marketplace/tesseractX-marketplace
npm install
npx hardhat compile
npx hardhat test
```

Review the network configuration and scripts before running deployment commands. Some scripts or network names in the supplied project may be historical or may not match the current configuration.

## Environment and deployment safety

- Never commit `.env` files, private keys, seed phrases, RPC credentials, or API keys.
- Use `.env.example` for variable names only; keep all values blank or clearly fake.
- Verify chain IDs, RPC endpoints, explorer settings, and deployment addresses against trusted sources before use.
- Treat addresses in project notes as historical references until independently verified.
- Do not execute deployment scripts against mainnet without an explicit deployment review and a controlled signer.

## Quality and security policy

Before a project is considered ready for release:

1. Confirm the intended Solidity compiler version and dependency versions.
2. Build the project from a clean environment and record the exact toolchain.
3. Add meaningful unit, integration, and negative-path tests.
4. Check access control, reentrancy, external calls, token return behavior, accounting, rounding, and emergency/withdrawal paths.
5. Run static analysis and independent security review.
6. Document deployment networks, verified addresses, and reproducible release artifacts where disclosure is authorized.

A successful compilation is not a security audit. Empty `test/`, `script/`, or `docs/` folders are organizational placeholders, not evidence of test or deployment coverage.

## License and source ownership

See [`LICENSE`](LICENSE). Confirm that every included project and dependency may be redistributed under the applicable license. Remove client-confidential information and obtain permission before publishing third-party or commissioned source code.

## Repository maintenance

- Keep each independent contract project self-contained under its category.
- Put production Solidity sources in `src/` for Foundry-style projects.
- Keep tests in `test/` and deployment scripts in `script/`; do not add placeholder tests that merely pass.
- Update the project README whenever interfaces, dependencies, compiler versions, or deployment details change.
- Keep the root README as the navigation and repository-wide policy page; put implementation details in each project's README.
