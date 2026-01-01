// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;
import {Base} from 'test/Base.t.sol';
import {AssetReserve} from 'src/AssetReserve.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';

contract AssetReserveTest is Base {
    function setUp() public override {
        super.setUp();
        vm.startPrank(users.admin);
        mockUSDC.mint(address(assetReserve), 10_000e18);
        vm.stopPrank();
    }

    function test_Check_If_Admin_Has_The_Correct_Role() external {
        vm.prank(users.admin);
        assertTrue(assetReserve.hasRole(assetReserve.DEFAULT_ADMIN_ROLE(), users.admin));
    }

    function test_Check_If_Controller_Address_Is_Properly_Set() external {
        vm.prank(users.admin);
        assertEq(assetReserve.controller(), address(controller));
    }

    function test_Set_Custodian_Truly_Set_To_True_And_False() external {
        vm.startPrank(users.admin);
        assetReserve.setCustodian(users.sola, true);
        assetReserve.setCustodian(users.ade, false);
        assertTrue(assetReserve.isCustodian(users.sola));
        assertFalse(assetReserve.isCustodian(users.ade));
    }

    function test_Transfer_To_Custodian_Fail_If_It_Is_Not_The_Custodian() external {
        uint256 amount = 1000e18;
        vm.startPrank(users.admin);
        assetReserve.setCustodian(users.sola, false);
        vm.expectRevert(AssetReserve.NotCustodian.selector);
        assetReserve.transferToCustodian(users.sola, address(mockUSDC), amount);
    }

    function test_Transfer_To_Custodian_Successfully_And_Emit_Event() external {
        uint256 amount = 1000e18;
        uint256 balanceOfCustodianBeforeTransfer = IERC20(address(mockUSDC)).balanceOf(users.sola);
        vm.startPrank(users.admin);
        assetReserve.setCustodian(users.sola, true);
        vm.expectEmit();
        emit AssetReserve.TranferToCustodian(users.sola, address(mockUSDC), amount);
        assetReserve.transferToCustodian(users.sola, address(mockUSDC), amount);
        uint256 balanceOfCustodianAfterTransfer = IERC20(address(mockUSDC)).balanceOf(users.sola);
        assertEq(balanceOfCustodianAfterTransfer - amount, balanceOfCustodianBeforeTransfer);
    }

    function test_Process_Redemption_Revert_The_Caller_Is_Not_The_Controller() external {
        uint256 amount = 1000e18;
        vm.startPrank(users.admin); // Owner should not be able to call the contract
        vm.expectRevert(AssetReserve.CallerNotController.selector);
        assetReserve.processRedemption(users.sola, address(mockUSDC), amount);
    }

    function test_Process_Redemption_Successfully_Transferred_To_Recipient_By_The_Caller()
        external
    {
        uint256 amount = 1000e18;
        uint256 balanceOfRecipientBeforeTransfer = IERC20(address(mockUSDC)).balanceOf(users.sola);
        vm.startPrank(address(controller));
        vm.expectEmit();
        emit AssetReserve.RedemptionProcessed(users.sola, amount);
        assetReserve.processRedemption(users.sola, address(mockUSDC), amount);
        uint256 balanceOfRecipientAfterTransfer = IERC20(address(mockUSDC)).balanceOf(users.sola);
        assertEq(balanceOfRecipientAfterTransfer - amount, balanceOfRecipientBeforeTransfer);
    }
}
