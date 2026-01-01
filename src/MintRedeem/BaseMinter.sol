// SPDX-License-Identifier: MIT

import {BaseMintRedeem} from "./BaseMintRedeem.sol";

pragma solidity 0.8.30;


abstract contract BaseMinter is BaseMintRedeem {


    error MaxMintPerBlockExceeded();

    event MaxMintPerBlockSet(uint256 maxMintPerBlock);

    mapping(uint256 blockNumber => uint256 amount) public mintedPerBlock;


    uint256 public maxMintPerBlock;

    uint256 public minPrice;

    function setMaxMintPerBlock(uint256 _maxMintPerBlock) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setMaxMintPerBlock(_maxMintPerBlock);
    }


    function setMinPrice(uint256 _minPrice) external onlyRole(DEFAULT_ADMIN_ROLE) {
    _setMinPrice(_minPrice);
    }

    function _setMaxMintPerBlock(uint256 _maxMintPerBlock) internal {
        maxMintPerBlock = _maxMintPerBlock;
        emit MaxMintPerBlockSet(_maxMintPerBlock);
    }

    function _setMinPrice(uint256 _minPrice) internal {
        minPrice = _minPrice;
    }

    function _belowMaxMintPerBlock(uint256 mintAmount) internal view {
         if(mintedPerBlock[block.number] + mintAmount > maxMintPerBlock) {
            revert MaxMintPerBlockExceeded();
         }

    }
 




}
