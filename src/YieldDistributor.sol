// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';
import 'openzeppelin-contracts/contracts/token/ERC20/IERC20.sol';
import {Controller} from 'src/MintRedeem/Controller.sol';
import {RLX} from 'src/RLX.sol';
import {sRLX} from 'src/sRLX.sol';

struct YieldToken {
    address token;
    bool isActive;
}

contract YieldDistributor is OwnableUpgradeable {
    error DuplicateYieldtoken();
    error InvalidSlippage();
    error ZeroInput();

    event TokenRecovered(address indexed token, uint256 amount);
    event RewardsDistributed(uint256 rlxAmount);
    using SafeERC20 for IERC20;

    YieldToken[] public yieldTokens;

    uint256 public constant MAX_SLIPPAGE = 5e18;

    Controller public controller;
    RLX public rlx;
    sRLX public sRlx;

    function initialize(
        address initialOwner,
        address controllerProxy,
        address rlxTokenProxy,
        address sRlxTokenProxy
    ) external initializer {
        __Ownable_init(initialOwner);
        controller = Controller(controllerProxy);
        rlx = RLX(rlxTokenProxy);
        sRlx = sRLX(sRlxTokenProxy);
    }

    function recoverERC20(address _token, uint256 _amount) external onlyOwner {
        IERC20(_token).safeTransfer(msg.sender, _amount);
        emit TokenRecovered(_token, _amount);
    }

    function addYieldToken(address _yieldToken) external onlyOwner {
        for (uint256 i = 0; i < yieldTokens.length; i++) {
            if (yieldTokens[i].token == _yieldToken) {
                if (yieldTokens[i].isActive) {
                    revert DuplicateYieldtoken();
                } else {
                    yieldTokens[i].isActive = true;
                    return;
                }
            }
        }
        yieldTokens.push(YieldToken({token: _yieldToken, isActive: true}));
    }

    function removeYieldToken(address _yieldToken) external onlyOwner {
        for (uint256 i = 0; i < yieldTokens.length; i++) {
            if (yieldTokens[i].token == _yieldToken) {
                yieldTokens[i].isActive = false;
                break;
            }
        }
    }

    function convertYieldToRLX(uint256 _slippage) external onlyOwner {
        if (_slippage > MAX_SLIPPAGE) revert InvalidSlippage();
        for (uint256 i = 0; i < yieldTokens.length; i++) {
            uint256 collateralAmount = IERC20(yieldTokens[i].token).balanceOf(address(this));
            if (yieldTokens[i].isActive && collateralAmount > 0) {
                uint256 rlxAmount = controller.quoteDeposit(yieldTokens[i].token, collateralAmount);

                IERC20(yieldTokens[i].token).forceApprove(address(controller), collateralAmount);

                //MINT RLX
                controller.mint(
                    address(this),
                    yieldTokens[i].token,
                    collateralAmount, 
                    (rlxAmount * (100e18 - _slippage)) / 100e18,
                    ''
                );
            }
        }
    }

    function distributeYield(uint256 _rlxAmount) external onlyOwner {
        if (_rlxAmount == 0) revert ZeroInput();
        rlx.approve(address(sRlx), _rlxAmount);
        sRlx.transferInRewards(_rlxAmount);
        emit RewardsDistributed(_rlxAmount);
    }

    function previewAssetToRlx() public view returns (uint256) {
        uint256 totalYield = 0;
        for (uint256 i = 0; i < yieldTokens.length; i++) {
            uint256 collateralAmount = IERC20(yieldTokens[i].token).balanceOf(address(this));
            if (yieldTokens[i].isActive && collateralAmount > 0) {
                totalYield += controller.quoteDeposit(yieldTokens[i].token, collateralAmount);
            }
        }
        return totalYield;
    }

    function getYieldTokens() external view returns (YieldToken[] memory) {
        return yieldTokens;
    }
}
