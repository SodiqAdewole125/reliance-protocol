// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {BaseMinter} from './BaseMinter.sol';
import {Order, OrderType, MintRedeemMode} from 'src/MintRedeem/Structs.sol';
import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import {IRLX} from 'src/interfaces/IRLX.sol';

import {IMinter} from 'src/interfaces/IMinter.sol';

contract Minter is BaseMinter, IMinter {
    error InvalidOrder();
    error OrderHasExpired();
    error SlippageExceeded();
    error InvalidPrice();

    function initialize(
        address initialOwner,
        address _RLX,
        address _controller,
        uint256 _maxMintPerBlock
    ) public initializer {
        __Ownable_init(initialOwner);
        _setController(_controller);
        _setMaxMintPerBlock(_maxMintPerBlock);
        _setMinPrice(0.97e18);

        RLX = IRLX(_RLX);
    }

    function mint(Order memory order) external onlyController returns (uint256) {
        if (order.orderType != OrderType.MINT) revert InvalidOrder();
        if (order.expiry < block.timestamp) revert OrderHasExpired();
        _verifyOrder(order);
        uint256 amountToMint = quoteDeposit(order.collateralAsset, order.collateralAmount);
        if (amountToMint < order.rlxAmount) revert SlippageExceeded();
        _belowMaxMintPerBlock(amountToMint);
        mintedPerBlock[block.number] += amountToMint;
        RLX.mint(order.beneficiary, amountToMint);

        return amountToMint;
    }

    function quoteDeposit(address _token, uint256 _amount) public view returns (uint256) {
        uint8 decimals = assetInfo[_token].decimals;
        uint256 unitPrice = assetInfo[_token].oracle.getQuote(10 ** decimals, _token, USD);
        if (unitPrice < minPrice) revert InvalidPrice();
        uint256 price = unitPrice < 1e18 ? unitPrice : 1e18;
        uint256 normalizedAmount = _amount * (10 ** (18 - decimals));
        uint256 oracleQuote = (price * normalizedAmount) / 1e18;

        return oracleQuote;
    }

    function getMintMode(
        address /*asset*/,
        uint256 /*amount*/
    ) external pure returns (MintRedeemMode) {
        return MintRedeemMode.INSTANT;
    }

    function isAssetSupported(address _collateralAsset) external view returns (bool) {
        return assetInfo[_collateralAsset].isSupported;
    }
}
