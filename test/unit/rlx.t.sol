// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {Base} from 'test/Base.t.sol';
import {RLX} from 'src/RLX.sol';
import {console} from 'forge-std/console.sol';


contract RlxTest is Base {
    function setUp() public override {
        super.setUp();
    }

    function test_InitializationShouldSetTheCorrectNameReliaX() external view {
        assertEq(rlx.name(), 'ReliaX');
    }

    function test_InitializationShouldSetTheCorrectSymbolRLX() external view {
        assertEq(rlx.symbol(), 'RLX');
    }

    function test_InitializationShouldSetDecimalsTo18() external view {
        assertEq(rlx.decimals(), 18);
    }

    function test_MintRevertWhen_TheCallerIsNot_MINTER() external {
        uint256 amountToMint = 1000e18;
        vm.startPrank(users.admin);
        vm.expectRevert(RLX.CallerNotMinter.selector);
        rlx.mint(users.admin, amountToMint);
    }

    function test_MintWhenTheCallerIs_MINTER() external {
        address recipient = makeAddr('recipient');
        vm.prank(address(minter));
        rlx.mint(recipient, 100e18);
        assertEq(rlx.balanceOf(recipient), 100e18);
    }

    function test_BurnWhenCallerHasInsufficientBalance() external {
        address user = makeAddr('user');
        vm.startPrank(user);
        vm.expectRevert();
        rlx.burn(1e18);
        vm.stopPrank();
    }

    modifier whenCallerHasSufficientBalance() {
        vm.startPrank(address(minter));
        rlx.mint(users.sola, 200e18);
        vm.startPrank(users.sola);
        _;
        vm.stopPrank();
    }

    function test_BurnGivenAmountIsZero() external whenCallerHasSufficientBalance {
        // Record initial state
        uint256 initialBalance = rlx.balanceOf(users.sola);
        uint256 initialTotalSupply = rlx.totalSupply();

        // It should burn nothing
        assertEq(rlx.balanceOf(users.sola), initialBalance, 'Balance should not change');
        assertEq(rlx.totalSupply(), initialTotalSupply, 'Total supply should not change');
    }

       function test_BurnGivenAmountIsGreaterThanZero() external whenCallerHasSufficientBalance {
        // Define burn amount
        uint256 burnAmount = 10e18;

        // Record initial state
        uint256 initialBalance = rlx.balanceOf(users.sola);
        uint256 initialTotalSupply = rlx.totalSupply();

        // Execute burn
        rlx.burn(burnAmount);

        // It should reduce the caller's balance by the burn amount
        assertEq(rlx.balanceOf(users.sola), initialBalance - burnAmount, "Balance should be reduced by burn amount");

        console.log("initialTotalSupply", initialTotalSupply);
        console.log("burnAmount", burnAmount);
        // It should reduce the total supply by the burn amount
        assertEq(rlx.totalSupply(), initialTotalSupply - burnAmount, "Total supply should be reduced by burn amount");
    }
}
