// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import '@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol';
import {IERC20Metadata} from '@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol';

import {IRLX} from 'src/interfaces/IRLX.sol';
import {Asset, Order, OrderType} from 'src/MintRedeem/Structs.sol';
import {IPriceOracle} from 'src/interfaces/IPriceOracle.sol';
import {Controller} from 'src/MintRedeem/Controller.sol';
import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';

abstract contract BaseMintRedeem is AccessControlUpgradeable, OwnableUpgradeable {
    mapping(address asset => Asset) public assetInfo;
    IRLX public RLX;

    address public controller;
    address public constant USD = 0x0000000000000000000000000000000000000348;

    error ZeroInput();
    error AssetNotSupported();
    error OnlyController();

    event AssetAdded(address indexed asset, address indexed oracle);
    event AssetRemoved(address indexed asset);
    event ControllerIsSet(address indexed controller);

    function addAsset(address _asset, address _oracle) external onlyOwner {
        _addAsset(_asset, _oracle);
    }

    function removeAsset(address _asset) external onlyOwner {
        _removeAsset(_asset);
    }

    modifier onlyController() {
        if (msg.sender != controller) revert OnlyController();
        _;
    }

    function setController(address _controller) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setController(_controller);
    }

    function _addAsset(address _asset, address _oracle) internal {
        if (_asset == address(0) || _oracle == address(0)) revert ZeroInput();
        if (_asset == address(RLX)) revert AssetNotSupported();

        assetInfo[_asset] = Asset({
            isSupported: true,
            asset: _asset,
            decimals: IERC20Metadata(_asset).decimals(),
            oracle: IPriceOracle(_oracle)
        });

        emit AssetAdded(_asset, _oracle);
    }

    function _removeAsset(address _asset) internal {
        delete assetInfo[_asset];
        emit AssetRemoved(_asset);
    }

    function _setController(address _controller) internal {
        if (_controller == address(0)) revert ZeroInput();
        controller = _controller;
        emit ControllerIsSet(_controller);
    }

    function getAssetInfo(address _asset) public view returns (Asset memory) {
        return assetInfo[_asset];
    }

    function _verifyOrder(Order memory order) internal {
        if (order.beneficiary == address(0)) revert ZeroInput();
        if (order.benefactor == address(0)) revert ZeroInput();
        if (order.collateralAsset == address(0)) revert ZeroInput();
        if (order.collateralAmount == 0) revert ZeroInput();
    }
}
