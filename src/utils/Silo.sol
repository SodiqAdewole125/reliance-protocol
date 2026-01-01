// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';

import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';

import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';

contract Silo is OwnableUpgradeable {
    error OnlyStakingVault();

    address public stakingVault;
    IERC20 public RLX;

    using SafeERC20 for IERC20;

    modifier onlyStakingVault() {
        if (msg.sender != address(stakingVault)) revert OnlyStakingVault();
        _;
    }

    function initialize(
        address initialOwner,
        address _stakingVault,
        address _RLX
    ) public initializer {
        __Ownable_init(initialOwner);
        RLX = IERC20(_RLX);
        stakingVault = _stakingVault;
    }

    function withdraw(address to, uint256 amount) external onlyStakingVault {
        RLX.safeTransfer(to, amount);
    }

}
