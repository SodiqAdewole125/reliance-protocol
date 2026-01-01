// SPDX-License_Identifier: MIT

pragma solidity 0.8.30;

import {Script} from 'forge-std/Script.sol';
import {console2} from 'forge-std/Script.sol';
import {RLX} from 'src/RLX.sol';
import {sRLX} from 'src/sRLX.sol';
import {AssetReserve} from 'src/AssetReserve.sol';
import {Controller} from 'src/MintRedeem/Controller.sol';
import {Minter} from 'src/MintRedeem/Minter.sol';
import {StableRedeemer} from 'src/MintRedeem/StableRedeemer.sol';
import {YieldDistributor} from 'src/YieldDistributor.sol';
import {AssetLock} from 'src/AssetLock.sol';
import {Silo} from 'src/utils/Silo.sol';
import {Upgrades} from 'openzeppelin-foundry-upgrades/Upgrades.sol';
import {Options, DefenderOptions} from 'openzeppelin-foundry-upgrades/Options.sol';
import {Utils} from 'script/Utils.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';
import {MockPriceOracle} from 'src/Mocks/MockPriceOracle.sol';

contract DeployTestnet is Script, Utils {
    uint256 public maxMintPerBlock = 1_000_000e18;
    uint256 public maxRedeemPerBlock = 1_000_000e18;

    // function setUp() public {}

    function run() public {
        uint256 deployerPrivateKey = vm.envUint('PRIVATE_KEY');
        address deployer = vm.addr(deployerPrivateKey);

        console2.log('The address of the deployer is', deployer);

        console2.log('---------------------------------------------------------');

        require(block.chainid == 84532, 'OnlyBaseSepolia');

        deploySomeContracts(deployer);
        deployOtherContracts(deployer);
        deploySilo(deployer);
        initializeContracts();
        mintAndKillShares(deployer);
        assertions();
        saveDeployment();
    }

    function deploySomeContracts(address deployer) public {
        vm.startBroadcast(vm.envUint('PRIVATE_KEY'));

        console2.log('The ChainID is:', block.chainid);

        // Deploy RLX

        Options memory opts;
        opts.unsafeSkipAllChecks = true;

        address rlxProxy = Upgrades.deployTransparentProxy(
            'RLX.sol',
            deployer,
            abi.encodeCall(RLX.initialize, (deployer)),
            opts
        );

        console2.log('rlxProxy deployed at:', rlxProxy);

        address rlxImplementation = Upgrades.getImplementationAddress(rlxProxy);

        console2.log('rlxImplementation deployed at:', rlxImplementation);

        address rlxAdmin = Upgrades.getAdminAddress(rlxProxy);

        console2.log('The Rlx Admin address at:', rlxAdmin);

        console2.log('---------------------------------------------------------');

        // Deploy sRLX

        address srlxProxy = Upgrades.deployTransparentProxy(
            'sRLX.sol',
            deployer,
            abi.encodeCall(sRLX.initialize, (deployer, rlxProxy)),
            opts
        );

        console2.log('sRLX proxy address deployed at:', srlxProxy);

        address srlxImplementation = Upgrades.getImplementationAddress(srlxProxy);

        console2.log('srlx implementation address deployed at:', srlxImplementation);

        address srlxAdmin = Upgrades.getAdminAddress(srlxProxy);

        console2.log('sRLX Admin is:', srlxAdmin);
        console2.log('---------------------------------------------------------');

        // Deploy AssetReserve

        address assetReserve = Upgrades.deployTransparentProxy(
            'AssetReserve.sol',
            deployer,
            abi.encodeCall(AssetReserve.initialize, (deployer)),
            opts
        );

        console2.log('assetReserve proxy address deployed at:', assetReserve);

        address assetReserveImplementation = Upgrades.getImplementationAddress(assetReserve);

        console2.log(
            'assetReserve implementation address deployed at:',
            assetReserveImplementation
        );

        address assetReserveAdmin = Upgrades.getAdminAddress(assetReserve);

        console2.log('assetReserve Admin is:', assetReserveAdmin);

        console2.log('---------------------------------------------------------');

        // Deploy Controller

        address controller = Upgrades.deployTransparentProxy(
            'Controller.sol',
            deployer,
            abi.encodeCall(Controller.initialize, (deployer, rlxProxy, assetReserve)),
            opts
        );

        console2.log('controller proxy address deployed at:', controller);

        address controllerImplementation = Upgrades.getImplementationAddress(controller);

        console2.log('controller implementation address deployed at:', controllerImplementation);

        address controllerAdmin = Upgrades.getAdminAddress(controller);

        console2.log('controller Admin is:', controllerAdmin);

        console2.log('---------------------------------------------------------');

        vm.stopBroadcast();

        deploymentAddress.rlx = rlxProxy;
        deploymentAddress.sRlx = srlxProxy;
        deploymentAddress.assetReserve = assetReserve;
        deploymentAddress.controller = controller;
    }

    function deployOtherContracts(address deployer) public {
        vm.startBroadcast(vm.envUint('PRIVATE_KEY'));
        // Deploy Minter Contract

        Options memory opts;
        opts.unsafeSkipAllChecks = true;

        address minter = Upgrades.deployTransparentProxy(
            'Minter.sol',
            deployer,
            abi.encodeCall(
                Minter.initialize,
                (deployer, deploymentAddress.rlx, deploymentAddress.controller, maxMintPerBlock)
            ),
            opts
        );

        console2.log('minter proxy address deployed at:', minter);

        address minterImplementation = Upgrades.getImplementationAddress(minter);

        console2.log('minter implementation address deployed at:', minterImplementation);

        address minterAdmin = Upgrades.getAdminAddress(minter);

        console2.log('minter Admin is:', minterAdmin);

        console2.log('---------------------------------------------------------');

        // Deploy StableRedeemer

        address stableRedeemer = Upgrades.deployTransparentProxy(
            'StableRedeemer.sol',
            deployer,
            abi.encodeCall(
                StableRedeemer.initialize,
                (deployer, maxRedeemPerBlock, deploymentAddress.controller, deploymentAddress.rlx)
            ),
            opts
        );

        console2.log('stableRedeemer proxy address deployed at:', stableRedeemer);

        address stableRedeemerImplementation = Upgrades.getImplementationAddress(stableRedeemer);

        console2.log(
            'stableRedeemer implementation address deployed at:',
            stableRedeemerImplementation
        );

        address stableRedeemerAdmin = Upgrades.getAdminAddress(stableRedeemer);

        console2.log('stableRedeemer Admin is:', stableRedeemerAdmin);

        console2.log('---------------------------------------------------------');

        // Deploy Yield Distributor

        address yieldDistributor = Upgrades.deployTransparentProxy(
            'YieldDistributor.sol',
            deployer,
            abi.encodeCall(
                YieldDistributor.initialize,
                (
                    deployer,
                    deploymentAddress.controller,
                    deploymentAddress.rlx,
                    deploymentAddress.sRlx
                )
            ),
            opts
        );

        console2.log('yieldDistributor proxy address deployed at:', yieldDistributor);

        address yieldDistributorImplementation = Upgrades.getImplementationAddress(
            yieldDistributor
        );

        console2.log(
            'yield distributor implementation address deployed at:',
            yieldDistributorImplementation
        );

        address yieldDistributorAdmin = Upgrades.getAdminAddress(yieldDistributor);

        console2.log('yieldDistributor Admin is:', yieldDistributorAdmin);

        console2.log('---------------------------------------------------------');

        // Deploy AssetLock Contract

        address assetLock = Upgrades.deployTransparentProxy(
            'AssetLock.sol',
            deployer,
            abi.encodeCall(AssetLock.initialize, (deployer)),
            opts
        );

        console2.log('assetLock proxy address deployed at:', assetLock);

        address assetLockImplementation = Upgrades.getImplementationAddress(assetLock);

        console2.log('assetLock implementation address deployed at:', assetLockImplementation);

        address assetLockDistributorAdmin = Upgrades.getAdminAddress(assetLock);

        console2.log('assetLock Admin is:', assetLockDistributorAdmin);

        console2.log('---------------------------------------------------------');

        vm.stopBroadcast();

        deploymentAddress.minter = minter;
        deploymentAddress.stableRedeemer = stableRedeemer;
        deploymentAddress.yieldDistributor = yieldDistributor;
        deploymentAddress.assetLock = assetLock;
    }

    function deploySilo(address deployer) public {
        // Deploy Silo contract
        vm.startBroadcast(vm.envUint('PRIVATE_KEY'));

        Options memory opts;
        opts.unsafeSkipAllChecks = true;

        address silo = Upgrades.deployTransparentProxy(
            'Silo.sol',
            deployer,
            abi.encodeCall(
                Silo.initialize,
                (deployer, deploymentAddress.sRlx, deploymentAddress.rlx)
            ),
            opts
        );

        console2.log('silo proxy address deployed at:', silo);

        address siloImplementation = Upgrades.getImplementationAddress(silo);

        console2.log('silo implementation address deployed at:', siloImplementation);

        address siloAdmin = Upgrades.getAdminAddress(silo);

        console2.log('silo Admin is:', siloAdmin);

        console2.log('---------------------------------------------------------');

        vm.stopBroadcast();
    }

    function initializeContracts() public {
        vm.startBroadcast(vm.envUint('PRIVATE_KEY'));

        // Initialize assetReserve
        AssetReserve assetReserve = AssetReserve(deploymentAddress.assetReserve);
        assetReserve.setController(deploymentAddress.controller);

        // Initialize Minter and Redeemer
        Minter minter = Minter(deploymentAddress.minter);
        StableRedeemer stableRedeemer = StableRedeemer(deploymentAddress.stableRedeemer);

        // Set Minter

        RLX rlx = RLX(deploymentAddress.rlx);
        rlx.setMinter(deploymentAddress.minter);

        // Set Redeemer

        rlx.setRedeemer(deploymentAddress.stableRedeemer);

        // Deploy the Mock Oracle for 1:1 USDC:USD and USDT: USD

        MockPriceOracle mockPriceOracle = new MockPriceOracle();

        minter.addAsset(deploymentArgs.usdc, address(mockPriceOracle));
        stableRedeemer.addAsset(deploymentArgs.usdc, address(mockPriceOracle));
        minter.addAsset(deploymentArgs.usdt, address(mockPriceOracle));
        stableRedeemer.addAsset(deploymentArgs.usdt, address(mockPriceOracle));

        // Initialize the Controller
        Controller controller = Controller(deploymentAddress.controller);
        controller.configureAsset(
            deploymentArgs.usdc,
            deploymentAddress.minter,
            deploymentAddress.stableRedeemer
        );
        controller.configureAsset(
            deploymentArgs.usdt,
            deploymentAddress.minter,
            deploymentAddress.stableRedeemer
        );

        // Initialize the yield Distributor

        YieldDistributor yieldDistributor = YieldDistributor(deploymentAddress.yieldDistributor);
        controller.setMintWhitelisted(deploymentAddress.yieldDistributor, true);
        yieldDistributor.addYieldToken(deploymentArgs.usdc);
        yieldDistributor.addYieldToken(deploymentArgs.usdt);

        // Initialize AssetLock
        AssetLock assetLock = AssetLock(deploymentAddress.assetLock);
        assetLock.setAssetInfo(true, uint256(type(uint256).max), deploymentAddress.rlx);

        vm.stopBroadcast();
    }

    function mintAndKillShares(address deployer) public {
        vm.startBroadcast(vm.envUint('PRIVATE_KEY'));

        Controller controller = Controller(deploymentAddress.controller);
        RLX rlx = RLX(deploymentAddress.rlx);
        sRLX sRlx = sRLX(deploymentAddress.sRlx);
        Minter minter = Minter(deploymentAddress.minter);
        StableRedeemer stableRedeemer = StableRedeemer(deploymentAddress.stableRedeemer);

        // Deploy MockPriceOracle for 1:1 USDC:USD

        MockPriceOracle mockPriceOracle = new MockPriceOracle();

        minter.addAsset(deploymentArgs.usdc, address(mockPriceOracle));
        stableRedeemer.addAsset(deploymentArgs.usdc, address(mockPriceOracle));

        controller.configureAsset(
            deploymentArgs.usdc,
            deploymentAddress.minter,
            deploymentAddress.stableRedeemer
        );
        controller.setMintWhitelisted(deployer, true);
        controller.setRedeemWhitelisted(deployer, true);

        IERC20(deploymentArgs.usdc).approve(address(controller), 2e6);
        controller.mint(deployer, deploymentArgs.usdc, 2e6, 2e18, '');

        rlx.approve(deploymentAddress.sRlx, 2e18);
        sRlx.deposit(2e18, deployer);

        // kill shares with donation to WETH
        assertEq(sRlx.totalSupply(), 2e18);
        sRlx.transfer(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2, 2e18);
        assertEq(sRlx.totalSupply(), 2e18);

        vm.stopBroadcast();
    }

    function assertions() public view {
        Controller controller = Controller(deploymentAddress.controller);

        // Check oracle prices
        uint256 usdcQuote = controller.quoteDeposit(deploymentArgs.usdc, 100e6);
        uint256 usdtQuote = controller.quoteDeposit(deploymentArgs.usdt, 100e6);

        console2.log('--------------------------------');
        console2.log('100 USDC quote:', usdcQuote);
        console2.log('100 USDT quote:', usdtQuote);
        console2.log('--------------------------------');
    }

    function saveDeployment() public {
        string memory json = vm.serializeAddress('deployments', 'rlx', deploymentAddress.rlx);
        json = vm.serializeAddress('deployments', 'sRlx', deploymentAddress.sRlx);
        json = vm.serializeAddress('deployments', 'assetReserve', deploymentAddress.assetReserve);
        json = vm.serializeAddress('deployments', 'controller', deploymentAddress.controller);
        json = vm.serializeAddress('deployments', 'minter', deploymentAddress.minter);
        json = vm.serializeAddress(
            'deployments',
            'stableRedeemer',
            deploymentAddress.stableRedeemer
        );
        json = vm.serializeAddress(
            'deployments',
            'yieldDistributor',
            deploymentAddress.yieldDistributor
        );
        json = vm.serializeAddress('deployments', 'assetLock', deploymentAddress.assetLock);

        vm.writeJson(json, './deployments/base-sepolia.json');
    }
}
