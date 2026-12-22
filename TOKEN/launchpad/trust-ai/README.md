# Launchpad Smart Contract

A Solidity-based token launchpad for creating and managing ERC-20 presales. The contract supports project registration, admin approvals, token purchases, vesting schedules, refunds, and proceeds withdrawals.

> **Security notice:** This is a showcase project, not a production-ready contract. It has not been independently audited and contains known issues described below. Do not deploy it to handle real funds without remediation, comprehensive testing, and an independent security review.

## Features

- Register a presale and deposit the offered tokens.
- Approve, reject, or pause launchpads through admin permissions.
- Accept purchases using an ERC-20 payment token.
- Deliver tokens immediately or through a vesting schedule.
- Configure platform fees and a fee collector.
- Enable refunds for individual launchpads.
- Withdraw sale proceeds and unsold tokens after a presale.

## Tech Stack

- Solidity `^0.8.22`
- OpenZeppelin Contracts v5
- ERC-20 tokens

## Project Structure

```text
.
├── contracts/
│   └── Launchpad.sol
└── README.md
```

Your project may also include test files and configuration for Foundry, Hardhat, or another development framework.

## Installation

Clone the repository:

```bash
git clone <YOUR_REPOSITORY_URL>
cd <YOUR_REPOSITORY_NAME>
```

Install a compatible OpenZeppelin release:

```bash
npm install @openzeppelin/contracts@5.0.2
```

Configure your Solidity development framework to:

1. Use Solidity `0.8.22` or another compatible compiler.
2. Resolve imports from `node_modules`.
3. Enable the optimizer and, if needed, `viaIR` for compilation.

The contract has not been compiled or tested as part of this showcase. Framework-specific configuration and tests must be added separately.

## Contract Overview

### Ownership and admins

The constructor takes an initial owner address. This address also becomes the initial fee collector.

The owner can add admins, remove admins, and update their permissions. Admins can be granted individual permissions for actions such as approving projects, configuring presales, and managing refunds.

**Note:** In the current implementation, `setLaunchpadApproval` checks the approval permission but does not check whether the admin is still enabled.

### Launchpad lifecycle

1. A project owner calls `addLaunchpad` and deposits the offered sale tokens.
2. An account with approval permission can approve the launchpad.
3. Users call `buyTokens` using the configured payment token.
4. Depending on the vesting configuration, purchased tokens are either transferred immediately or claimed later.
5. After the configured end time, `withdraw` can be called to transfer proceeds, fees, and unsold tokens.

The current contract does **not** enforce the presale start and end times in `buyTokens`. See the known issues below.

### Pricing

The contract calculates purchased token units as:

```text
purchasedTokens =
    paymentAmount × tokenPrice / 10^paymentTokenDecimals
```

Both `paymentAmount` and the returned amount are in their respective tokens' smallest units. `tokenPrice` is a multiplier in this formula, not necessarily a conventional price per token. Its units and rounding behavior should be tested for each token-decimal combination.

### Vesting

When vesting is configured, each purchase stores a snapshot of the TGE and cycle settings. Buyers can use `unlock` to claim available tokens.

The vesting calculation treats `vestingCycle` as seconds, but the `TokensClaimed` event calculates its reported next timestamp using days. This inconsistency must be resolved before deployment.

### Fees

- The initial global fee is 500 basis points, or 5%.
- The fee collector initially matches the contract owner.
- The contract attempts to support a per-launchpad fee, with the global fee used when that value is zero.

The current per-launchpad fee setter requires an existing nonzero fee, which prevents setting a custom fee on a newly created launchpad.

## Known Issues

This is **not an exhaustive security review**. Known concerns include:

- **Purchase timing and supply:** `buyTokens` does not enforce the sale start or end times, or ensure purchases stay within the offered supply.
- **Refund authorization:** `requestRefund` accepts a user address but does not require the caller to be that user. Refunds are paid to the caller.
- **Vested refunds:** A vested purchase cannot be refunded before any tokens have been unlocked because the function requires a positive token return amount.
- **Payment token changes:** Changing the payment token after purchases can break accounting, refunds, and withdrawals.
- **Vesting configuration:** A zero cycle can leave vested purchases unable to unlock. The event timestamp also uses inconsistent units.
- **Withdrawals and refunds:** Withdrawing proceeds can leave insufficient funds for later refunds.
- **Reentrancy and token behavior:** External token calls and state updates need a full review. The transfer helper does not use `SafeERC20`.
- **Admin approval:** Removing an admin does not clear their permissions, and `setLaunchpadApproval` does not check that the admin remains enabled.
- **Custom fees:** The current setter cannot initialize a custom fee from zero.
- **Testing:** No test suite or audit is included with this README.

## Development Status

This repository is intended to showcase the contract's structure and intended functionality. Before any production use, add automated tests, review the design and accounting, fix known issues, and obtain an independent audit.

## License

MIT. See the SPDX license identifier in `Launchpad.sol`.