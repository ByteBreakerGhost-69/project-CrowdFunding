// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import {Test} from "forge-std/Test.sol";
import {Crowdfunding} from "../src/CrowdFunding.sol";

contract CrowdFundingTest is Test {
    Crowdfunding public crowdfunding;

    address creator = makeAddr("creator");
    address donor1 = makeAddr("donor1");
    address donor2 = makeAddr("donor2");

    uint256 constant TARGET = 10 ether;
    uint256 constant DURATION_DAYS = 7;

    function setUp() public {
        crowdfunding = new Crowdfunding();
        vm.deal(creator, 100 ether);
        vm.deal(donor1, 100 ether);
        vm.deal(donor2, 100 ether);
    }

    function _createCampaign() internal returns (uint256 campaignId) {
        vm.prank(creator);
        crowdfunding.createCampaign("Title", "Description", TARGET, DURATION_DAYS);
        campaignId = 0;
    }

    // ---------------------------------------------------------------
    // createCampaign
    // ---------------------------------------------------------------

    function test_CreateCampaign_HappyPath() public {
        uint256 id = _createCampaign();

        (
            address payable c,
            string memory title,
            string memory description,
            uint256 target,
            uint256 collected,
            uint256 deadline,
            bool isActive,
            bool isCancelled
        ) = crowdfunding.campaigns(id);

        assertEq(c, creator);
        assertEq(title, "Title");
        assertEq(description, "Description");
        assertEq(target, TARGET);
        assertEq(collected, 0);
        assertEq(deadline, block.timestamp + DURATION_DAYS * 1 days);
        assertTrue(isActive);
        assertFalse(isCancelled);
        assertEq(crowdfunding.nextCampaignId(), 1);
    }

    function test_CreateCampaign_RevertsOnZeroTarget() public {
        vm.prank(creator);
        vm.expectRevert("Target must be > 0");
        crowdfunding.createCampaign("Title", "Desc", 0, DURATION_DAYS);
    }

    function test_CreateCampaign_RevertsOnZeroDuration() public {
        vm.prank(creator);
        vm.expectRevert("Duration must be > 0");
        crowdfunding.createCampaign("Title", "Desc", TARGET, 0);
    }

    function test_CreateCampaign_RevertsOnEmptyTitle() public {
        vm.prank(creator);
        vm.expectRevert("Invalid title length");
        crowdfunding.createCampaign("", "Desc", TARGET, DURATION_DAYS);
    }

    function test_CreateCampaign_RevertsOnTitleTooLong() public {
        string memory longTitle = new string(101);
        vm.prank(creator);
        vm.expectRevert("Invalid title length");
        crowdfunding.createCampaign(longTitle, "Desc", TARGET, DURATION_DAYS);
    }

    function test_CreateCampaign_RevertsOnDescriptionTooLong() public {
        string memory longDesc = new string(1001);
        vm.prank(creator);
        vm.expectRevert("Description too long");
        crowdfunding.createCampaign("Title", longDesc, TARGET, DURATION_DAYS);
    }

    // ---------------------------------------------------------------
    // contribute
    // ---------------------------------------------------------------

    function test_Contribute_HappyPath() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: 1 ether}(id);

        (, , , , uint256 collected, , , ) = crowdfunding.campaigns(id);
        assertEq(collected, 1 ether);
        assertEq(crowdfunding.contributions(id, donor1), 1 ether);
    }

    function test_Contribute_RevertsIfCampaignDoesNotExist() public {
        vm.prank(donor1);
        vm.expectRevert("Campaign does not exist");
        crowdfunding.contribute{value: 1 ether}(999);
    }

    function test_Contribute_RevertsAfterDeadline() public {
        uint256 id = _createCampaign();
        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(donor1);
        vm.expectRevert("Deadline passed");
        crowdfunding.contribute{value: 1 ether}(id);
    }

    function test_Contribute_RevertsOnZeroValue() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        vm.expectRevert("Must send ETH");
        crowdfunding.contribute{value: 0}(id);
    }

    function test_Contribute_RevertsIfCreatorContributesToOwnCampaign() public {
        uint256 id = _createCampaign();

        vm.prank(creator);
        vm.expectRevert("Creator cannot contribute to own campaign");
        crowdfunding.contribute{value: 1 ether}(id);
    }

    function test_Contribute_RevertsAfterCancellation() public {
        uint256 id = _createCampaign();

        vm.prank(creator);
        crowdfunding.cancelCampaign(id);

        vm.prank(donor1);
        vm.expectRevert("Campaign not active");
        crowdfunding.contribute{value: 1 ether}(id);
    }

    // ---------------------------------------------------------------
    // closeCampaign
    // ---------------------------------------------------------------

    function test_CloseCampaign_SuccessSendsFundsToCreator() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: TARGET}(id);

        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        uint256 creatorBalanceBefore = creator.balance;

        vm.prank(creator);
        crowdfunding.closeCampaign(id);

        assertEq(creator.balance, creatorBalanceBefore + TARGET);
        (, , , , uint256 collected, , bool isActive, ) = crowdfunding.campaigns(id);
        assertEq(collected, 0);
        assertFalse(isActive);
    }

    function test_CloseCampaign_FailureKeepsFundsForRefund() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: 1 ether}(id); // below target

        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(creator);
        crowdfunding.closeCampaign(id);

        (, , , , uint256 collected, , bool isActive, ) = crowdfunding.campaigns(id);
        assertEq(collected, 1 ether); // funds stay put, refund() handles payout
        assertFalse(isActive);
    }

    function test_CloseCampaign_RevertsIfNotCreator() public {
        uint256 id = _createCampaign();
        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(donor1);
        vm.expectRevert("Not campaign creator");
        crowdfunding.closeCampaign(id);
    }

    function test_CloseCampaign_RevertsBeforeDeadline() public {
        uint256 id = _createCampaign();

        vm.prank(creator);
        vm.expectRevert("Deadline not reached");
        crowdfunding.closeCampaign(id);
    }

    function test_CloseCampaign_RevertsIfAlreadyClosed() public {
        uint256 id = _createCampaign();
        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(creator);
        crowdfunding.closeCampaign(id);

        vm.prank(creator);
        vm.expectRevert("Already closed");
        crowdfunding.closeCampaign(id);
    }

    // ---------------------------------------------------------------
    // refund
    // ---------------------------------------------------------------

    function test_Refund_AfterFailedCampaign() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: 1 ether}(id);

        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        uint256 balanceBefore = donor1.balance;

        vm.prank(donor1);
        crowdfunding.refund(id);

        assertEq(donor1.balance, balanceBefore + 1 ether);
        assertEq(crowdfunding.contributions(id, donor1), 0);
    }

    function test_Refund_ImmediatelyAfterCancellation_NoWaitForDeadline() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: 1 ether}(id);

        vm.prank(creator);
        crowdfunding.cancelCampaign(id);

        // deadline has NOT passed yet, but refund should still work
        uint256 balanceBefore = donor1.balance;

        vm.prank(donor1);
        crowdfunding.refund(id);

        assertEq(donor1.balance, balanceBefore + 1 ether);
    }

    function test_Refund_RevertsIfCampaignSucceeded() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: TARGET}(id);

        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(donor1);
        vm.expectRevert("Refund not available");
        crowdfunding.refund(id);
    }

    function test_Refund_RevertsIfNoContribution() public {
        uint256 id = _createCampaign();
        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(donor2);
        vm.expectRevert("No contribution");
        crowdfunding.refund(id);
    }

    function test_Refund_RevertsOnDoubleRefund() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        crowdfunding.contribute{value: 1 ether}(id);

        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        vm.prank(donor1);
        crowdfunding.refund(id);

        vm.prank(donor1);
        vm.expectRevert("No contribution");
        crowdfunding.refund(id);
    }

    // ---------------------------------------------------------------
    // cancelCampaign
    // ---------------------------------------------------------------

    function test_CancelCampaign_RevertsIfNotCreator() public {
        uint256 id = _createCampaign();

        vm.prank(donor1);
        vm.expectRevert("Not campaign creator");
        crowdfunding.cancelCampaign(id);
    }

    function test_CancelCampaign_RevertsIfAlreadyClosed() public {
        uint256 id = _createCampaign();

        vm.prank(creator);
        crowdfunding.cancelCampaign(id);

        vm.prank(creator);
        vm.expectRevert("Already closed");
        crowdfunding.cancelCampaign(id);
    }

    // ---------------------------------------------------------------
    // Fuzz tests
    // ---------------------------------------------------------------

    function testFuzz_Contribute_AccumulatesCorrectly(uint96 amount1, uint96 amount2) public {
        vm.assume(amount1 > 0 && amount2 > 0);
        // keep within a realistic ETH supply bound so vm.deal doesn't overflow
        vm.assume(uint256(amount1) + uint256(amount2) < 1_000_000 ether);

        uint256 id = _createCampaign();

        vm.deal(donor1, amount1);
        vm.prank(donor1);
        crowdfunding.contribute{value: amount1}(id);

        vm.deal(donor2, amount2);
        vm.prank(donor2);
        crowdfunding.contribute{value: amount2}(id);

        (, , , , uint256 collected, , , ) = crowdfunding.campaigns(id);
        assertEq(collected, uint256(amount1) + uint256(amount2));
        assertEq(crowdfunding.contributions(id, donor1), amount1);
        assertEq(crowdfunding.contributions(id, donor2), amount2);
    }

    function testFuzz_RefundReturnsExactContribution(uint96 amount) public {
        vm.assume(amount > 0 && amount < 1_000_000 ether);

        uint256 id = _createCampaign();

        vm.deal(donor1, amount);
        vm.prank(donor1);
        crowdfunding.contribute{value: amount}(id);

        vm.warp(block.timestamp + DURATION_DAYS * 1 days + 1);

        uint256 balanceBefore = donor1.balance;
        vm.prank(donor1);
        crowdfunding.refund(id);

        assertEq(donor1.balance, balanceBefore + amount);
    }
}
