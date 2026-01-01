// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {Base} from 'test/Base.t.sol';
import {UserLock, AssetLock as AssetLockContract, AssetInfo} from 'src/AssetLock.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';

contract Assetlock is Base {
    function setUp() public override {
        super.setUp();
        vm.startPrank(users.admin);
    }

    function test_Initialization_EnforceLock_Is_ON() external view {
        assertTrue(assetLock.enforceLock());
    }

    function test_lockDuration() external view {
        (uint128 minimumLockDuration, uint128 maximumLockDuration) = assetLock.lockDuration();
        assertEq(minimumLockDuration, 365 days);
        assertEq(maximumLockDuration, 1095 days);
    }

    function test_ExpectCall_To_Revert_When_It_Is_Not_The_Owner() external {
        assetLock.setEnforceLock(false);
        vm.startPrank(users.sola);
        vm.expectRevert();
        assetLock.setEnforceLock(true);
    }

    function test_Set_Asset_Info_Should_Revert_When_The_Caller_Is_Not_The_Owner() external {
        assetLock.setAssetInfo(true, 200 days, address(mockUSDC));

        vm.startPrank(users.sola);
        vm.expectRevert();
        assetLock.setAssetInfo(true, 200 days, address(mockUSDC));
    }

    function test_Set_Asset_Info_Being_Set_As_Supported() external {
        uint256 maxToLock = 10_000e18;
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        AssetInfo memory assetInfo = assetLock.getAssetInfo(address(mockUSDC));
        assertTrue(assetInfo.isSupported);
    }

    function test_Set_Asset_Info_Being_Set_Not_Supported() external {
        uint256 maxToLock = 10_000e18;
        assetLock.setAssetInfo(false, maxToLock, address(mockUSDC));
        AssetInfo memory assetInfo = assetLock.getAssetInfo(address(mockUSDC));
        assertFalse(assetInfo.isSupported);
    }

    function test_Set_Lock_Duration_Should_Revert_When_Is_Not_Being_Called_By_The_Owner() external {
        assetLock.setLockDuration(365 days, 1095 days);

        vm.startPrank(users.sola);
        vm.expectRevert();
        assetLock.setLockDuration(365 days, 1095 days);
    }

    function test_Lock_Assset_Cannot_Be_Called_When_The_Contract_Is_Paused() external {
        assetLock.pause();
        vm.startPrank(users.ade);
        vm.expectRevert();
        assetLock.lockAsset(100e18, address(mockUSDC), 400);
    }

    function test_Lock_Asset_Revert_If_Amount_Is_Zero() external {
        vm.stopPrank();
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.ZeroInput.selector);
        assetLock.lockAsset(0, address(mockUSDC), 400);
    }

    function test_Lock_Asset_Revert_If_Asset_Is_Not_Supported() external {
        uint256 maxToLock = 10_000e18;
        uint128 lockDuration = 400 days;
        assetLock.setAssetInfo(false, maxToLock, address(mockUSDC));
        vm.stopPrank();
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.UnsupportedAsset.selector);
        assetLock.lockAsset(maxToLock, address(mockUSDC), lockDuration);
    }

    function test_Lock_Asset_Revert_If_Amount_Being_Deposited_Is_Greater_The_Maximum_Capacity()
        external
    {
        uint256 maxToLock = 10_000e18;
        uint256 amountGreaterThanMaxLock = 12_000e18;
        uint128 lockDuration = 400 days;
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.stopPrank();
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.MaxLockCapacityExceeded.selector);
        assetLock.lockAsset(amountGreaterThanMaxLock, address(mockUSDC), lockDuration);
    }

    function test_Lock_Asset_Revert_If_The_Duration_Is_Less_MinimumLockDuration() external {
        uint256 maxToLock = 10_000e18;
        uint128 lockDurationLessThanMinimum = 100 days;
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.stopPrank();
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.InvalidLockDuration.selector);
        assetLock.lockAsset(maxToLock, address(mockUSDC), lockDurationLessThanMinimum);
    }

    function test_Lock_Asset_Revert_If_The_Duration_Is_Greater_Than_The_Maximum_Lock_Duration()
        external
    {
        uint256 maxToLock = 10_000e18;
        uint128 lockDurationGreaterThanTheMaximumDuration = 1500 days;
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.stopPrank();
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.InvalidLockDuration.selector);
        assetLock.lockAsset(
            maxToLock,
            address(mockUSDC),
            lockDurationGreaterThanTheMaximumDuration
        );
    }

    function test_Lock_Asset_Calculate_User_Lock_End_Time_Correctly() external {
        uint256 maxToLock = 10000e6;
        uint256 lockAmount = 100e6;
        uint128 lockDuration1 = 400 days;
        uint128 lockDuration2 = 450 days;
        uint64 lockEndTime1 = uint64(lockDuration1 + block.timestamp);
        uint64 lockEndTime2 = uint64(lockDuration2 + block.timestamp);
        address[] memory assets = new address[](2);
        assets[0] = address(mockUSDC);
        assets[1] = address(rlx);
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(mockUSDC)).approve(address(assetLock), maxToLock);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);

        assetLock.lockAsset(lockAmount, address(mockUSDC), lockDuration1);
        assetLock.lockAsset(lockAmount, address(rlx), lockDuration2);

        UserLock[] memory userlock = assetLock.getUserLocks(users.ade, assets);
        assertEq(userlock[0].lockEndTime, lockEndTime1);
        assertEq(userlock[1].lockEndTime, lockEndTime2);
    }

    function test_Lock_Asset_Token_Is_Transferred_To_AssetLock_Contract() external {
        uint256 maxToLock = 10_000e18;
        uint256 lockAmount = 100e18;
        uint128 lockDuration = 400 days;
        uint256 initialBalanceOfAssetLock = IERC20(address(rlx)).balanceOf(address(assetLock));
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);
        assetLock.lockAsset(lockAmount, address(rlx), lockDuration);
        uint256 totalLocked = assetLock.totalLocked(address(rlx));

        uint256 balanceOfAssetLockAfterLock = IERC20(address(rlx)).balanceOf(address(assetLock));

        assertEq(initialBalanceOfAssetLock + lockAmount, balanceOfAssetLockAfterLock);
        assertEq(totalLocked, balanceOfAssetLockAfterLock);
        assertEq(totalLocked, lockAmount);
    }

    function test_Lock_Asset_Emit_An_Event_After_Asset_Has_Been_Locked() external {
        uint256 maxToLock = 10_000e18;
        uint256 lockAmount = 100e18;
        uint128 lockDuration = 400 days;
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);
        vm.expectEmit(true, true, true, false);
        emit AssetLockContract.AssetLocked(users.ade, address(rlx), lockAmount, 0);
        assetLock.lockAsset(lockAmount, address(rlx), lockDuration);
    }

    function test_Lock_Asset_UnBehalf_Revert_If_The_Lock_Amount_Is_Zero() external {
        uint256 maxToLock = 10_000e18;
        uint256 lockAmount = 100e18;
        uint128 lockDuration = 400 days;
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);
        vm.expectRevert(AssetLockContract.ZeroInput.selector);
        assetLock.lockAssetOnBehalf(users.sola, 0, address(rlx), lockDuration);
    }

    function test_Lock_Asset_UnBehalf_Revert_When_The_Asset_Is_Not_Supported() external {
        uint256 maxToLock = 10_000e18;
        uint128 lockDuration = 400 days;
        assetLock.setAssetInfo(false, maxToLock, address(rlx));
        AssetInfo memory assetInfo = assetLock.getAssetInfo(address(rlx));
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.UnsupportedAsset.selector);
        assetLock.lockAssetOnBehalf(users.sola, maxToLock, address(rlx), lockDuration);
        assertFalse(assetInfo.isSupported);
    }

    function test_Lock_Asset_UnBeHalf_Revert_If_Amount_Being_Deposited_Is_Greater_The_Maximum_Capacity()
        external
    {
        uint256 maxToLock = 10_000e18;
        uint256 amountGreaterThanMaxLock = 12_000e18;
        uint128 lockDuration = 400 days;
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.MaxLockCapacityExceeded.selector);
        assetLock.lockAssetOnBehalf(
            users.sola,
            amountGreaterThanMaxLock,
            address(mockUSDC),
            lockDuration
        );
    }

    function test_Lock_Asset_UnBehalf_Revert_If_The_Duration_Is_Less_MinimumLockDuration()
        external
    {
        uint256 maxToLock = 10_000e18;
        uint128 lockDurationLessThanMinimum = 100 days;
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.startPrank(users.ade);
        vm.expectRevert(AssetLockContract.InvalidLockDuration.selector);
        assetLock.lockAssetOnBehalf(
            users.sola,
            maxToLock,
            address(mockUSDC),
            lockDurationLessThanMinimum
        );
    }

    function test_Lock_Asset_UnBehalf_Calculate_User_Lock_End_Time_Correctly() external {
        uint256 maxToLock = 10_000e6;
        uint256 lockAmount = 100e6;
        uint128 lockDuration1 = 400 days;
        uint128 lockDuration2 = 450 days;
        uint64 lockEndTime1 = uint64(lockDuration1 + block.timestamp);
        uint64 lockEndTime2 = uint64(lockDuration2 + block.timestamp);
        address[] memory assets = new address[](2);
        assets[0] = address(mockUSDC);
        assets[1] = address(rlx);
        assetLock.setAssetInfo(true, maxToLock, address(mockUSDC));
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(mockUSDC)).approve(address(assetLock), maxToLock);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);

        assetLock.lockAssetOnBehalf(users.sola, lockAmount, address(mockUSDC), lockDuration1);
        assetLock.lockAssetOnBehalf(users.sola, lockAmount, address(rlx), lockDuration2);

        UserLock[] memory userlock = assetLock.getUserLocks(users.sola, assets);
        assertEq(userlock[0].lockEndTime, lockEndTime1);
        assertEq(userlock[1].lockEndTime, lockEndTime2);
    }

    function test_Lock_Asset_Token_UnBehalf_Token_Is_Transferred_To_AssetLock_Contract() external {
        uint256 maxToLock = 10_000e18;
        uint256 lockAmount = 100e18;
        uint128 lockDuration = 400 days;
        uint256 initialBalanceOfAssetLock = IERC20(address(rlx)).balanceOf(address(assetLock));
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);
        assetLock.lockAssetOnBehalf(users.sola, lockAmount, address(rlx), lockDuration);
        uint256 totalLocked = assetLock.totalLocked(address(rlx));

        uint256 balanceOfAssetLockAfterLock = IERC20(address(rlx)).balanceOf(address(assetLock));

        assertEq(initialBalanceOfAssetLock + lockAmount, balanceOfAssetLockAfterLock);
        assertEq(totalLocked, balanceOfAssetLockAfterLock);
        assertEq(totalLocked, lockAmount);
    }

    function test_Lock_Asset_UnBehalf_Emit_An_Event_After_Asset_Has_Been_Locked() external {
        uint256 maxToLock = 10_000e18;
        uint256 lockAmount = 100e18;
        uint128 lockDuration = 400 days;
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);
        vm.expectEmit(true, true, true, false);
        emit AssetLockContract.AssetLocked(users.ade, address(rlx), lockAmount, 0);
        assetLock.lockAssetOnBehalf(users.sola, lockAmount, address(rlx), lockDuration);
    }

    modifier userHasCreateALock() {
        uint256 maxToLock = 10_000e18;
        uint256 lockAmount = 100e18;
        uint128 lockDuration = 400 days;
        vm.stopPrank();
        vm.startPrank(users.ade);
        IERC20(address(rlx)).approve(address(assetLock), maxToLock);
        assetLock.lockAsset(lockAmount, address(rlx), lockDuration);
        _;
    }

    function test_Unlock_Asset_Revert_If_The_Asset_Is_Zero() external userHasCreateALock {
        vm.warp(block.timestamp + 401 days);
        vm.expectRevert(AssetLockContract.ZeroInput.selector);
        assetLock.unlockAsset(address(0));
    }

    function test_Unlock_Asset_Revert_If_The_User_Has_Zero_Lock_Amount()
        external
        userHasCreateALock
    {
        vm.warp(block.timestamp + 401 days);
        // First unlock
        assetLock.unlockAsset(address(rlx));
        vm.expectRevert(AssetLockContract.NoActiveLock.selector);
        // Second unlock
        assetLock.unlockAsset(address(rlx));
    }

    function test_Unlock_Asset_Revert_If_EnforceLock_Is_True_And_LockEndTime_Is_Not_Complete_Yet()
        external
        userHasCreateALock
    {
        vm.warp(block.timestamp + 350 days); // lockTime not complete yet
        vm.expectRevert(AssetLockContract.LockNotEnded.selector);
        assetLock.unlockAsset(address(rlx));
    }

    function test_Unlock_Asset_Should_Not_Revert_If_EnforceLock_Is_False_And_LockEndtime_Is_Not_Complete_Yet()
        external
        userHasCreateALock
    {
        vm.startPrank(users.admin);
        assetLock.setEnforceLock(false);
        vm.startPrank(users.ade);
        UserLock memory userlock = assetLock.getUserLock(users.ade, address(rlx));
        vm.warp(block.timestamp + 350 days); // lockTime not complete yet
        vm.expectEmit(true, true, true, false);
        emit AssetLockContract.AssetUnlocked(address(rlx), users.ade, userlock.lockAmount);
        assetLock.unlockAsset(address(rlx));
    }

    function test_Unlock_Asset_User_Lock_Should_Be_Deleted_After_Unlock()
        external
        userHasCreateALock
    {
        vm.warp(block.timestamp + 401 days);
        vm.startPrank(users.ade);
        assetLock.unlockAsset(address(rlx));
        UserLock memory userlock = assetLock.getUserLock(users.ade, address(rlx));
        assertEq(userlock.lockAmount, 0);
        assertEq(userlock.lockEndTime, 0);
        assertEq(userlock.lockStartTime, 0);
    }

    function test_Unlock_Asset_User_Lock_TotalLocked_Should_Be_Deducted_And_Balance_Reduced_From_The_Contract()
        external
        userHasCreateALock
    {
        uint256 balanceOfAssetLockAfterLock = IERC20(address(rlx)).balanceOf(address(assetLock));
        uint256 balanceOfAdeAfterLock = IERC20(address(rlx)).balanceOf(users.ade);
        uint256 balanceOfTotalLockedAfterLock = assetLock.totalLocked(address(rlx));
        vm.warp(block.timestamp + 401 days);
        UserLock memory userlock = assetLock.getUserLock(users.ade, address(rlx));
        uint256 lockAmount = userlock.lockAmount;

        vm.startPrank(users.ade);
        assetLock.unlockAsset(address(rlx));

        uint256 balanceOfAssetLockAfterUnlock = IERC20(address(rlx)).balanceOf(address(assetLock));
        uint256 balanceOfAdeAfterUnlock = IERC20(address(rlx)).balanceOf(users.ade);
        uint256 balanceOfTotalLockedAfterUnlock = assetLock.totalLocked(address(rlx));

        assertEq(balanceOfAssetLockAfterUnlock, 0);
        assertEq(balanceOfTotalLockedAfterUnlock, balanceOfAssetLockAfterUnlock);
        assertEq(balanceOfAdeAfterUnlock, balanceOfAdeAfterLock + lockAmount);
    }

    // function test_Unlock_Asset_May_fail() external {
    //     uint256 maxToLock = 10_000e18;
    //     uint256 lockAmount = 100e18;
    //     uint128 lockDuration1 = 390 days;
    //     vm.stopPrank();
    //     vm.startPrank(users.ade);
    //     IERC20(address(rlx)).approve(address(assetLock), maxToLock);
    //     assetLock.lockAsset(lockAmount, address(rlx), lockDuration1);

    //     // Second lock Attempt
    //     uint128 lockDuration2 = 400 days;

    //     IERC20(address(rlx)).approve(address(assetLock), maxToLock);
    //     assetLock.lockAsset(lockAmount, address(rlx), lockDuration2);

    //     vm.warp(block.timestamp + 390 days);
    //     assetLock.unlockAsset(address(rlx));
    // }
}
