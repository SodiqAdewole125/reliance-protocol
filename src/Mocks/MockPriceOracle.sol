// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {IPriceOracle} from "src/interfaces/IPriceOracle.sol";

contract MockPriceOracle is IPriceOracle {
    string public override name = "Mock Fixed Price Oracle";

    // Hardcoded: 1 USDC = 1 USD (with proper decimal handling)
    function getQuote(uint256 inAmount, address base, address quote)
        external
        pure
        override
        returns (uint256 outAmount)
    {
        // Assume base is USDC (6 decimals), quote is USD (or internal 18-decimal unit)
        // Adjust based on your protocol's quote token decimals
        // Common case: protocol uses 18-decimal internal pricing
        outAmount = inAmount * 1e12; // 6 → 18 decimals: multiply by 10^12
        // If quote is also 6 decimals, return inAmount directly
    }

    function getQuotes(uint256 inAmount, address base, address quote)
        external
        pure
        override
        returns (uint256 bidOutAmount, uint256 askOutAmount)
    {
        uint256 outAmount = inAmount * 1e12;
        bidOutAmount = outAmount;
        askOutAmount = outAmount; // No spread for testing
    }
}