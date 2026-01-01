// SPDX-License-Idenifier:MIT

pragma solidity 0.8.30;

import {Base} from 'test/Base.t.sol';
import {Controller} from 'src/MintRedeem/Controller.sol';
import {PausableUpgradeable} from '@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';
import 'forge-std/console.sol';
import {AssetReserve} from 'src/AssetReserve.sol';

contract ControllerTest is Base {
    function setUp() public override {
        super.setUp();
    }

    function test_Check_If_The_Admin_Has_The_Correct_Role() external {
        vm.prank(users.admin);
        assertTrue(controller.hasRole(controller.DEFAULT_ADMIN_ROLE(), users.admin));
    }

    function test_Check_If_The_RLXToken_Address_Is_Properly_Set() external {
        vm.prank(users.admin);
        assertEq(address(controller.rlxToken()), address(rlx));
    }

    function test_Configure_RLX_Token_Cannot_Be_Configured() external {
        vm.prank(users.admin);
        vm.expectRevert(Controller.RLXTokenNotSupported.selector);
        controller.configureAsset(address(rlx), address(minter), address(stableRedeemer));
    }

    function test_Configure_Asset_Revert_If_The_Minter_Address_Is_Zero() external {
        vm.prank(users.admin);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.configureAsset(address(mockUSDC), address(0), address(stableRedeemer));
    }

    function test_Configure_Asset_Revert_If_The_Redeemer_Address_Is_Zero() external {
        vm.prank(users.admin);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.configureAsset(address(mockUSDC), address(minter), address(0));
    }

    function test_Configure_Asset_Revert_If_The_Asset_Is_Not_Supported() external {
        vm.startPrank(users.admin);
        uint256 maxToLock = 10_000e18;
        minter.removeAsset(address(mockUSDC));
        stableRedeemer.removeAsset(address(mockUSDC));
        vm.expectRevert(Controller.AssetNotSupported.selector);
        controller.configureAsset(address(mockUSDC), address(minter), address(stableRedeemer));
    }

    function test_Configure_Asset_Revert_If_The_Owner_Is_Not_The_One_Calling_It() external {
        vm.startPrank(users.ade);
        vm.expectRevert();
        controller.configureAsset(address(mockUSDC), address(minter), address(stableRedeemer));
    }

    function test_Set_Asset_Reserve_Very_Correctly() external {
        assertEq(controller.assetReserve(), address(assetReserve));
    }

    function test_Set_Asset_Reserve_Non_Owner_Cannot_Change_AssetReserve() external {
        vm.startPrank(users.ade);
        vm.expectRevert();
        controller.setAssetReserve(address(assetReserve));
    }

    function test_SetMintWhitelistEnforcementRevertWhen_TheCallerIsNotTheAdmin() external {
        vm.prank(users.ade);
        vm.expectRevert();
        controller.setMintWhitelistEnforcement(false);
    }

    function test_SetRedeemWhitelistEnforcementRevertWhen_TheCallerIsNotTheAdmin() external {
        vm.prank(users.ade);
        vm.expectRevert();
        controller.setRedeemWhitelistEnforcement(false);
    }

    function test_Mint_UserCannotIfTheContractIsOnPause() external {
        uint256 collateralAmount = 200e18;
        vm.startPrank(users.admin);
        controller.pause();
        vm.startPrank(users.ade);
        vm.expectRevert(PausableUpgradeable.EnforcedPause.selector);
        controller.mint(users.ade, address(mockUSDC), collateralAmount, 1000e18, '');
    }

    function test_enforceWhitelistMint_UserCannotCallIfItIsEnforced() external {
        uint256 collateralAmount = 200e18;
        vm.startPrank(users.admin);
        controller.setMintWhitelistEnforcement(true);
        vm.startPrank(users.ade);
        vm.expectRevert(Controller.OperationNotAllowed.selector);
        controller.mint(users.ade, address(mockUSDC), collateralAmount, 1000e18, '');
    }

    function test_enforceWhitelistMint_UserCanCallIfItIsNotEnforcedAndBeingWhitelisted() external {
        uint256 collateralAmount = 1000e6;
        uint256 minRlxAmount = 900e18;

        vm.startPrank(users.admin);
        controller.setMintWhitelistEnforcement(false); // Not enforced
        controller.setMintWhitelisted(users.ade, true); // The Whitelist is true right now.
        vm.stopPrank();

        vm.startPrank(users.ade);
        IERC20(address(mockUSDC)).approve(address(controller), collateralAmount);
        controller.mint(users.ade, address(mockUSDC), collateralAmount, minRlxAmount, '');
    }

    function test_Mint_Revert_If_Asset_Amount_Beneficiary_Are_Zero() external {
        uint256 collateralAmount = 1000e6;
        uint256 minRlxAmount = 900e18;

        vm.prank(users.ade);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.mint(address(0), address(mockUSDC), collateralAmount, minRlxAmount, '');

        vm.prank(users.ade);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.mint(users.ade, address(0), collateralAmount, minRlxAmount, '');

        vm.prank(users.ade);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.mint(users.ade, address(mockUSDC), 0, minRlxAmount, '');
    }

    function test_Mint_Collateral_Asset_Transferred_To_The_Asset_Reserve_And_User_Got_Rlx_Token()
        external
    {
        vm.startPrank(users.ade);

        uint256 initialUSDCBalanceOfAde = IERC20(address(mockUSDC)).balanceOf(users.ade);
        uint256 initialRlxBalanceOfAde = IERC20(address(rlx)).balanceOf(users.ade);

        uint256 initialBalanceOfAssetReserve = IERC20(address(mockUSDC)).balanceOf(
            address(assetReserve)
        );

        uint256 collateralAmount = 1000e6;
        uint256 minRlxAmount = 900e18;

        IERC20(address(mockUSDC)).approve(address(controller), collateralAmount);

        controller.mint(users.ade, address(mockUSDC), collateralAmount, minRlxAmount, '');

        uint256 afterMintUSDCBalanceOfAde = IERC20(address(mockUSDC)).balanceOf(users.ade);
        uint256 afterMintRlxBalanceOfAde = IERC20(address(rlx)).balanceOf(users.ade);

        uint256 afterMintBalanceOfAssetReserve = IERC20(address(mockUSDC)).balanceOf(
            address(assetReserve)
        );

        assertEq(initialUSDCBalanceOfAde - collateralAmount, afterMintUSDCBalanceOfAde);
        assertEq(initialBalanceOfAssetReserve + collateralAmount, afterMintBalanceOfAssetReserve);
        assertEq(
            initialRlxBalanceOfAde + minter.mintedPerBlock(block.number),
            afterMintRlxBalanceOfAde
        );
    }

    function test_Redeem_UserCannotCallIfTheContractIsOnPause() external {
        uint256 mintCollateralAmount = 1000e6;
        uint256 mintMinRlxAmount = 900e18;

        uint256 redeemMinCollateralAmount = 1000e6;
        uint256 redeemRlxAmount = 900e18;

        vm.startPrank(users.ade);
        // User minted
        IERC20(address(mockUSDC)).approve(address(controller), mintCollateralAmount);
        controller.mint(users.ade, address(mockUSDC), mintCollateralAmount, mintMinRlxAmount, '');

        vm.startPrank(users.admin);
        controller.pause();
        vm.stopPrank();

        vm.startPrank(users.ade);

        // User calls  the Redeem button and reverted with the error EnforcedPause
        vm.expectRevert(PausableUpgradeable.EnforcedPause.selector);

        controller.redeem(
            users.ade,
            address(mockUSDC),
            redeemRlxAmount,
            redeemMinCollateralAmount,
            ''
        );

        vm.stopPrank();
    }

    function test_enforceWhitelistRedeem_UserCannotCallIfItIsEnforced() external {
        uint256 mintCollateralAmount = 1000e6;
        uint256 mintMinRlxAmount = 900e18;

        uint256 redeemMinCollateralAmount = 1000e6;
        uint256 redeemRlxAmount = 900e18;

        vm.startPrank(users.admin);
        controller.setRedeemWhitelistEnforcement(true);

        vm.startPrank(users.ade);
        IERC20(address(mockUSDC)).approve(address(controller), mintCollateralAmount);
        controller.mint(users.ade, address(mockUSDC), mintCollateralAmount, mintMinRlxAmount, '');

        // ade tries to redeem later after three days

        vm.warp(block.timestamp + 3 days);

        vm.expectRevert(Controller.OperationNotAllowed.selector);

        controller.redeem(
            users.ade,
            address(mockUSDC),
            redeemRlxAmount,
            redeemMinCollateralAmount,
            ''
        );
    }

    function test_Redeem_enforceWhitelistRedeem_UserCanCallIfItIsNotEnforcedAndBeingWhitelisted()
        external
    {
        uint256 mintCollateralAmount = 1000e6;
        uint256 mintMinRlxAmount = 900e18;

        uint256 redeemMinCollateralAmount = 900e6;
        uint256 redeemRlxAmount = 1000e18;

        deal(address(mockUSDC), address(assetReserve), redeemMinCollateralAmount * 2);
        deal(address(rlx), users.ade, redeemMinCollateralAmount * 2);

        vm.startPrank(users.admin);
        controller.setRedeemWhitelistEnforcement(false); // Not enforced
        controller.setRedeemWhitelisted(users.ade, true); // The Whitelist is true right now.
        vm.stopPrank();

        vm.startPrank(users.ade);
        IERC20(address(mockUSDC)).approve(address(controller), mintCollateralAmount);
        controller.mint(users.ade, address(mockUSDC), mintCollateralAmount, mintMinRlxAmount, '');

        vm.expectEmit(true, true, true, false);

        emit Controller.Redeem(
            users.ade,
            users.ade,
            address(mockUSDC),
            redeemMinCollateralAmount,
            redeemRlxAmount
        );

        controller.redeem(
            users.ade,
            address(mockUSDC),
            redeemRlxAmount,
            redeemMinCollateralAmount,
            ''
        );

        assertGt(
            IERC20(address(mockUSDC)).balanceOf(address(assetReserve)),
            stableRedeemer.quoteRedeem(address(mockUSDC), redeemRlxAmount)
        );
    }

    function test_Redeem_Revert_If_CollateralAssetIsZero_If_RlxAmountIsZero_If_BeneficiaryAddressIsZero()
        external
    {
        uint256 rlxAmount = 1000e18;
        uint256 minCollateralAmount = 1000e6;

        vm.startPrank(users.ade);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.redeem(users.ade, address(0), rlxAmount, minCollateralAmount, '');
        vm.stopPrank();

        vm.startPrank(users.ade);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.redeem(users.ade, address(mockUSDC), 0, minCollateralAmount, '');
        vm.stopPrank();

        vm.startPrank(users.ade);
        vm.expectRevert(Controller.ZeroInputNotAllowed.selector);
        controller.redeem(address(0), address(mockUSDC), rlxAmount, minCollateralAmount, '');
        vm.stopPrank();
    }

  
}
