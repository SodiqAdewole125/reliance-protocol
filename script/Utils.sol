// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from 'forge-std/Test.sol';

struct DeploymentArgs {
    address usdc;
    address usdt;
    address usdcOracle;
    address usdtOracle;
}

struct DeploymentAddress {
    address rlx;
    address sRlx;
    address assetReserve;
    address minter;
    address stableRedeemer;
    address controller;
    address yieldDistributor;
    address assetLock;
}

abstract contract Utils is Test {
    DeploymentAddress public deploymentAddress;

    DeploymentArgs public deploymentArgs;

    constructor() {
        deploymentArgs.usdc = 0x036CbD53842c5426634e7929541eC2318f3dCF7e; // correct
        deploymentArgs.usdt = 0x323e78f944A9a1FcF3a10efcC5319DBb0bB6e673; // correct
    }
}
