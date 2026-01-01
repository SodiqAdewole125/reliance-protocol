// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IPriceOracle} from "src/interfaces/IPriceOracle.sol";

contract MockOracle is IPriceOracle {
    uint256 price;
    uint256 decimals;

    constructor(uint256 _price, uint256 _decimals) {
        price = _price;
        decimals = _decimals;
    }

    function setPrice(uint256 _price) external {
        price = _price;
    }

    function name() external pure returns (string memory) {
        return "Mock Oracle";
    }

    function getQuote(uint256 inAmount, address, /*base*/ address /*quote*/ ) external view returns (uint256) {
        return price * inAmount * 10 ** (18 - decimals) / 1e18;
    }

    function getQuotes(uint256 inAmount, address base, address quote) external view returns (uint256, uint256) {
        uint256 quoteAmount = this.getQuote(inAmount, base, quote);
        return (quoteAmount, quoteAmount);
    }
}
