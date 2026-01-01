// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {Base} from 'test/Base.t.sol';

import {YieldDistributor, YieldToken} from 'src/YieldDistributor.sol';

contract YieldDistributorTest is Base {
    function setUp() public override {
        super.setUp();
    }

    function test_Initialize_Set_Parameters_Correctly() external {
        assertEq(yieldDistributor.owner(), users.admin);
        assertEq(address(yieldDistributor.controller()), address(controller));
        assertEq(address(yieldDistributor.rlx()), address(rlx));
        assertEq(address(yieldDistributor.sRlx()), address(srlx));
    }

    function test_recoverERC20_Revert_IfTheCallerIsNotTheOwner() external {
        deal({token: address(mockUSDC), to: address(yieldDistributor), give: 100e18, adjust: true});

        uint256 amount = 10e18;
        vm.prank(users.ade);
        vm.expectRevert();
        yieldDistributor.recoverERC20(address(mockUSDC), amount);
    }

    function test_recoverERC20_TransferredTheTokenTheAdminSuccessfully() external {
        uint256 balanceOfAdminBefore = mockUSDC.balanceOf(users.admin);

        deal({token: address(mockUSDC), to: address(yieldDistributor), give: 10e18, adjust: true});

        uint256 amount = 10e18;
        vm.startPrank(users.admin);
        mockUSDC.approve(address(yieldDistributor), amount);
        yieldDistributor.recoverERC20(address(mockUSDC), amount);

        assertEq(balanceOfAdminBefore + amount, mockUSDC.balanceOf(users.admin));
    }

    function test_addYieldToken_Revert_If_CalledNotTheOwner() external {
        vm.startPrank(users.ade);
        vm.expectRevert();
        yieldDistributor.addYieldToken(address(mockUSDC));
        vm.expectRevert();
        yieldDistributor.addYieldToken(address(mockUSDC));
    }

    function test_Remove_And_Add_YieldToken_Working_Successfully() external {
        vm.startPrank(users.admin);
        yieldDistributor.removeYieldToken(address(mockUSDC));
        YieldToken[] memory yieldTokens = yieldDistributor.getYieldTokens();
        assertEq(yieldTokens[0].token, address(mockUSDC));
        assertEq(yieldTokens[0].isActive, false);
        vm.stopPrank();

        // Adding the tokens back
        vm.prank(users.admin);
        yieldDistributor.addYieldToken(address(mockUSDC));
        YieldToken[] memory newYieldTokens = yieldDistributor.getYieldTokens();
        assertEq(newYieldTokens[0].token, address(mockUSDC));
        assertEq(newYieldTokens[0].isActive, true);
        vm.stopPrank();
    }

    function test_convertYieldToRLX_Revert_IfTheSlippageIsGreaterThanTheMaxSlippage() external {
        vm.startPrank(users.admin);
        vm.expectRevert(YieldDistributor.InvalidSlippage.selector);
        yieldDistributor.convertYieldToRLX(6e18);
        vm.stopPrank();
    }

    function test_convertYieldToken_TokensConvertToRLXSuccessfully() external {
        // Give some Yield tokens to yieldDistributor and then convert
        deal({token: address(mockUSDC), to: address(yieldDistributor), give: 10e6, adjust: true});
        deal({token: address(MockUSDT), to: address(yieldDistributor), give: 10e6, adjust: true});

        uint256 expectedRlxMint = 20e18;

        uint256 rlxBalanceOfYieldDistributorBefore = rlx.balanceOf(address(yieldDistributor));
        uint256 mockUSDCBalanceOfAssetReserveBefore = mockUSDC.balanceOf(address(assetReserve));
        uint256 mockUSDTBalanceOfAssetReserveBefore = MockUSDT.balanceOf(address(assetReserve));

        vm.startPrank(users.admin);
        yieldDistributor.convertYieldToRLX(5e18);
        vm.stopPrank();

        uint256 rlxBalanceOfYieldDistributorAfter = rlx.balanceOf(address(yieldDistributor));

        // Verify that yieldDistributor got minted the rlx

        assertEq(
            rlxBalanceOfYieldDistributorBefore + expectedRlxMint,
            rlxBalanceOfYieldDistributorAfter
        );

        // assert that assetreserve yieldTokens is sent to the address of the asset Reserve

        assertEq(
            mockUSDCBalanceOfAssetReserveBefore + 10e6,
            mockUSDC.balanceOf(address(assetReserve))
        );
        assertEq(
            mockUSDTBalanceOfAssetReserveBefore + 10e6,
            MockUSDT.balanceOf(address(assetReserve))
        );
    }

    function test_distributeYield_RevertIfCalledWithZeroAmountAndAlsoWorkSuccessfully() external {
        deal({token: address(rlx), to: address(yieldDistributor), give: 100e18, adjust: true});
        uint256 amount = 100e18;

        // Revert if Zero amount
        vm.startPrank(users.admin);
        vm.expectRevert(YieldDistributor.ZeroInput.selector);
        yieldDistributor.distributeYield(0);
        vm.stopPrank();

        //

        vm.startPrank(users.admin);
        uint256 balanceOfVaultBeforeDistribution = rlx.balanceOf(address(srlx));
        yieldDistributor.distributeYield(amount);
        vm.stopPrank();

        assertEq(balanceOfVaultBeforeDistribution + amount, rlx.balanceOf(address(srlx)));
    }

    function test_PreviewAssetToRLX_ReturnTotalYield() external {
        deal({token: address(mockUSDC), to: address(yieldDistributor), give: 100e6, adjust: true});
        deal({token: address(MockUSDT), to: address(yieldDistributor), give: 100e6, adjust: true});
        uint256 totalYield = yieldDistributor.previewAssetToRlx();

        assertEq(totalYield, 200e18);
    }
}
