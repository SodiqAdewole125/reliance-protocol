// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import 'forge-std/Test.sol';
import {MockUSDC} from 'test/Mocks/MockUSDC.sol';
import {MockOracle} from 'test/Mocks/MockOracle.sol';
import {TransparentUpgradeableProxy} from '@openzeppelin/contracts/proxy/transparent/TransparentUpgradeableProxy.sol';
import {ProxyAdmin} from '@openzeppelin/contracts/proxy//transparent/ProxyAdmin.sol';
import {RLX} from 'src/RLX.sol';
import {sRLX} from 'src/sRLX.sol';
import {AssetReserve} from 'src/AssetReserve.sol';
import {Controller} from 'src/MintRedeem/Controller.sol';
import {Minter} from 'src/MintRedeem/Minter.sol';
import {StableRedeemer} from 'src/MintRedeem/StableRedeemer.sol';
import {YieldDistributor} from 'src/YieldDistributor.sol';
import {AssetLock} from 'src/AssetLock.sol';
import {Silo} from 'src/utils/Silo.sol';

contract Base is Test {
    // Upgradeable Contracts
    RLX internal rlx;
    sRLX internal srlx;
    AssetReserve internal assetReserve;
    Controller internal controller;
    Minter internal minter;
    StableRedeemer internal stableRedeemer;
    YieldDistributor internal yieldDistributor;
    AssetLock internal assetLock;
    Silo internal silo;
    Users internal users;
    uint256 internal maxMintPerBlock = 100_000e18;
    uint256 internal maxRedeemPerBlock = 100_000e18;

    MockUSDC public mockUSDC;
    MockUSDC public MockUSDT;
    MockOracle public mockOracle;
    MockOracle public mockOracleUSDT;

    ProxyAdmin proxyAdmin;
    TransparentUpgradeableProxy rlxProxy;
    TransparentUpgradeableProxy srlxProxy;
    TransparentUpgradeableProxy assetReserveProxy;
    TransparentUpgradeableProxy controllerProxy;
    TransparentUpgradeableProxy minterProxy;
    TransparentUpgradeableProxy stableRedeemerProxy;
    TransparentUpgradeableProxy yieldDistributorProxy;
    TransparentUpgradeableProxy assetLockProxy;
    TransparentUpgradeableProxy siloProxy;

    function setUp() public virtual {
        uint256 starting_ts = 1767225600;
        vm.warp(starting_ts);

        address admin = makeAddr('Admin');

        vm.startPrank(admin);

        mockUSDC = new MockUSDC();
        MockUSDT = new MockUSDC();
        mockOracle = new MockOracle(1e18, 6);
        mockOracleUSDT = new MockOracle(1e18, 6);

        proxyAdmin = new ProxyAdmin(admin);

        // Deploy RLX Contract
        rlx = new RLX();

        rlxProxy = new TransparentUpgradeableProxy(
            address(rlx),
            address(proxyAdmin),
            abi.encodeCall(RLX.initialize, (admin))
        );

        rlx = RLX(address(rlxProxy));

        // Deploy sRLX Contract
        srlx = new sRLX();

        srlxProxy = new TransparentUpgradeableProxy(
            address(srlx),
            address(proxyAdmin),
            abi.encodeCall(sRLX.initialize, (admin, address(rlx)))
        );
        srlx = sRLX(address(srlxProxy));

        // Deploy AssetReserve
        assetReserve = new AssetReserve();

        assetReserveProxy = new TransparentUpgradeableProxy(
            address(assetReserve),
            address(proxyAdmin),
            abi.encodeCall(AssetReserve.initialize, (admin))
        );

        assetReserve = AssetReserve(address(assetReserveProxy));

        // Deploy Controller Contract

        controller = new Controller();

        controllerProxy = new TransparentUpgradeableProxy(
            address(controller),
            address(proxyAdmin),
            abi.encodeCall(Controller.initialize, (admin, address(rlx), address(assetReserve)))
        );

        controller = Controller(address(controllerProxy));

        // Deploy Minter Contract

        minter = new Minter();

        minterProxy = new TransparentUpgradeableProxy(
            address(minter),
            address(proxyAdmin),
            abi.encodeCall(
                Minter.initialize,
                (admin, address(rlx), address(controller), maxMintPerBlock)
            )
        );

        minter = Minter(address(minterProxy));

        // Deploy Stable Redeemer contract

        stableRedeemer = new StableRedeemer();

        stableRedeemerProxy = new TransparentUpgradeableProxy(
            address(stableRedeemer),
            address(proxyAdmin),
            abi.encodeCall(
                StableRedeemer.initialize,
                (admin, maxRedeemPerBlock, address(controller), address(rlx))
            )
        );

        stableRedeemer = StableRedeemer(address(stableRedeemerProxy));

        // Deploy Yield Distributor contract

        yieldDistributor = new YieldDistributor();

        yieldDistributorProxy = new TransparentUpgradeableProxy(
            address(yieldDistributor),
            address(proxyAdmin),
            abi.encodeCall(
                YieldDistributor.initialize,
                (admin, address(controller), address(rlx), address(srlx))
            )
        );

        yieldDistributor = YieldDistributor(address(yieldDistributorProxy));

        // Deploy AssetLock Contract

        assetLock = new AssetLock();

        assetLockProxy = new TransparentUpgradeableProxy(
            address(assetLock),
            address(proxyAdmin),
            abi.encodeCall(AssetLock.initialize, (admin))
        );

        assetLock = AssetLock(address(assetLockProxy));

        // Deploy Silo
        silo = new Silo();

        siloProxy = new TransparentUpgradeableProxy(
            address(silo),
            address(proxyAdmin),
            abi.encodeCall(Silo.initialize, (admin, address(srlx), address(rlx)))
        );

        silo = Silo(address(siloProxy));

        // Initialize AssetReserve
        assetReserve.setController(address(controller));

        //GrantRoles

        // Initialize Minter and Redeemer
        minter.addAsset(address(mockUSDC), address(mockOracle));
        stableRedeemer.addAsset(address(mockUSDC), address(mockOracle));
        minter.addAsset(address(MockUSDT), address(mockOracleUSDT));
        stableRedeemer.addAsset(address(MockUSDT), address(mockOracleUSDT));

        // Initialize the controller
        controller.configureAsset(address(mockUSDC), address(minter), address(stableRedeemer));
        controller.configureAsset(address(MockUSDT), address(minter), address(stableRedeemer));

        // Initialize yield distributor
        controller.setMintWhitelisted(address(yieldDistributor), true);
        yieldDistributor.addYieldToken(address(mockUSDC));
        yieldDistributor.addYieldToken(address(MockUSDT));

        // add assets to asset lock

        assetLock.setAssetInfo(true, 100_000e18, address(rlx));

        // Setting the correct Minter for Rlx
        rlx.setMinter(address(minter));
        rlx.setRedeemer(address(stableRedeemer));


        // Set silo for srlx

        srlx.setSilo(address(silo));

        // Set yield Staking contract

        srlx.setYieldDistributor(address(yieldDistributor));
        
        vm.stopPrank();

        // Setting users for testing
        users = Users({
            admin: createUser('Admin', false),
            ade: createUser('Ade', true),
            sola: createUser('Sola', false)
        });

        assertEq(rlx.balanceOf(users.admin), 0, 'Admin should have zero');
        assertEq(rlx.balanceOf(users.ade), 100_000e18, 'Sola should 100_000e18');

        // Label the base test contracts

        vm.label({account: address(rlx), newLabel: 'RLX'});
        vm.label({account: address(srlx), newLabel: 'sRLX'});
        vm.label({account: address(assetReserve), newLabel: 'assetReserve'});
        vm.label({account: address(controller), newLabel: 'Controller'});
        vm.label({account: address(minter), newLabel: 'Minter'});
        vm.label({account: address(yieldDistributor), newLabel: 'yieldDistributor'});
        vm.label({account: address(stableRedeemer), newLabel: 'StableRedeemer'});
        vm.label({account: address(mockUSDC), newLabel: 'MockUSDC'});
        vm.label({account: address(mockOracle), newLabel: 'MockOracle'});
    }

    function createUser(string memory name, bool dealToken) internal returns (address) {
        address user = makeAddr(name);
        vm.deal({account: user, newBalance: 100 ether});
        if (dealToken) {
            deal({token: address(rlx), to: user, give: 100_000e18, adjust: true});
            deal({token: address(mockUSDC), to: user, give: 100_000e6, adjust: true});
            return user;
        }
        return user;
    }
}

struct Users {
    address admin;
    address ade;
    address sola;
}
