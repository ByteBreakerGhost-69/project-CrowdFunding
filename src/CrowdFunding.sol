// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

/// @title Crowdfunding
/// @notice Ethereum-based crowdfunding contract: create campaigns, contribute,
///         withdraw funds if the target is met, or refund contributors if it isn't.
contract Crowdfunding {
    // ---------------------------------------------------------------------
    // Constants
    // ---------------------------------------------------------------------

    /// @dev Caps on string length to bound gas cost of storing campaign metadata.
    uint256 public constant MAX_TITLE_LENGTH = 100;
    uint256 public constant MAX_DESCRIPTION_LENGTH = 1000;

    // ---------------------------------------------------------------------
    // Storage
    // ---------------------------------------------------------------------

    struct Campaign {
        address payable creator;
        string title;
        string description;
        uint256 targetAmount;
        uint256 collectedAmount;
        uint256 deadline;
        bool isActive;
        bool isCancelled; // tracked separately from isActive so refund() can
                           // distinguish "cancelled early" from "ended normally"
    }

    mapping(uint256 => Campaign) public campaigns;
    mapping(uint256 => mapping(address => uint256)) public contributions;
    uint256 public nextCampaignId;

    // Reentrancy guard
    bool private locked;

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------

    event CampaignCreated(
        uint256 indexed campaignId,
        address indexed creator,
        string title,
        uint256 targetAmount,
        uint256 deadline
    );
    event ContributionMade(uint256 indexed campaignId, address indexed contributor, uint256 amount);
    event CampaignClosed(uint256 indexed campaignId, bool success);
    event RefundIssued(uint256 indexed campaignId, address indexed contributor, uint256 amount);
    event CampaignCancelled(uint256 indexed campaignId);

    // ---------------------------------------------------------------------
    // Modifiers
    // ---------------------------------------------------------------------

    modifier onlyCreator(uint256 _campaignId) {
        require(msg.sender == campaigns[_campaignId].creator, "Not campaign creator");
        _;
    }

    /// @dev checks-effects-interactions is applied everywhere this is used;
    ///      this modifier is a defense-in-depth backstop, not the primary guard.
    modifier noReentrant() {
        require(!locked, "Reentrancy attack!");
        locked = true;
        _;
        locked = false;
    }

    // ---------------------------------------------------------------------
    // Campaign lifecycle
    // ---------------------------------------------------------------------

    function createCampaign(
        string memory _title,
        string memory _description,
        uint256 _targetAmount,
        uint256 _durationInDays
    ) external {
        require(_targetAmount > 0, "Target must be > 0");
        require(_durationInDays > 0, "Duration must be > 0");
        require(bytes(_title).length > 0 && bytes(_title).length <= MAX_TITLE_LENGTH, "Invalid title length");
        require(bytes(_description).length <= MAX_DESCRIPTION_LENGTH, "Description too long");

        uint256 deadline = block.timestamp + (_durationInDays * 1 days);
        uint256 campaignId = nextCampaignId;

        campaigns[campaignId] = Campaign({
            creator: payable(msg.sender),
            title: _title,
            description: _description,
            targetAmount: _targetAmount,
            collectedAmount: 0,
            deadline: deadline,
            isActive: true,
            isCancelled: false
        });

        nextCampaignId++;

        emit CampaignCreated(campaignId, msg.sender, _title, _targetAmount, deadline);
    }

    function contribute(uint256 _campaignId) external payable {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.creator != address(0), "Campaign does not exist");
        require(campaign.isActive, "Campaign not active");
        require(block.timestamp < campaign.deadline, "Deadline passed");
        require(msg.value > 0, "Must send ETH");
        require(msg.sender != campaign.creator, "Creator cannot contribute to own campaign");

        // Effects before any interaction (there is none here, but keep the
        // ordering consistent with the rest of the contract).
        campaign.collectedAmount += msg.value;
        contributions[_campaignId][msg.sender] += msg.value;

        emit ContributionMade(_campaignId, msg.sender, msg.value);
    }

    /// @notice Finalizes a campaign after its deadline. Sends the collected
    ///         funds to the creator if the target was met.
    function closeCampaign(uint256 _campaignId) external onlyCreator(_campaignId) noReentrant {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.isActive, "Already closed");
        require(block.timestamp >= campaign.deadline, "Deadline not reached");

        bool isSuccess = campaign.collectedAmount >= campaign.targetAmount;

        // checks-effects-interactions: state updated before the external call
        campaign.isActive = false;

        if (isSuccess) {
            uint256 amount = campaign.collectedAmount;
            campaign.collectedAmount = 0;

            (bool success, ) = campaign.creator.call{value: amount}("");
            require(success, "Transfer failed");
        }

        emit CampaignClosed(_campaignId, isSuccess);
    }

    /// @notice Lets a contributor reclaim funds if the campaign was cancelled
    ///         early, or if it ended without hitting its target.
    function refund(uint256 _campaignId) external noReentrant {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.creator != address(0), "Campaign does not exist");

        bool endedUnsuccessfully =
            block.timestamp >= campaign.deadline && campaign.collectedAmount < campaign.targetAmount;

        require(campaign.isCancelled || endedUnsuccessfully, "Refund not available");

        uint256 amount = contributions[_campaignId][msg.sender];
        require(amount > 0, "No contribution");

        // checks-effects-interactions: zero out balance before sending
        contributions[_campaignId][msg.sender] = 0;

        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "Refund failed");

        emit RefundIssued(_campaignId, msg.sender, amount);
    }

    /// @notice Lets the creator cancel a campaign before or after its deadline.
    ///         Contributors can call refund() immediately afterward, without
    ///         waiting for the original deadline.
    function cancelCampaign(uint256 _campaignId) external onlyCreator(_campaignId) {
        Campaign storage campaign = campaigns[_campaignId];
        require(campaign.isActive, "Already closed");

        campaign.isActive = false;
        campaign.isCancelled = true;

        emit CampaignCancelled(_campaignId);
    }
}
