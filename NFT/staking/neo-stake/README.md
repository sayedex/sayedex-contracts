# NEOstake

NEOstake is an ERC-721 staking contract that supports multiple NFT pools and pays rewards in ERC-20 tokens.

Each pool has an NFT collection, a reward token, and configurable reward conditions. Users stake NFTs to accrue rewards and can withdraw their NFTs through the contract.

> **Status: showcase only.** This code has not been independently audited or tested for production. It contains known issues listed below. Do not use it to custody valuable NFTs or distribute real funds without remediation, thorough testing, and an independent security review.

## Features

- Multiple staking pools.
- ERC-721 staking and withdrawal.
- ERC-20 rewards based on staking duration and NFT count.
- Owner-configurable reward rates and time units.
- A shared treasury wallet for reward payments.
- View functions for staked NFTs and available rewards.

## Project Structure

```text
neo-stake/
├── src/
│   ├── IStaking.sol
│   ├── Staking.sol
│   └── NEOstake.sol
├── test/
├── lib/
├── foundry.toml
└── README.md
```

| File | Purpose |
| --- | --- |
| `IStaking.sol` | Defines staking structs and events. |
| `Staking.sol` | Implements pool management, staking, withdrawals, and reward calculations. |
| `NEOstake.sol` | Deployable contract; transfers rewards from the treasury wallet. |

## Requirements

- [Foundry](https://book.getfoundry.sh/)
- Solidity `0.8.20`, as configured in `foundry.toml`
- OpenZeppelin Contracts `4.9.6`

The supplied contracts use OpenZeppelin v4 import paths. They are not directly compatible with OpenZeppelin v5 without code changes.

## Installation

Clone the repository and enter the project folder:

```bash
git clone <YOUR_REPOSITORY_URL>
cd <YOUR_REPOSITORY_NAME>
```

Install the compatible OpenZeppelin dependency:

```bash
forge install OpenZeppelin/openzeppelin-contracts@v4.9.6
```

If the dependency is already tracked as a Git submodule, initialize it instead:

```bash
git submodule update --init --recursive
```

Build the contracts:

```bash
forge build
```

Tests can be run with:

```bash
forge test
```

No project-specific tests are included by the supplied contract code. Add tests before relying on the result of `forge test`.

## How It Works

### 1. Deploy

Deploy `NEOstake` with a nonzero treasury wallet address:

```solidity
constructor(address _treasuryWallet)
```

The deploying account becomes the contract owner. The initial maximum number of NFTs per stake or withdrawal transaction, `MaxTx`, is `15`.

### 2. Create a Pool

The owner calls:

```solidity
addPool(
    address nftCollectionAddress,
    address rewardTokenAddress,
    uint256 timeUnit,
    uint256 rewardsPerUnitTime
)
```

- `nftCollectionAddress`: ERC-721 collection accepted by the pool.
- `rewardTokenAddress`: ERC-20 token used for rewards.
- `timeUnit`: Reward period in seconds; must be greater than zero.
- `rewardsPerUnitTime`: Reward token amount, in its smallest units, earned per NFT per time unit.

Pool IDs begin at `0` and increase sequentially. **Do not use the current `PoolAdded` event to determine the new pool ID:** its emitted ID is off by one.

### 3. Fund and Approve Rewards

Rewards are transferred from the shared treasury wallet when a user claims; they are **not minted** by this contract.

For each reward token, the treasury must:

1. Hold enough of that token.
2. Approve the deployed `NEOstake` contract to spend it.

Claims can fail if the treasury balance or allowance is insufficient. The contract does not reserve funds for accrued rewards.

### 4. Stake NFTs

A user approves the staking contract for their NFTs, then calls:

```solidity
stake(poolId, tokenIds)
```

The contract takes custody of the NFTs while they are staked. Each call is limited by `MaxTx`.

### 5. Claim Rewards

A user can check and claim rewards with:

```solidity
availableRewards(poolId, user)
claimRewards(poolId)
```

Rewards depend on the time staked, the number of NFTs, and the applicable pool conditions. The contract uses integer division, so calculations round down.

Changing a pool's reward settings creates a new condition. The calculation uses the relevant conditions for each staking period.

### 6. Withdraw NFTs

A user can withdraw their staked NFTs with:

```solidity
withdraw(poolId, tokenIds)
```

Accrued rewards are recorded during withdrawal and can be claimed separately, subject to treasury funding and allowance.

## Owner Functions

| Function | Purpose |
| --- | --- |
| `addPool` | Create a staking pool. |
| `setTimeUnit` | Update a pool's reward time unit. |
| `setRewardsPerUnitTime` | Update a pool's reward rate. |
| `updateMaxTx` | Change the maximum number of NFTs per stake or withdrawal call. |
| `setTreasuryWallet` | Change the shared reward treasury. |

## Useful View Functions

| Function | Purpose |
| --- | --- |
| `availableRewards` | Get a user's currently calculated rewards. |
| `getUser` | Get a user's rewards and staked count for a pool. |
| `getStakedTokens` | List a user's staked token IDs for a pool. |
| `getStakerInfo` | Get stored staking information for a user. |
| `getPoolinfo` | Get a pool's current reward settings and total staked. |
| `isStaked` | Check whether a token is recorded as staked by a user. |

## Known Issues and Limitations

This list is not a complete audit:

- **Incorrect pool event ID:** `PoolAdded` emits the incremented pool count rather than the ID of the newly created pool.
- **Missing pool IDs in events:** Staking, withdrawal, reward, and condition-update events do not identify their pool, making off-chain tracking harder.
- **Unbounded condition history:** Reward calculations iterate through conditions since the user's last update. Many changes could make claims or withdrawals too expensive to execute.
- **Treasury dependency:** Reward claims depend on the treasury's balance and allowance. The owner can also change the treasury.
- **Accidental transfers:** NFTs sent directly to the contract without `stake` are not recorded as user stakes. The contract has no general NFT recovery function.
- **Native currency:** The contract accepts native currency but has no function to withdraw it.
- **Arithmetic and rounding:** Reward calculations round down, and overflow handling should be reviewed and tested; not every multiplication is protected by `tryMul`.
- **Centralized configuration:** The owner can change reward settings and the transaction limit.
- **No supplied test suite:** The contracts need unit, integration, and security tests.

## Security

Please do not treat this project as audited or production-ready. Report potential issues privately to the repository maintainer rather than publishing an exploit before it can be reviewed.

## License

The Solidity source files are marked with the MIT SPDX license identifier.