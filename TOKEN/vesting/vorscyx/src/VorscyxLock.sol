// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract VorscyxLock is ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ─── Constants ────────────────────────────────────────────────────────────

    /// @notice Duration of each vesting cycle (~3 months)
    uint256 public constant CYCLE_DURATION = 90 days;

    /// @notice Tokens released per cycle = 10% of 1B total supply
    uint256 public constant PER_CYCLE      = 100_000_000 * 1e18;

    /// @notice Total cycles until fully vested (7 × 100M = 700M)
    uint256 public constant TOTAL_CYCLES   = 7;

    uint256 private constant ID_PADDING    = 1_000_000;

    // ─── Structs ──────────────────────────────────────────────────────────────

    struct VestingLock {
        uint256 id;
        address token;
        address owner;
        uint256 amount;          
        uint256 lockDate;        
        uint256 cliffDate;      
        uint256 unlockedAmount;
        string  description;
    }

    // ─── State ────────────────────────────────────────────────────────────────

    VestingLock[] private _locks;
    mapping(uint256 => uint256) private _lockIndexPlusOne; // lockId → array index + 1
    // ─── Events ───────────────────────────────────────────────────────────────

    event LockCreated(
        uint256 indexed id,
        address indexed token,
        address indexed owner,
        uint256 lockedAmount,
        uint256 cliffDate,
        string  description
    );

    event TokensClaimed(
        uint256 indexed id,
        address indexed token,
        address indexed owner,
        uint256 claimedNow,
        uint256 totalClaimed,
        uint256 remaining
    );

    event LockOwnerTransferred(
        uint256 indexed id,
        address indexed previousOwner,
        address indexed newOwner
    );

    // ─── Modifiers ────────────────────────────────────────────────────────────

    modifier validLock(uint256 lockId) {
        require(_lockIndexPlusOne[lockId] != 0, "Invalid lock id");
        _;
    }

    modifier onlyLockOwner(uint256 lockId) {
        require(_getLock(lockId).owner == msg.sender, "Not lock owner");
        _;
    }

    // ─── Write Functions ──────────────────────────────────────────────────────
    function createLock(
        address owner,
        address token,
        uint256 amount,
        uint256 cliffDate,
        string calldata description
    ) external nonReentrant returns (uint256 id) {
        require(owner     != address(0),      "Invalid owner");
        require(token     != address(0),      "Invalid token");
        require(amount    >  0,               "Amount must be > 0");
        require(cliffDate >  block.timestamp, "Cliff date must be in the future");

        id = _registerLock(owner, token, amount, cliffDate, description);
        _safeTransferFromExact(token, msg.sender, address(this), amount);

        emit LockCreated(id, token, owner, amount, cliffDate, description);
    }

    function claim(uint256 lockId)
        external
        nonReentrant
        validLock(lockId)
        onlyLockOwner(lockId)
    {
        VestingLock storage userLock = _getLockStorage(lockId);

        uint256 claimable = _withdrawableTokens(userLock);
        require(claimable > 0, "Nothing to claim yet");

        userLock.unlockedAmount += claimable;
        IERC20(userLock.token).safeTransfer(userLock.owner, claimable);

        emit TokensClaimed(
            lockId,
            userLock.token,
            userLock.owner,
            claimable,
            userLock.unlockedAmount,
            userLock.amount - userLock.unlockedAmount
        );
    }


    function transferLockOwnership(uint256 lockId, address newOwner)
        external
        validLock(lockId)
        onlyLockOwner(lockId)
    {
        require(newOwner != address(0), "Invalid new owner");

        VestingLock storage userLock = _getLockStorage(lockId);
        address prev = userLock.owner;
        userLock.owner = newOwner;

        emit LockOwnerTransferred(lockId, prev, newOwner);
    }

    // ─── View Functions ───────────────────────────────────────────────────────

    function claimableAmount(uint256 lockId)
        external
        view
        validLock(lockId)
        returns (uint256)
    {
        return _withdrawableTokens(_getLock(lockId));
    }

    function vestingStatus(uint256 lockId)
        external
        view
        validLock(lockId)
        returns (
            uint256 cyclesPassed,
            uint256 totalVested,
            uint256 totalClaimed,
            uint256 claimableNow,
            uint256 stillLocked,
            uint256 nextUnlockTime
        )
    {
        VestingLock memory l = _getLock(lockId);

        if (block.timestamp >= l.cliffDate) {
            uint256 rawCycles = (block.timestamp - l.cliffDate) / CYCLE_DURATION;
            cyclesPassed = rawCycles + 1; // +1: first cycle completes at cliffDate
            if (cyclesPassed > TOTAL_CYCLES) cyclesPassed = TOTAL_CYCLES;

            totalVested = PER_CYCLE * cyclesPassed;
            if (totalVested > l.amount) totalVested = l.amount;
        }

        totalClaimed   = l.unlockedAmount;
        claimableNow   = _withdrawableTokens(l);
        stillLocked    = l.amount > totalVested ? l.amount - totalVested : 0;
        nextUnlockTime = _nextUnlockAt(l);
    }

    function unlockSchedule(uint256 lockId)
        external
        view
        validLock(lockId)
        returns (uint256[7] memory dates, uint256[7] memory amounts)
    {
        VestingLock memory l = _getLock(lockId);

        for (uint256 i = 0; i < TOTAL_CYCLES; i++) {
            dates[i] = l.cliffDate + i * CYCLE_DURATION;
            // Final cycle absorbs any rounding dust
            amounts[i] = (i == TOTAL_CYCLES - 1)
                ? l.amount - (PER_CYCLE * (TOTAL_CYCLES - 1))
                : PER_CYCLE;
        }
    }

    function nextUnlockAt(uint256 lockId)
        external
        view
        validLock(lockId)
        returns (uint256)
    {
        return _nextUnlockAt(_getLock(lockId));
    }

    function getLockById(uint256 lockId)
        external
        view
        validLock(lockId)
        returns (VestingLock memory)
    {
        return _getLock(lockId);
    }


    function totalLocks() external view returns (uint256) {
        return _locks.length;
    }

    // ─── Internal: Vesting Math ───────────────────────────────────────────────
    function _withdrawableTokens(VestingLock memory l)
        internal
        view
        returns (uint256)
    {
        if (l.amount == 0)                 return 0;
        if (l.unlockedAmount >= l.amount)  return 0;
        if (block.timestamp < l.cliffDate) return 0;

        uint256 cyclesElapsed = (block.timestamp - l.cliffDate) / CYCLE_DURATION;

        uint256 currentTotal = PER_CYCLE * (cyclesElapsed + 1);

        // Cap at total locked (absorbs dust on final cycle)
        if (currentTotal > l.amount) currentTotal = l.amount;

        if (currentTotal <= l.unlockedAmount) return 0;
        return currentTotal - l.unlockedAmount;
    }

    function _nextUnlockAt(VestingLock memory l) internal view returns (uint256) {
        if (l.unlockedAmount >= l.amount)  return 0; // fully claimed
        if (block.timestamp < l.cliffDate) return l.cliffDate; // not started yet

        uint256 cyclesElapsed = (block.timestamp - l.cliffDate) / CYCLE_DURATION;
        if (cyclesElapsed >= TOTAL_CYCLES - 1) return 0; // all cycles done

        return l.cliffDate + (cyclesElapsed + 1) * CYCLE_DURATION;
    }

    // ─── Internal: Helpers ────────────────────────────────────────────────────

    function _registerLock(
        address owner,
        address token,
        uint256 amount,
        uint256 cliffDate,
        string calldata description
    ) internal returns (uint256 id) {
        id = _locks.length + ID_PADDING;
        _locks.push(VestingLock({
            id:             id,
            token:          token,
            owner:          owner,
            amount:         amount,
            lockDate:       block.timestamp,
            cliffDate:      cliffDate,
            unlockedAmount: 0,
            description:    description
        }));
        _lockIndexPlusOne[id] = _locks.length;
    }

    function _getLock(uint256 lockId) internal view returns (VestingLock memory) {
        return _locks[_lockIndexPlusOne[lockId] - 1];
    }

    function _getLockStorage(uint256 lockId) internal view returns (VestingLock storage) {
        return _locks[_lockIndexPlusOne[lockId] - 1];
    }


    /// @dev Rejects fee-on-transfer tokens.
    function _safeTransferFromExact(
        address token,
        address sender,
        address recipient,
        uint256 amount
    ) internal {
        uint256 before = IERC20(token).balanceOf(recipient);
        IERC20(token).safeTransferFrom(sender, recipient, amount);
        require(
            IERC20(token).balanceOf(recipient) - before == amount,
            "Fee-on-transfer token not supported"
        );
    }
}
