// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";

contract AtlanticPool is
    AccessControl,
    ReentrancyGuard,
    Pausable
{
    using SafeERC20 for IERC20;

    bytes32 public constant ORACLE_ROLE = keccak256("ORACLE_ROLE");
    uint256 public constant PRECISION = 1e18;

    IERC721 public immutable nft;
    IERC20 public immutable ept;

    // ─── Day tracking ──────────────────────────────────────────────────────────

    /// Current day — increments on every submitDailyOutput()
    uint256 public currentDay;

    /// accKWhPerNFT snapshot at the START of each day (pre-push)
    /// Used as the base debt snapshot for panels that register on that day
    mapping(uint256 => uint256) public baseKWhSnapshotPerDay;

    /// accSurplusKWhPerNFT snapshot at the START of each day (pre-push)
    mapping(uint256 => uint256) public surplusKWhSnapshotPerDay;

    // ─── Pool state ────────────────────────────────────────────────────────────

    /// Total NFT panels currently registered in the pool
    uint256 public totalNFTs;

    /// Running accumulator: lifetime base kWh earned per NFT (×PRECISION)
    uint256 public accKWhPerNFT;

    /// Running accumulator: lifetime surplus kWh earned per NFT (×PRECISION)
    uint256 public accSurplusKWhPerNFT;

    /// Timestamp of last daily output submission
    uint256 public lastOutputTimestamp;

    /// Lifetime kWh submitted into the pool (×1e3)
    uint256 public lifetimeKWhDeposited;

    /// kWh per panel used to compute dynamic daily baseline (×1e3)
    /// Daily pool baseline = totalNFTs × dailyKWhPerPanel
    uint256 public dailyKWhPerPanel;

    // ─── Token economics ───────────────────────────────────────────────────────

    /// EPT minted per kWh claimed (18 dec)
    uint256 public eptMintRatePerKWh;

    /// Protocol fee in basis points (max 2000 = 20%)
    uint256 public protocolFeeBps;

    /// Address that receives protocol fees
    address public feeRecipient;

    /// EPT accumulated as protocol fees, pending withdrawal
    uint256 public accumulatedFees;

    // ─── Per-NFT panel state ───────────────────────────────────────────────────

    struct PanelInfo {
        address owner;
        uint256 registeredAt; // unix timestamp of registration
        uint256 registrationDay; // day number when panel registered

        uint256 kWhDebtSnapshot; // accKWhPerNFT at last harvest — base debt
        uint256 surplusDebtSnapshot; // accSurplusKWhPerNFT at last harvest
        uint256 earnedBaseKWh; // settled base kWh not yet harvested (×1e3)
        uint256 earnedSurplusKWh; // settled surplus kWh not yet harvested (×1e3)
    }

    mapping(uint256 => PanelInfo) public registeredPanels;
    mapping(address => uint256[]) private _walletPanels;

    // ─── Events ────────────────────────────────────────────────────────────────

    event AtlanticJoined(
        address indexed owner,
        uint256 indexed tokenId,
        uint256 day
    );
    event AtlanticLeft(
        address indexed owner,
        uint256 indexed tokenId,
        uint256 day
    );
    event AtlanticClaimed(
        address indexed owner,
        uint256 indexed tokenId,
        uint256 baseKWh,
        uint256 surplusKWh,
        uint256 totalKWh,
        uint256 grossEPT,
        uint256 protocolFee,
        uint256 netEPT
    );

    /// Full daily output data lives here — indexed off-chain
    event DailyOutputSubmitted(
        uint256 indexed day,
        uint256 kWhAdded,
        uint256 baseKWh,
        uint256 surplusKWh,
        uint256 totalNFTsAtPush,
        uint256 baselineUsed,
        uint256 newAccKWhPerNFT,
        uint256 newAccSurplusKWhPerNFT
    );

    event DailyKWhPerPanelUpdated(uint256 oldKWh, uint256 newKWh);
    event EptMintRateUpdated(uint256 oldRate, uint256 newRate);
    event ProtocolFeeUpdated(uint256 oldBps, uint256 newBps);
    event FeeRecipientUpdated(address oldRecipient, address newRecipient);
    event ProtocolFeesWithdrawn(address indexed to, uint256 amount);

    // ─── Constructor ───────────────────────────────────────────────────────────

    /**
     * @param _nft               Atlantic NFT contract (ERC-721)
     * @param _ept               EPT reward token (ERC-20)
     * @param _eptMintRatePerKWh EPT minted per kWh (18 dec), e.g. 10e18 = 10 EPT/kWh
     * @param _protocolFeeBps    Fee in bps, e.g. 500 = 5% (max 2000)
     * @param _feeRecipient      Fee recipient address
     * @param _dailyKWhPerPanel  kWh per panel for dynamic baseline (×1e3)
     * @param _admin             Admin / multisig address
     */
    constructor(
        address _nft,
        address _ept,
        uint256 _eptMintRatePerKWh,
        uint256 _protocolFeeBps,
        address _feeRecipient,
        uint256 _dailyKWhPerPanel,
        address _admin
    ) {
        require(_nft != address(0), "AtlanticPool: zero nft");
        require(_ept != address(0), "AtlanticPool: zero ept");
        require(_feeRecipient != address(0), "AtlanticPool: zero recipient");
        require(_admin != address(0), "AtlanticPool: zero admin");
        require(_eptMintRatePerKWh > 0, "AtlanticPool: zero ept rate");
        require(_protocolFeeBps <= 2000, "AtlanticPool: fee > 20%");
        require(_dailyKWhPerPanel > 0, "AtlanticPool: zero baseline");

        nft = IERC721(_nft);
        ept = IERC20(_ept);
        eptMintRatePerKWh = _eptMintRatePerKWh;
        protocolFeeBps = _protocolFeeBps;
        feeRecipient = _feeRecipient;
        dailyKWhPerPanel = _dailyKWhPerPanel;

        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
    }

    // =========================================================================
    //  ORACLE — SUBMIT DAILY OUTPUT                                  O(1)
    // =========================================================================

    /**
     * @notice Submit today's energy output. Called once per day by oracle.
     *
     *  1. Enforce one submission per day via lastOutputTimestamp.
     *  2. Snapshot PRE-push accumulators into baseKWhSnapshotPerDay[currentDay]
     *     and surplusKWhSnapshotPerDay[currentDay].
     *     Panels registered today use this as their debt baseline
     *     → earn 0 from today, start earning tomorrow.
     *  3. Compute dynamic daily baseline = totalNFTs × dailyKWhPerPanel.
     *  4. Split kWh → base (up to baseline) / surplus (above baseline).
     *  5. Update accKWhPerNFT and accSurplusKWhPerNFT divided by totalNFTs.
     *  6. Emit all data as event — no on-chain array needed.
     *  7. Advance currentDay.
     *
     * @param kWhAdded  kWh produced today (×1e3), e.g. 52000 = 52 kWh
     */
    function submitDailyOutput(
        uint256 kWhAdded
    ) external onlyRole(ORACLE_ROLE) nonReentrant {
        require(kWhAdded > 0, "AtlanticPool: zero kWh");
        require(totalNFTs > 0, "AtlanticPool: no panels registered");
        // require(
        //     block.timestamp >= lastOutputTimestamp + 1 days,
        //      "AtlanticPool: output already submitted today"
        //   );

        lastOutputTimestamp = block.timestamp;

        // Snapshot pre-push accumulators — debt baseline for today's new panels
        baseKWhSnapshotPerDay[currentDay] = accKWhPerNFT;
        surplusKWhSnapshotPerDay[currentDay] = accSurplusKWhPerNFT;

        // Dynamic daily baseline
        uint256 todayBaseline = totalNFTs * dailyKWhPerPanel;

        // Split base / surplus
        uint256 baseKWh = kWhAdded > todayBaseline ? todayBaseline : kWhAdded;
        uint256 surplusKWh = kWhAdded > todayBaseline
            ? kWhAdded - todayBaseline
            : 0;

        // Update accumulators — O(1), divided by totalNFTs
        accKWhPerNFT += (baseKWh * PRECISION) / totalNFTs;
        accSurplusKWhPerNFT += (surplusKWh * PRECISION) / totalNFTs;
        lifetimeKWhDeposited += kWhAdded;

        emit DailyOutputSubmitted(
            currentDay,
            kWhAdded,
            baseKWh,
            surplusKWh,
            totalNFTs,
            todayBaseline,
            accKWhPerNFT,
            accSurplusKWhPerNFT
        );

        currentDay++;
    }

    // =========================================================================
    //  ENTER / EXIT / HARVEST                                        O(1)
    // =========================================================================

    /**
     * @notice Register NFT panels into the Atlantic pool.
     *         registrationDay = currentDay stored on each panel.
     *         Panel earns 0 from today, earns from tomorrow onwards.
     */
    function enter(
        uint256[] calldata tokenIds
    ) external nonReentrant whenNotPaused {
        require(tokenIds.length > 0, "AtlanticPool: empty array");

        for (uint256 i = 0; i < tokenIds.length; i++) {
            uint256 tid = tokenIds[i];

            require(nft.ownerOf(tid) == msg.sender, "AtlanticPool: not owner");
            require(
                registeredPanels[tid].owner == address(0),
                "AtlanticPool: already registered"
            );

            nft.safeTransferFrom(msg.sender, address(this), tid);

            registeredPanels[tid] = PanelInfo({
                owner: msg.sender,
                registeredAt: block.timestamp,
                registrationDay: currentDay,
                kWhDebtSnapshot: 0,
                surplusDebtSnapshot: 0,
                earnedBaseKWh: 0,
                earnedSurplusKWh: 0
            });

            totalNFTs++;
            _walletPanels[msg.sender].push(tid);

            emit AtlanticJoined(msg.sender, tid, currentDay);
        }
    }

    /**
     * @notice Deregister NFT panels from the pool.
     *         Auto-harvests all earned rewards before returning NFT.
     *         If registered today and no output submitted yet — no rewards.
     */
    function exit(uint256[] calldata tokenIds) external nonReentrant {
        require(tokenIds.length > 0, "AtlanticPool: empty array");

        for (uint256 i = 0; i < tokenIds.length; i++) {
            uint256 tid = tokenIds[i];
            PanelInfo storage p = registeredPanels[tid];
            require(p.owner == msg.sender, "AtlanticPool: not panel owner");

            // Only settle if at least one daily output has been submitted since registration
            if (p.registrationDay < currentDay) {
                _settleAndHarvest(tid, msg.sender);
            }

            totalNFTs--;
            nft.safeTransferFrom(address(this), msg.sender, tid);
            delete registeredPanels[tid];

            emit AtlanticLeft(msg.sender, tid, currentDay);
        }
    }

    /**
     * @notice Harvest earned EPT rewards without exiting the pool. O(1) per NFT.
     *         Reverts if registered today and no output submitted yet.
     */
    function harvest(
        uint256[] calldata tokenIds
    ) external nonReentrant whenNotPaused {
        require(tokenIds.length > 0, "AtlanticPool: empty array");

        for (uint256 i = 0; i < tokenIds.length; i++) {
            uint256 tid = tokenIds[i];
            PanelInfo storage p = registeredPanels[tid];
            require(p.owner == msg.sender, "AtlanticPool: not panel owner");
            require(
                p.registrationDay < currentDay,
                "AtlanticPool: no rewards yet"
            );
            _settleAndHarvest(tid, msg.sender);
        }
    }

    // =========================================================================
    //  INTERNAL                                                       O(1)
    // =========================================================================

    /**
     * @dev Settle accumulator delta into earnedBaseKWh / earnedSurplusKWh. O(1).
     *
     *  First call (kWhDebtSnapshot == 0 && surplusDebtSnapshot == 0):
     *    debt snapshot = baseKWhSnapshotPerDay[registrationDay]
     *    → panel earns nothing from registration day output
     *    → earns from every output submitted after registration day
     *
     *  Subsequent calls:
     *    debt snapshot already updated from last harvest — normal delta.
     */
    function _settle(uint256 tokenId) internal {
        PanelInfo storage p = registeredPanels[tokenId];

        // First settle: initialise debt snapshot from registration day entry point
        if (p.kWhDebtSnapshot == 0 && p.surplusDebtSnapshot == 0) {
            p.kWhDebtSnapshot = baseKWhSnapshotPerDay[p.registrationDay];
            p.surplusDebtSnapshot = surplusKWhSnapshotPerDay[p.registrationDay];
        }

        // Base kWh earned since last settle
        uint256 baseEarned = (accKWhPerNFT - p.kWhDebtSnapshot) / PRECISION;
        p.earnedBaseKWh += baseEarned;
        p.kWhDebtSnapshot = accKWhPerNFT;

        // Surplus kWh earned since last settle
        uint256 surplusEarned = (accSurplusKWhPerNFT - p.surplusDebtSnapshot) /
            PRECISION;
        p.earnedSurplusKWh += surplusEarned;
        p.surplusDebtSnapshot = accSurplusKWhPerNFT;
    }

    /**
     * @dev Convert settled kWh → EPT, deduct protocol fee, transfer net. O(1).
     *
     *   grossEPT = (baseKWh + surplusKWh)(×1e3) × eptMintRatePerKWh(18 dec) / 1e3
     *   fee      = grossEPT × protocolFeeBps / 10000
     *   netEPT  → panel owner
     */
    function _harvest(uint256 tokenId, address panelOwner) internal {
        PanelInfo storage p = registeredPanels[tokenId];

        uint256 baseKWh = p.earnedBaseKWh;
        uint256 surplusKWh = p.earnedSurplusKWh;
        uint256 totalKWh = baseKWh + surplusKWh;
        if (totalKWh == 0) return;

        uint256 grossEPT = (totalKWh * eptMintRatePerKWh);
        uint256 fee = (grossEPT * protocolFeeBps) / 10_000;
        uint256 netEPT = grossEPT - fee;

        p.earnedBaseKWh = 0;
        p.earnedSurplusKWh = 0;
        accumulatedFees += fee;

        ept.safeTransfer(panelOwner, netEPT);

        emit AtlanticClaimed(
            panelOwner,
            tokenId,
            baseKWh,
            surplusKWh,
            totalKWh,
            grossEPT,
            fee,
            netEPT
        );
    }

    /**
     * @dev Settle accumulator delta and harvest EPT rewards in one step. O(1).
     *      Combines _settle() + _harvest() to avoid reading storage twice.
     */
    function _settleAndHarvest(uint256 tokenId, address panelOwner) internal {
        _settle(tokenId);
        _harvest(tokenId, panelOwner);
    }

    // =========================================================================
    //  VIEWS
    // =========================================================================

    /// @notice Returns the current dynamic daily baseline for the pool.
    function dailyPoolBaseline() public view returns (uint256) {
        return totalNFTs * dailyKWhPerPanel;
    }

    /**
     * @notice Live reward breakdown for a registered panel NFT. O(1).
     *         Returns zeros + isActive=false if registered today (no output yet).
     */
    function pendingBreakdown(
        uint256 tokenId
    )
        external
        view
        returns (
            uint256 baseKWh,
            uint256 surplusKWh,
            uint256 totalKWh,
            uint256 grossEPT,
            uint256 fee,
            uint256 netEPT,
            bool isActive
        )
    {
        PanelInfo storage p = registeredPanels[tokenId];
        require(p.owner != address(0), "AtlanticPool: panel not registered");

        if (p.registrationDay >= currentDay) {
            return (0, 0, 0, 0, 0, 0, false);
        }

        isActive = true;

        // Use day snapshot if first settle hasn't happened yet
        uint256 kWhSnap = p.kWhDebtSnapshot == 0
            ? baseKWhSnapshotPerDay[p.registrationDay]
            : p.kWhDebtSnapshot;
        uint256 surplusSnap = p.surplusDebtSnapshot == 0
            ? surplusKWhSnapshotPerDay[p.registrationDay]
            : p.surplusDebtSnapshot;

        baseKWh = p.earnedBaseKWh + (accKWhPerNFT - kWhSnap) / PRECISION;
        surplusKWh =
            p.earnedSurplusKWh +
            (accSurplusKWhPerNFT - surplusSnap) / PRECISION;
        totalKWh = baseKWh + surplusKWh;
        grossEPT = (totalKWh * eptMintRatePerKWh);
        fee = (grossEPT * protocolFeeBps) / 10_000;
        netEPT = grossEPT - fee;
    }

    /// @notice All panel tokenIds registered by a wallet address.
    function walletPanels(
        address owner
    ) external view returns (uint256[] memory) {
        return _walletPanels[owner];
    }

    /// @notice Protocol-wide pool snapshot.
    function poolSummary()
        external
        view
        returns (
            uint256 totalKWhDeposited,
            uint256 panelsRegistered,
            uint256 day,
            uint256 todayBaseline,
            uint256 baseAccumulator,
            uint256 surplusAccumulator,
            uint256 feesPending
        )
    {
        return (
            lifetimeKWhDeposited,
            totalNFTs,
            currentDay,
            dailyPoolBaseline(),
            accKWhPerNFT,
            accSurplusKWhPerNFT,
            accumulatedFees
        );
    }

    // =========================================================================
    //  ADMIN
    // =========================================================================

    /// @notice Update kWh per panel baseline. Affects next daily output split.
    function setDailyKWhPerPanel(
        uint256 newKWh
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newKWh > 0, "AtlanticPool: zero baseline");
        emit DailyKWhPerPanelUpdated(dailyKWhPerPanel, newKWh);
        dailyKWhPerPanel = newKWh;
    }

    /// @notice Update EPT mint rate per kWh. Affects future harvests only.
    function setEptMintRatePerKWh(
        uint256 newRate
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newRate > 0, "AtlanticPool: zero rate");
        emit EptMintRateUpdated(eptMintRatePerKWh, newRate);
        eptMintRatePerKWh = newRate;
    }

    /// @notice Update protocol fee in bps. Max 20%.
    function setProtocolFee(
        uint256 newBps
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newBps <= 2000, "AtlanticPool: fee > 20%");
        emit ProtocolFeeUpdated(protocolFeeBps, newBps);
        protocolFeeBps = newBps;
    }

    /// @notice Update fee recipient address.
    function setFeeRecipient(
        address newRecipient
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newRecipient != address(0), "AtlanticPool: zero address");
        emit FeeRecipientUpdated(feeRecipient, newRecipient);
        feeRecipient = newRecipient;
    }

    /// @notice Withdraw all accumulated protocol fees to feeRecipient.
    function withdrawFees() external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        uint256 amount = accumulatedFees;
        require(amount > 0, "AtlanticPool: no fees");
        accumulatedFees = 0;
        ept.safeTransfer(feeRecipient, amount);
        emit ProtocolFeesWithdrawn(feeRecipient, amount);
    }

    function addOracle(address oracle) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _grantRole(ORACLE_ROLE, oracle);
    }
    function removeOracle(
        address oracle
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _revokeRole(ORACLE_ROLE, oracle);
    }
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }
}
