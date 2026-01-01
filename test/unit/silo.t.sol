// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;
import {Base} from 'test/Base.t.sol';
import {Silo} from 'src/utils/Silo.sol';

contract SiloTest is Base {
    function setUp() public override {
        super.setUp();
    }

    function test_initialize_SetTheParameterCorrectly() external view {
        assertEq(silo.owner(), users.admin);
        assertEq(silo.stakingVault(), address(srlx));
    }

    function test_withdraw_Revert_IfTheCallerIsNotTheStakingVault() external {
        uint256 amount = 10e18;
        vm.prank(users.ade);
        vm.expectRevert(Silo.OnlyStakingVault.selector);
        silo.withdraw(users.sola, amount);
    }

    function test_withdraw_StakingVaultCan_Successfully_Make_Transfer() external {
        deal({token: address(rlx), to: address(silo), give: 100e18, adjust: true});
        uint256 amount = 10e18;
        vm.prank(address(srlx));

        silo.withdraw(users.sola, amount);
    }
}
