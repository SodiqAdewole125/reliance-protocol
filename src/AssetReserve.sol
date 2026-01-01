// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';
import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';
import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import {AccessControlUpgradeable} from '@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol';

contract AssetReserve is OwnableUpgradeable, AccessControlUpgradeable {
    using SafeERC20 for IERC20;
    error ZeroInput();
    error NotCustodian();
    error CallerNotController();

    event CustodianSet(address indexed custodian, bool isCustodian);
    event ControllerSet(address indexed controller);
    event TranferToCustodian(address indexed custodian, address indexed asset, uint256 amount);
    event RedemptionProcessed(address indexed recipient, uint256 amount);

    mapping(address custodian => bool) public isCustodian;

    address public controller;

    function initialize(address initialOwner) public initializer {
        __Ownable_init(initialOwner);
        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
    }

    function setCustodian(
        address _custodian,
        bool _isCustodian
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setCustodian(_custodian, _isCustodian);
    }

    function setController(address _controller) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setController(_controller);
    }

    function transferToCustodian(
        address _custodian,
        address _asset,
        uint256 _amount
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (!isCustodian[_custodian]) revert NotCustodian();
        IERC20(_asset).safeTransfer(_custodian, _amount);
        emit TranferToCustodian(_custodian, _asset, _amount);
    }

    function processRedemption(
        address _recipient,
        address _collateralAsset,
        uint256 _amount
    ) external onlyController {
        IERC20(_collateralAsset).safeTransfer(_recipient, _amount);
        emit RedemptionProcessed(_recipient, _amount);
    }

    function _setCustodian(address _custodian, bool _isCustodian) internal {
        if (_custodian == address(0)) revert ZeroInput();
        isCustodian[_custodian] = _isCustodian;
        emit CustodianSet(_custodian, _isCustodian);
    }

    function _setController(address _controller) internal {
        if (_controller == address(0)) revert ZeroInput();
        controller = _controller;
        emit ControllerSet(_controller);
    }

    modifier onlyController() {
        if (msg.sender != controller) revert CallerNotController();
        _;
    }
}
