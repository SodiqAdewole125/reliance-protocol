// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {BaseMintRedeem} from "./BaseMintRedeem.sol";

abstract contract BaseRedeemer is BaseMintRedeem {


    error MaxRedeemedPerBlockExceeded();


    event MaxRedeemPerBlockSet(uint256 maxRedeemPerBlock);

    mapping(uint256 redeemBlockNumber => uint256 redeemAmount) public redeemedPerBlock;
    uint256 public maxRedeemPerBlock;
    uint256 public maxRedeemPrice;
    

    function setMaxRedeemPerBlock(
        uint256 _maxRedeemPerBlock
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setMaxRedeemPerBlock(_maxRedeemPerBlock);
    }
    function setRedeemMaxPrice(uint256 _maxRedeemPrice) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setRedeemMaxPrice(_maxRedeemPrice);
    }

    function _setMaxRedeemPerBlock(uint256 _maxRedeemPerBlock) internal {
        maxRedeemPerBlock = _maxRedeemPerBlock;
        emit MaxRedeemPerBlockSet(_maxRedeemPerBlock);
    }

    function _setRedeemMaxPrice(uint256 _maxRedeemPrice) internal {
        maxRedeemPrice = _maxRedeemPrice;
    }

    function _belowMaxRedeemPerBlock(uint256 _redeemAmount) internal {
        if( redeemedPerBlock[_redeemAmount] + _redeemAmount > maxRedeemPerBlock) {
            revert MaxRedeemedPerBlockExceeded();
        }

    }





}
