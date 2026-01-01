// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/Ownable2StepUpgradeable.sol';
import {AccessControlUpgradeable} from 'openzeppelin-contracts-upgradeable/contracts/access/AccessControlUpgradeable.sol';
import {Order, OrderType, MintRedeemMode} from './Structs.sol';
import {BaseRedeemer} from './BaseRedeemer.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';
import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';
import {IRLX} from 'src/interfaces/IRLX.sol';
import {RLX} from "src/RLX.sol";


contract StableRedeemer is BaseRedeemer {
    using SafeERC20 for IERC20;
    error InvalidOrder();
    error OrderExpired();
    error SlippageExceeded();
    error InvalidPrice();

    address public assetReserve;
    

    function initialize(address initialOwner, uint256 _maxRedeemPerBlock, address _controller, address _rlx) public initializer {
        __Ownable_init(initialOwner);
        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        _setMaxRedeemPerBlock(_maxRedeemPerBlock);
        _setRedeemMaxPrice(1.03e18);
        _setController(_controller);
        RLX = IRLX(_rlx);
    }

    function setAssetReserve(address _assetReserve) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setAssetReserve(_assetReserve);
    }

    function redeem(Order memory order) external onlyController returns (uint256) {
        if (order.orderType != OrderType.REDEEM) revert InvalidOrder();
        if (order.expiry < block.timestamp) revert OrderExpired();
        _verifyOrder(order);

        uint256 collateralAmount = quoteRedeem(order.collateralAsset, order.rlxAmount);
        if (collateralAmount < order.collateralAmount) revert SlippageExceeded();
        _belowMaxRedeemPerBlock(order.rlxAmount);
        redeemedPerBlock[block.number] += order.rlxAmount;
        RLX.burn(order.benefactor, order.rlxAmount);

        return collateralAmount;
    }

    function getRedemptionMode(
        address _collateralAsset,
        uint256 _rlxAmount
    ) external view returns (MintRedeemMode) {
        uint256 collateralAmountToRedeem = quoteRedeem(_collateralAsset, _rlxAmount);

        if (IERC20(_collateralAsset).balanceOf(assetReserve) >= collateralAmountToRedeem) {
            return MintRedeemMode.INSTANT;
        }
        
    }

    function isAssetSupported(address _collateralAsset) external view returns (bool) {
        return assetInfo[_collateralAsset].isSupported;
    }

    function quoteRedeem(address _token, uint256 _rlxAmount) public view returns (uint256) {
        uint8 decimals = assetInfo[_token].decimals;
        uint256 unitPrice = assetInfo[_token].oracle.getQuote(10 ** decimals, _token, USD);
        if (unitPrice > maxRedeemPrice) revert InvalidPrice();
        uint256 price = unitPrice > 1e18 ? unitPrice : 1e18;
        uint256 collateralAmount = (_rlxAmount * 10 ** decimals) / price;

        return collateralAmount;
    }

    function _setAssetReserve(address _assetReserve) internal {
        assetReserve = _assetReserve;
    }
}
