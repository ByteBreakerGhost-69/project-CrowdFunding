// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

contract Crowdfunding {

    struct Campaign {
        address payable creator;
        string title;
        string description;
        uint256 targetAmount;
        uint256 collectedAmount;
        uint256 deadline;
        bool isActive;
    }

    mapping(uint256 => Campaign) public campaigns;
    mapping(uint256 => mapping(address => uint256)) public contributions;
    uint256 public nextCampaignId;

    bool private locked; // Reentrancy guard

    // EVENTS
    event CampaignCreated(uint256 indexed campaignId, address indexed creator, string title, uint256 targetAmount, uint256 deadline);
    event ContributionMade(uint256 indexed campaignId, address indexed contributor, uint256 amount);
    event CampaignClosed(uint256 indexed campaignId, bool success);
    event RefundIssued(uint256 indexed campaignId, address indexed contributor, uint256 amount);
    event CampaignCancelled(uint256 indexed campaignId);

    // MODIFIER
    modifier onlyCreator(uint256 _campaignId) {
        require(msg.sender == campaigns[_campaignId].creator, "Not campaign creator");
        _;
    }

    modifier noReentrant() {
        require(!locked, "Reentrancy attack!");
        locked = true;
        _;
        locked = false;
    }

    // CREATE CAMPAIGN
    function createCampaign(
        string memory _title,
        string memory _description,
        uint256 _targetAmount,
        uint256 _durationInDays
    ) external {
        require(_targetAmount > 0, "Target must be > 0");
        require(_durationInDays > 0, "Duration must be > 0");

        uint256 deadline = block.timestamp + (_durationInDays * 1 days);

        campaigns[nextCampaignId] = Campaign({
            creator: payable(msg.sender),
            title: _title,
            description: _description,
            targetAmount: _targetAmount,
            collectedAmount: 0,
            deadline: deadline,
            isActive: true
        });

        emit CampaignCreated(nextCampaignId, msg.sender, _title, _targetAmount, deadline);
        nextCampaignId++;
    }

    // CONTRIBUTE
    function contribute(uint256 _campaignId) external payable {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.isActive, "Campaign not active");
        require(block.timestamp < campaign.deadline, "Deadline passed");
        require(msg.value > 0, "Must send ETH");

        campaign.collectedAmount += msg.value;
        contributions[_campaignId][msg.sender] += msg.value;

        emit ContributionMade(_campaignId, msg.sender, msg.value);
    }

    // CLOSE CAMPAIGN
    function closeCampaign(uint256 _campaignId) external onlyCreator(_campaignId) noReentrant {
        Campaign storage campaign = campaigns[_campaignId];

        require(campaign.isActive, "Already closed");
        require(block.timestamp >= campaign.deadline, "Deadline not reached");

        bool isSuccess = campaign.collectedAmount >= campaign.targetAmount;
        campaign.isActive = false;

        if (isSuccess) {
            uint256 amount = campaign.collectedAmount;
            campaign.collectedAmount = 0;

            (bool success, ) = campaign.creator.call{value: amount}("");
            require(success, "Transfer failed");
        }

        emit CampaignClosed(_campaignId, isSuccess);
    }

    // REFUND
    function refund(uint256 _campaignId) external noReentrant {
        Campaign storage campaign = campaigns[_campaignId];

        require(block.timestamp >= campaign.deadline, "Campaign not ended");
        require(campaign.collectedAmount < campaign.targetAmount, "Campaign successful");

        uint256 amount = contributions[_campaignId][msg.sender];
        require(amount > 0, "No contribution");

        contributions[_campaignId][msg.sender] = 0;

        (bool success, ) = msg.sender.call{value: amount}("");
        require(success, "Refund failed");

        emit RefundIssued(_campaignId, msg.sender, amount);
    }

    // CANCEL CAMPAIGN
    function cancelCampaign(uint256 _campaignId) external onlyCreator(_campaignId) {
        Campaign storage campaign = campaigns[_campaignId];
        require(campaign.isActive, "Already closed");

        campaign.isActive = false;
        emit CampaignCancelled(_campaignId);
    }

    // GET DETAILS
    function getCampaignDetails(uint256 _campaignId)
        external
        view
        returns (
            address payable,
            string memory,
            string memory,
            uint256,
            uint256,
            uint256,
            bool
        )
    {
        Campaign storage campaign = campaigns[_campaignId];
        return (
            campaign.creator,
            campaign.title,
            campaign.description,
            campaign.targetAmount,
            campaign.collectedAmount,
            campaign.deadline,
            campaign.isActive
        );
    }
}
