// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;
import {Base} from 'test/Base.t.sol';
import {Silo} from 'src/utils/Silo.sol';
import {sRLX, UserCooldown} from 'src/sRLX.sol';
import 'forge-std/console.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';

contract sRLXTest is Base {
    bytes32 public constant DEFAULT_ADMIN_ROLE = keccak256('DEFAULT_ADMIN_ROLE');
    bytes32 public constant BLACKLISTED_ADDRESS = keccak256('BLACKLISTED_ADDRESS');

    function setUp() public override {
        super.setUp();
    }

    function test_InitializationShouldSetTheCorrectOwner() external {
        assertEq(srlx.owner(), users.admin);
    }

    function test_InitializationOwnerShouldHaveDefault_Admin_Role() external {
        assertEq(srlx.hasRole(srlx.DEFAULT_ADMIN_ROLE(), users.admin), true);
    }

    function test_InitializationUnderlyingAssetIsRLX() external {
        assertEq(srlx.asset(), address(rlx));
    }

    function test_InitializationTokenNameAndSymbol() external {
        assertEq(srlx.name(), 'Staked RLX');
        assertEq(srlx.symbol(), 'sRLX');
    }

    function test_InitializationTokenDecimals() external {
        assertEq(srlx.decimals(), 18);
    }

    function test_InitializationSetSiloAddressCorrectly() external {
        assertEq(address(srlx.silo()), address(silo));
    }

    function test_InitializationSetVestingPeriodCorrectly() external {
        assertEq(srlx.vestingPeriod(), 8 hours);
    }

    function test_InitializationSetCoolDownDurationCorrectly() external {
        assertEq(srlx.cooldownDuration(), 30 days);
    }

    function test_Deposit_RevertIfItIsPaused() external {
        uint256 amountToWithdraw = 10e18;
        vm.prank(users.admin);
        srlx.pause();

        vm.startPrank(users.ade);
        vm.expectRevert();
        srlx.deposit(amountToWithdraw, users.ade);
        vm.stopPrank();
    }

    function test_Deposit_Revert_WhenBlacklistedAddressCalls() external {
        uint256 amountToWithdraw = 10e18;

        vm.prank(users.admin);
        srlx.addToBlackList(users.ade);

        vm.prank(users.ade);
        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.deposit(amountToWithdraw, users.ade);
    }

    function test_Deposit_Revert_WhenAssetIsEqualToZero() external {
        vm.prank(users.ade);
        vm.expectRevert(sRLX.ZeroNotAllowed.selector);
        srlx.deposit(0, users.ade);
    }

    function test_Deposit_Revert_WhenMinimumSharesIsBeingViolated() external {
        uint256 smallAmount = 0.9e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), smallAmount);
        vm.expectRevert(sRLX.MinimumSharesViolation.selector);
        srlx.deposit(smallAmount, users.ade);
        vm.stopPrank();
    }

    function test_Deposit_Revert_IfEitherOfTheCallerOrTheReceiverIsBlacklisted() external {
        uint256 amountToWithdraw = 10e18;
        vm.startPrank(users.admin);
        // blacklisting Ade, the caller.
        srlx.addToBlackList(users.ade);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToWithdraw);
        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.deposit(amountToWithdraw, users.sola);

        vm.startPrank(users.admin);
        // blacklisting Sola, the receiver.
        srlx.addToBlackList(users.sola);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToWithdraw);
        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.deposit(amountToWithdraw, users.sola);
    }

    function test_Withdraw_RevertIfItIsPaused() external {
        uint256 amountToWithdraw = 10e18;
        vm.prank(users.admin);
        srlx.pause();

        vm.startPrank(users.ade);
        vm.expectRevert();
        srlx.withdraw(amountToWithdraw, users.ade, users.ade);
        vm.stopPrank();
    }

    function test_Withdraw_Revert_IfTheCooldownIsOn() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        vm.stopPrank();

        vm.startPrank(users.ade);

        vm.expectRevert(sRLX.CooldownOn.selector);

        srlx.withdraw(amount, users.ade, users.ade);
        vm.stopPrank();
    }

    function test_Withdraw_Revert_IfEitherOfTheCallerOrTheReceiverIsBlacklisted() external {
        uint256 amountToWithdraw = 10e18;
        uint256 amountToDeposit = 10e18;
        vm.startPrank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToDeposit);
        srlx.deposit(amountToDeposit, users.ade);

        vm.startPrank(users.admin);
        // blacklisting Ade, the caller.

        srlx.addToBlackList(users.ade);

        vm.startPrank(users.ade);

        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.withdraw(amountToWithdraw, users.sola, users.ade);

        vm.stopPrank();

        vm.startPrank(users.admin);
        // blacklisting Sola, the receiver.
        srlx.addToBlackList(users.sola);

        vm.startPrank(users.ade);

        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.withdraw(amountToWithdraw, users.sola, users.ade);
    }

    function test_Withdraw_Revert_IfTheAssetToWithdrawIsZero() external {
        uint256 amountToDeposit = 10e18;
        vm.prank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToDeposit);
        srlx.deposit(amountToDeposit, users.ade);
        vm.stopPrank();

        // blacklisting Ade, the caller.
        vm.prank(users.ade);
        vm.expectRevert(sRLX.ZeroNotAllowed.selector);
        srlx.withdraw(0, users.sola, users.ade);
    }

    function test_Withdraw_Revert_WhenMinimumSharesIsBeingViolated() external {
        uint256 smallAmount = 1.9e18;
        uint256 dangerousAmount = 1e18;
        vm.prank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), smallAmount);
        srlx.deposit(smallAmount, users.ade);
        vm.stopPrank();

        vm.prank(users.ade);
        vm.expectRevert(sRLX.MinimumSharesViolation.selector);
        srlx.withdraw(dangerousAmount, users.sola, users.ade);
    }

    function test_Deposit_Withdraw_SuccessfullyByTheUserIfCooldownDurationIsZero() external {
        uint256 smallAmount = 10e18;
        uint256 rlxInitialBalanceOfAde = rlx.balanceOf(users.ade);
        uint256 srlxInitialBalanceOfAde = srlx.balanceOf(users.ade);
        uint256 initialTotalAssetSrlxTotalAssets = srlx.totalAssets();
        vm.prank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), smallAmount);
        srlx.deposit(smallAmount, users.ade);

        uint256 rlxAfterDepositBalanceOfAde = rlx.balanceOf(users.ade);
        uint256 srlxAfterDepositBalanceOfAde = srlx.balanceOf(users.ade);

        assertEq(srlxAfterDepositBalanceOfAde - smallAmount, srlxInitialBalanceOfAde);
        assertEq(initialTotalAssetSrlxTotalAssets + smallAmount, srlx.totalAssets());

        srlx.withdraw(smallAmount, users.ade, users.ade);
        vm.stopPrank();

        assertEq(rlxAfterDepositBalanceOfAde + smallAmount, rlx.balanceOf(users.ade));
        assertEq(srlx.balanceOf(users.ade), 0);
    }

    function test_Mint_RevertIfItIsPaused() external {
        uint256 amountToMint = 10e18;
        vm.prank(users.admin);
        srlx.pause();

        vm.startPrank(users.ade);
        vm.expectRevert();
        srlx.mint(amountToMint, users.ade);
        vm.stopPrank();
    }

    function test_Mint_Revert_WhenBlacklistedAddressCalls() external {
        uint256 amountToMint = 10e18;

        vm.prank(users.admin);
        srlx.addToBlackList(users.ade);

        vm.prank(users.ade);
        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.mint(amountToMint, users.ade);
    }

    function test_Mint_Revert_WhenSharesIsEqualToZero() external {
        vm.prank(users.ade);
        vm.expectRevert(sRLX.ZeroNotAllowed.selector);
        srlx.mint(0, users.ade);
    }

    function test_Mint_Revert_WhenMinimumSharesIsBeingViolated() external {
        uint256 smallAmount = 0.9e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), smallAmount);
        vm.expectRevert(sRLX.MinimumSharesViolation.selector);
        srlx.mint(smallAmount, users.ade);
        vm.stopPrank();
    }

    function test_Mint_Revert_IfEitherOfTheCallerOrTheReceiverIsBlacklisted() external {
        uint256 amountToMint = 10e18;
        vm.startPrank(users.admin);
        // blacklisting Ade, the caller.
        srlx.addToBlackList(users.ade);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToMint);
        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.mint(amountToMint, users.sola);

        vm.startPrank(users.admin);
        // blacklisting Sola, the receiver.
        srlx.addToBlackList(users.sola);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToMint);
        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.mint(amountToMint, users.sola);
    }

    function test_Redeem_RevertIfItIsPaused() external {
        uint256 amountToRedeem = 10e18;
        vm.prank(users.admin);
        srlx.pause();

        vm.startPrank(users.ade);
        vm.expectRevert();
        srlx.redeem(amountToRedeem, users.ade, users.ade);
        vm.stopPrank();
    }

    function test_Redeem_Revert_IfTheCooldownIsOn() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.mint(amount, users.ade);
        vm.stopPrank();

        vm.startPrank(users.ade);

        vm.expectRevert(sRLX.CooldownOn.selector);

        srlx.redeem(amount, users.ade, users.ade);
        vm.stopPrank();
    }

    function test_Redeem_Revert_IfEitherOfTheCallerOrTheReceiverIsBlacklisted() external {
        uint256 amountToRedeem = 10e18;
        uint256 amountToMint = 10e18;
        vm.startPrank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToMint);
        srlx.mint(amountToMint, users.ade);

        vm.startPrank(users.admin);
        // blacklisting Ade, the caller.

        srlx.addToBlackList(users.ade);

        vm.startPrank(users.ade);

        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.redeem(amountToRedeem, users.sola, users.ade);

        vm.stopPrank();

        vm.startPrank(users.admin);
        // blacklisting Sola, the receiver.
        srlx.addToBlackList(users.sola);

        vm.startPrank(users.ade);

        vm.expectRevert(sRLX.BlacklistedAddressNotAllowed.selector);
        srlx.redeem(amountToRedeem, users.sola, users.ade);
    }

    function test_Redeem_Revert_IfTheAssetToWithdrawIsZero() external {
        uint256 amountToMint = 10e18;
        vm.prank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amountToMint);
        srlx.mint(amountToMint, users.ade);
        vm.stopPrank();

        // blacklisting Ade, the caller.
        vm.prank(users.ade);
        vm.expectRevert(sRLX.ZeroNotAllowed.selector);
        srlx.redeem(0, users.sola, users.ade);
    }

    function test_Redeem_Revert_WhenMinimumSharesIsBeingViolated() external {
        uint256 smallAmount = 1.9e18;
        uint256 dangerousAmount = 1e18;
        vm.prank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), smallAmount);
        srlx.mint(smallAmount, users.ade);
        vm.stopPrank();

        vm.prank(users.ade);
        vm.expectRevert(sRLX.MinimumSharesViolation.selector);
        srlx.redeem(dangerousAmount, users.sola, users.ade);
    }

    function test_Mint_Redeem_SuccessfullyByTheUserIfCooldownDurationIsZero() external {
        uint256 smallAmount = 10e18;
        uint256 rlxInitialBalanceOfAde = rlx.balanceOf(users.ade);
        uint256 srlxInitialBalanceOfAde = srlx.balanceOf(users.ade);
        uint256 initialTotalAssetSrlxTotalAssets = srlx.totalAssets();
        vm.prank(users.admin);
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), smallAmount);
        srlx.mint(smallAmount, users.ade);

        uint256 rlxAfterDepositBalanceOfAde = rlx.balanceOf(users.ade);
        uint256 srlxAfterDepositBalanceOfAde = srlx.balanceOf(users.ade);

        assertEq(srlxAfterDepositBalanceOfAde - smallAmount, srlxInitialBalanceOfAde);
        assertEq(initialTotalAssetSrlxTotalAssets + smallAmount, srlx.totalAssets());

        srlx.redeem(smallAmount, users.ade, users.ade);
        vm.stopPrank();

        assertEq(rlxAfterDepositBalanceOfAde + smallAmount, rlx.balanceOf(users.ade));
        assertEq(srlx.balanceOf(users.ade), 0);
    }

    function test_CooldownAssets_Revert_IfTheCooldownDurationIsZero() external {
        uint256 amount = 10e18;
        vm.prank(users.admin);
        // Setting the cooldown duration to zero
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // Calling on cooldown assets now
        vm.expectRevert(sRLX.CooldownOff.selector);
        srlx.cooldownAssets(amount);
    }

    function test_CooldownAssets_Revert_IfTheAssetsIsGreaterThanTheMaxWithdraw() external {
        uint256 amount = 10e18;
        uint256 excessWithdrawalAmount = 11e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // Calling on cooldown assets now
        vm.expectRevert(sRLX.ExcessWithdrawalAmount.selector);
        srlx.cooldownAssets(excessWithdrawalAmount);
    }

    function test_CooldownAssets_SetTheCooldownAmountAndCooldownEndCorrectly() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // Calling on cooldown assets now
        srlx.cooldownAssets(amount);

        UserCooldown memory usercooldown = srlx.getUserCooldown(users.ade);
        assertEq(usercooldown.cooldownAmount, amount);
        assertEq(usercooldown.cooldownEnd, uint120(block.timestamp) + srlx.cooldownDuration());
    }

    function test_CooldownAssets_SuccessfullyTransferTheStakeAmountToSiloContractAfterUserCalls()
        external
    {
        uint256 amount = 10e18;
        uint256 srlxInitialBalanceOfAde = srlx.balanceOf(users.ade);
        uint256 rlxInitialBalanceOfSilo = rlx.balanceOf(address(silo));

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // assert that Ade got the srlx shares after the deposit
        assertEq(srlxInitialBalanceOfAde + amount, srlx.balanceOf(users.ade));
        // Calling on cooldown assets now
        srlx.cooldownAssets(amount);

        // assert the shares got burnt after Ade calls cooldownAssets
        assertEq(srlx.balanceOf(users.ade), 0);

        // assert that the silo contract receives the rlx balance
        assertEq(rlx.balanceOf(address(silo)) - amount, rlxInitialBalanceOfSilo);
    }

    function test_CooldownAssets_EventEmittedAfterAssetCooldown() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // assert that Ade got the srlx shares after the deposit
        // Calling on cooldown assets now
        vm.expectEmit(true, true, true, false);
        emit sRLX.UnstakeRequested(
            users.ade,
            srlx.previewWithdraw(amount),
            amount,
            srlx.getUserCooldown(users.ade).cooldownEnd
        );
        srlx.cooldownAssets(amount);
    }

    function test_CooldownShares_Revert_IfTheCooldownDurationIsZero() external {
        uint256 amount = 10e18;
        vm.prank(users.admin);
        // Setting the cooldown duration to zero
        srlx.setCooldownDuration(0);

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // Calling on cooldown assets now
        vm.expectRevert(sRLX.CooldownOff.selector);
        srlx.cooldownShares(amount);
    }

    function test_CooldownShares_Revert_IfTheAssetsIsGreaterThanTheMaxWithdraw() external {
        uint256 amount = 10e18;
        uint256 excessWithdrawalAmount = 11e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // Calling on cooldown assets now
        vm.expectRevert(sRLX.ExcessiveRedeemAmount.selector);
        srlx.cooldownShares(excessWithdrawalAmount);
    }

    function test_CooldownShares_SetTheCooldownAmountAndCooldownEndCorrectly() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // Calling on cooldown assets now
        srlx.cooldownShares(amount);

        UserCooldown memory usercooldown = srlx.getUserCooldown(users.ade);
        assertEq(usercooldown.cooldownAmount, amount);
        assertEq(usercooldown.cooldownEnd, uint120(block.timestamp) + srlx.cooldownDuration());
    }

    function test_CooldownShares_SuccessfullyTransferTheStakeAmountToSiloContractAfterUserCalls()
        external
    {
        uint256 amount = 10e18;
        uint256 srlxInitialBalanceOfAde = srlx.balanceOf(users.ade);
        uint256 rlxInitialBalanceOfSilo = rlx.balanceOf(address(silo));

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // assert that Ade got the srlx shares after the deposit
        assertEq(srlxInitialBalanceOfAde + amount, srlx.balanceOf(users.ade));
        // Calling on cooldown assets now
        srlx.cooldownShares(amount);

        // assert the shares got burnt after Ade calls cooldownAssets
        assertEq(srlx.balanceOf(users.ade), 0);

        // assert that the silo contract receives the rlx balance
        assertEq(rlx.balanceOf(address(silo)) - amount, rlxInitialBalanceOfSilo);
    }

    function test_CooldownShares_EventEmittedAfterAssetCooldown() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);
        srlx.deposit(amount, users.ade);
        // assert that Ade got the srlx shares after the deposit
        // Calling on cooldown assets now
        vm.expectEmit(true, true, true, false);
        emit sRLX.UnstakeRequested(
            users.ade,
            srlx.previewWithdraw(amount),
            amount,
            srlx.getUserCooldown(users.ade).cooldownEnd
        );
        srlx.cooldownShares(amount);
    }

    function test_setVestingPeriod_SetVestingPeriodCorrectly() external {
        assertEq(srlx.vestingPeriod(), 8 hours);
    }

    function test_recoverToken_RevertIfTokenBeingRecoveredIsSrlx() external {
        deal({token: address(rlx), to: address(srlx), give: 100e6, adjust: true});
        uint256 recoverAmount = 100e6;
        vm.startPrank(users.admin);
        vm.expectRevert(sRLX.InvalidToken.selector);
        srlx.recoverToken(address(rlx), users.ade, recoverAmount);
        vm.stopPrank();
    }

    function test_getUnvestedAmount_AssertUnvestedAmountIsZero() external {
        assertEq(srlx.getUnvestedAmount(), 0);
    }

    function test_transferInReward_AssertOnlyYieldDistributorCanCallTheFunction() external {
        // Not the yield distributor this time around
        uint256 amountToTransfer = 10e18;
        vm.startPrank(users.ade);
        vm.expectRevert(sRLX.OnlyYieldDistributor.selector);
        srlx.transferInRewards(amountToTransfer);

        vm.stopPrank();
    }

    function test_transferInReward_YieldDistributorCanCallTheFunctionSuccessfully() external {
        deal({token: address(rlx), to: address(yieldDistributor), give: 100e18, adjust: true});
        uint256 balanceBeforeOfRlxOfTheContract = srlx.balanceOf(address(srlx));
        // Not the yield distributor this time around
        uint256 amountToTransfer = 10e18;
        vm.startPrank(address(yieldDistributor));
        rlx.approve(address(srlx), amountToTransfer);
        srlx.transferInRewards(amountToTransfer);

        vm.stopPrank();

        assertEq(balanceBeforeOfRlxOfTheContract + amountToTransfer, rlx.balanceOf(address(srlx)));
    }

    function test_Unstake_Revert_If_The_User_Cooldown_Assets_Is_Zero() external {
        uint256 amount = 10e18;

        vm.startPrank(users.ade);
        rlx.approve(address(srlx), amount);

        srlx.deposit(amount, users.ade);

        // FastForwarding Above the cool down duration period

        vm.warp(31 days);

        vm.expectRevert(sRLX.InvalidCooldownAmount.selector);

        srlx.unstake(users.ade);
        vm.stopPrank();
    }
}
