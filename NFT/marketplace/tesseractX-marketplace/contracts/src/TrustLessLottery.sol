// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import {VRFConsumerBaseV2Plus} from "@chainlink/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";
import "@openzeppelin/contracts/utils/Counters.sol";

contract TrustlessLottery is VRFConsumerBaseV2Plus {
    using Counters for Counters.Counter;
    Counters.Counter private _lotteryIdCounter;

    // Struct to store lottery details
    struct LotteryInfo {
        uint256 id;
        uint256 startTime;
        uint256 endTime;
        address[] entrants; // List of entrants, repeated for each ticket
        address winner;
        uint256 prizePool;
        bool claimed;
        uint256 claimDeadline;
        uint256 requestId; // Chainlink VRF request ID
    }

    // Mappings
    mapping(uint256 => LotteryInfo) public lotteries; // lotteryId => LotteryInfo
    mapping(uint256 => uint256) public requestToLotteryId; // requestId => lotteryId
    mapping(address => address) public referrers; // user => referrer

    // Constants
    uint256 constant SECONDS_PER_DAY = 86400;
    uint256 constant SECONDS_TO_1400_UTC = 50400; // 14 * 3600
    uint256 public constant CLAIM_PERIOD = 7 days;

    // Fees
    uint256 public TicketPrice = 0.001 ether;
    uint256 public DeveloperFee = 500; // 5%

    // VRF Configuration
    bytes32 public keyHash;
    uint32 public callbackGasLimit = 600000;
    uint16 public requestConfirmations = 3;
    uint32 public numWords = 1; // One random number to select the winner
    uint256 s_subscriptionId;

    // fee address for fee distribution
    address public feeAddress;

    address public endAddress;

    // Events
    event LotteryStarted(
        uint256 indexed lotteryId,
        uint256 startTime,
        uint256 endTime,
        uint256 ticketPrice
    );
    event TicketPurchased(
        uint256 indexed lotteryId,
        address indexed entrant,
        uint256 numberOfTickets,
        uint256 ticketValue
    );
    event RandomnessRequested(uint256 indexed lotteryId, uint256 requestId);
    event WinnerSelected(uint256 indexed lotteryId, address indexed winner);
    event PrizeClaimed(
        uint256 indexed lotteryId,
        address indexed winner,
        uint256 amount
    );
    event PrizeRolledOver(
        uint256 indexed fromLotteryId,
        uint256 indexed toLotteryId,
        uint256 amount
    );
    event TicketPriceUpdated(uint256 indexed lotteryId, uint256 newTicketPrice);

    /**
     * @dev Constructor initializes the contract with VRF parameters and feeAddress.
     * @param subscriptionId Chainlink VRF subscription ID
     * @param vrfCoordinator Address of the VRF Coordinator (network-specific)
     * @param _keyHash Gas lane key hash for VRF requests
     * @param _feeAddress Address to receive the fee
     */
    constructor(
        uint256 subscriptionId,
        address vrfCoordinator,
        bytes32 _keyHash,
        address _feeAddress,
        address _endAddress
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        s_subscriptionId = subscriptionId;
        keyHash = _keyHash;
        feeAddress = _feeAddress;
        endAddress = _endAddress;
        startNewLottery();
    }

    modifier onlyendAddress() {
        require(
            msg.sender == endAddress,
            "Only endAddress can call this function"
        );
        _;
    }

    /**
     * @dev Returns the current lottery ID.
     */
    function getCurrentLotteryId() external view returns (uint256) {
        return _lotteryIdCounter.current();
    }

    /**
     * @dev Returns the lottery details for a given lottery ID.
     * @param lotteryId ID of the lottery
     */
    function getLotteryInfo(
        uint256 lotteryId
    ) external view returns (LotteryInfo memory) {
        return lotteries[lotteryId];
    }

    /**
     * @dev Allows users to enter the lottery by purchasing tickets.
     * @param _numberOfTickets Number of tickets to purchase
     * @param _referrer Address of the referrer (if any)
     */
    function enterLottery(
        uint256 _numberOfTickets,
        address _referrer
    ) external payable {
        uint256 currentLotteryId = _lotteryIdCounter.current();
        LotteryInfo storage lottery = lotteries[currentLotteryId];

        require(
            block.timestamp < lottery.endTime,
            "Lottery entry period has ended"
        );
        require(
            msg.value == _numberOfTickets * TicketPrice,
            "Incorrect payment amount"
        );

        // Accumulate prize pool
        lottery.prizePool += msg.value;

        // Add tickets by repeating the entrant's address
        for (uint256 i = 0; i < _numberOfTickets; i++) {
            lottery.entrants.push(msg.sender);
        }

        // Handle referrer free ticket
        if (
            _referrer != address(0) &&
            _referrer != msg.sender &&
            referrers[msg.sender] == address(0) &&
            _numberOfTickets >= 10
        ) {
            referrers[msg.sender] = _referrer;
            lottery.entrants.push(_referrer);
            emit TicketPurchased(currentLotteryId, _referrer, 1, 0);
        }

        emit TicketPurchased(
            currentLotteryId,
            msg.sender,
            _numberOfTickets,
            msg.value
        );
    }

    /**
     * @dev Ends a specified lottery and requests randomness from Chainlink VRF.
     * @param lotteryId ID of the lottery to end
     */
    function endLottery(uint256 lotteryId) external onlyendAddress {
        LotteryInfo storage lottery = lotteries[lotteryId];
        require(lottery.startTime > 0, "Lottery not started");
        require(
            block.timestamp >= lottery.endTime,
            "Lottery has not ended yet"
        );

        if (lottery.entrants.length == 0) {
            startNewLottery();
            return;
        }

        if (lottery.entrants.length == 1) {
            lottery.winner = lottery.entrants[0];
            lottery.claimDeadline = block.timestamp + CLAIM_PERIOD;
            emit WinnerSelected(lotteryId, lottery.winner);
            startNewLottery();
            return;
        }

        // Request random words from Chainlink VRF
        uint256 requestId = s_vrfCoordinator.requestRandomWords(
            VRFV2PlusClient.RandomWordsRequest({
                keyHash: keyHash,
                subId: s_subscriptionId,
                requestConfirmations: requestConfirmations,
                callbackGasLimit: callbackGasLimit,
                numWords: numWords,
                extraArgs: VRFV2PlusClient._argsToBytes(
                    VRFV2PlusClient.ExtraArgsV1({
                        nativePayment: false // Pay with LINK
                    })
                )
            })
        );

        lottery.requestId = requestId;
        requestToLotteryId[requestId] = lotteryId;
        emit RandomnessRequested(lotteryId, requestId);
    }

    /**
     * @dev Fulfills the VRF request by selecting a winner using the random number.
     * @param _requestId The VRF request ID
     * @param _randomWords Array of random numbers provided by VRF
     */
    function fulfillRandomWords(
        uint256 _requestId,
        uint256[] calldata _randomWords
    ) internal override {
        uint256 lotteryId = requestToLotteryId[_requestId];
        LotteryInfo storage lottery = lotteries[lotteryId];
        require(lottery.requestId == _requestId, "Request ID mismatch");

        // Select winner using the first random word
        uint256 winnerIndex = _randomWords[0] % lottery.entrants.length;
        lottery.winner = lottery.entrants[winnerIndex];
        lottery.claimDeadline = block.timestamp + CLAIM_PERIOD;

        emit WinnerSelected(lotteryId, lottery.winner);

        // start a new lottery
        startNewLottery();
    }

    /**
     * @dev Allows the winner to claim their prize.
     * @param lotteryId ID of the lottery to claim the prize from
     */
    function claimPrize(uint256 lotteryId) external {
        LotteryInfo storage lottery = lotteries[lotteryId];
        require(msg.sender == lottery.winner, "Only the winner can claim");
        require(!lottery.claimed, "Prize already claimed");
        require(
            block.timestamp <= lottery.claimDeadline,
            "Claim period has expired"
        );

        uint256 developerShare = (lottery.prizePool * DeveloperFee) / 10000;
        uint256 winnerShare = lottery.prizePool - developerShare;

        lottery.claimed = true;

        // Transfer funds to winner and developer
        payable(feeAddress).transfer(developerShare);
        payable(msg.sender).transfer(winnerShare);

        emit PrizeClaimed(lotteryId, msg.sender, winnerShare);
    }

    /**
     * @dev Rolls over an unclaimed prize to the current lottery.
     * @param lotteryId ID of the lottery with an unclaimed prize
     */
    function rollover(uint256 lotteryId) external onlyendAddress {
        LotteryInfo storage lottery = lotteries[lotteryId];
        require(
            block.timestamp > lottery.claimDeadline,
            "Claim period not yet expired"
        );
        require(!lottery.claimed, "Prize already claimed");

        uint256 currentLotteryId = _lotteryIdCounter.current();
        LotteryInfo storage currentLottery = lotteries[currentLotteryId];

        lottery.claimed = true;
        currentLottery.prizePool += lottery.prizePool;

        emit PrizeRolledOver(lotteryId, currentLotteryId, lottery.prizePool);
    }

    function startNewLottery() private {
        _lotteryIdCounter.increment();
        uint256 currentLotteryId = _lotteryIdCounter.current();
        LotteryInfo storage currentLottery = lotteries[currentLotteryId];
        currentLottery.id = currentLotteryId;
        currentLottery.startTime = block.timestamp;
        currentLottery.endTime = getNext1400UTC();
        emit LotteryStarted(
            currentLotteryId,
            currentLottery.startTime,
            currentLottery.endTime,
            TicketPrice
        );
    }

    /**
     * @return The timestamp of the next 14:00 UTC
     */
    function getNext1400UTC() public view returns (uint256) {
        uint256 startOfDay = block.timestamp -
            (block.timestamp % SECONDS_PER_DAY);
        uint256 today1400 = startOfDay + SECONDS_TO_1400_UTC;
        if (block.timestamp < today1400) {
            return today1400;
        } else {
            return today1400 + SECONDS_PER_DAY;
        }
    }

    /**
     * @dev Sets the ticket price.
     * @param _newPrice New ticket price
     */
    function setTicketPrice(uint256 _newPrice) external onlyOwner {
        TicketPrice = _newPrice;
        uint256 currentLotteryId = _lotteryIdCounter.current();
        emit TicketPriceUpdated(currentLotteryId, _newPrice);
    }

    /**
     * @dev Sets the developer fee.
     * @param _newFee New developer fee
     */
    function setDeveloperFee(uint256 _newFee) external onlyOwner {
        require(_newFee <= 500, "Fee must be less than or equal to 500");
        DeveloperFee = _newFee;
    }

    /**
     * @dev Sets the developer address.
     * @param _newaddress New developer address
     */
    function setDeveloperAddress(address _newaddress) external onlyOwner {
        require(_newaddress != address(0), "Add valid address");
        feeAddress = _newaddress;
    }

    /**
     * @dev Sets the end address.
     * @param _newaddress New end address
     */
    function setendAddress(address _newaddress) external onlyOwner {
        require(_newaddress != address(0), "Add valid address");
        endAddress = _newaddress;
    }

    // Function to receive Ether
    receive() external payable {
        revert();
    }
}
