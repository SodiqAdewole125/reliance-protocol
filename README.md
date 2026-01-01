# Reliance Protocol

**Reliance Protocol** is a decentralized stablecoin minting and yield-bearing vault system on Base. Users can mint RLX by collateralizing USDC and stake RLX to earn yield via sRLX shares. 

[![License](https://img.shields.io/badge/License-GPL%202.0%20or%20later-blue.svg)](https://opensource.org/licenses/GPL-2.0)
[![Foundry](https://img.shields.io/badge/Foundry-0.2.0-brightgreen)](https://github.com/foundry-rs/foundry)
[![Base Sepolia Deployment](https://img.shields.io/badge/Base%20Sepolia-Deployed-success)](https://sepolia.basescan.org/address/0x820f54e0C8e94b2C3936F8bE5d09FA6249724A12)
[![Base Sepolia Deployment](https://img.shields.io/badge/Base%20Sepolia-Deployed-success)](https://sepolia.basescan.org/address/0x80704EdC85F676Bc558018c5ca428bD091975250) 


## Overview

- **RLX**: Over-collateralized stable token minted against USDC
- **sRLX**: Yield-bearing vault shares (ERC4626-compliant)
- **Transparent Upgradeable Proxies**: All core contracts are upgradeable
- **Oracle**: USDC priced via Chainlink (or mock on testnet)

## Features

- Mint RLX with USDC collateral
- Redeem RLX for USDC
- Deposit RLX → Receive sRLX (auto-compounding yield)
- Withdraw sRLX → Receive RLX + accrued yield
- Lock and Unlock Assets for some certain periods
- Governance-ready (upgradeable via ProxyAdmin)

## Contracts

| Contract           | Address (Base Sepolia)                          | Verified |
|--------------------|--------------------------------------------------|----------|
| RLX Token          | `0x6893Da1c75Dc652b3C15b7e3a9114b302C249e4d` | ✅       |
| sRLX Vault (Proxy)  | `0x820f54e0C8e94b2C3936F8bE5d09FA6249724A12` | ✅       |
| Controller (Proxy) | `0x80704EdC85F676Bc558018c5ca428bD091975250` | ✅       |
| Minter             | `0xa2173d84971E942E7101Bee9d5D1d98a19c25f06` | ✅       |
| USDC (Circle Test) | `0x036CbD53842c5426634e7929541ec2318f3dCF7e` | ✅       |

Full list in [`deployments/base-sepolia.json`](./deployments/base-sepolia.json)

## Quick Start

### Prerequisites
- Foundry (`curl -L https://foundry.paradigm.xyz | bash`)

### Install & Compile
```bash
forge install
forge build

source .env
forge script script/DeployTestnet.s.sol \
  --rpc-url $BASE_SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast \
  --verify
  ```

  ### Test Locally
```bash
anvil  # Terminal 1
forge script script/DeployTestnet.s.sol --rpc-url http://localhost:8545  # Terminal 2
```

### Frontend(Coming Soon)
A React + Wagmi dApp is under development at /frontend

### Links
Block Explorer: https://sepolia.basescan.org
Faucets: Alchemy, QuickNode, Circle CCTP
