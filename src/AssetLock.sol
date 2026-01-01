// SPDX-License_Identifier: MIT

pragma solidity 0.8.30;

import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import {PausableUpgradeable} from '@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';
import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';

struct LockDuration {
    uint128 minimumLockDuration;
    uint128 maximumLockDuration;
}

struct AssetInfo {
    bool isSupported;
    uint256 maximumLockCapacity;
}

struct UserLock {
    uint256 lockAmount;
    uint64 lockStartTime;
    uint64 lockEndTime;
}

contract AssetLock is OwnableUpgradeable, PausableUpgradeable {
    using SafeERC20 for IERC20;
    error MinLockCannotBeGreater();
    error ZeroInput();
    error UnsupportedAsset();
    error MaxLockCapacityExceeded();
    error InvalidLockDuration();
    error NoActiveLock();
    error LockNotEnded();

    event AssetInfoSet(address indexed asset, bool isSupported, uint256 maximumLockCapacity);
    event LockDurationSet(uint128 minLockDuration, uint128 maxLockDuration);

    event AssetLocked(
        address indexed user,
        address indexed asset,
        uint256 amount,
        uint64 lockEndTime
    );
    event AssetUnlocked(address indexed asset, address indexed user, uint256 lockAmount);
    event EnforceLockSet(bool enforceLock);
    mapping(address asset => AssetInfo) private assetInfo;

    mapping(address asset => uint256 amountLock) public totalLocked;
    mapping(address user => mapping(address asset => UserLock lock)) public userlocks;

    LockDuration public lockDuration;
    bool public enforceLock;

    function initialize(address initialOwner) public initializer {
        __Ownable_init(initialOwner);
        _setEnforceLock(true);
        _setLockDuration(365 days, 1095 days);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    function setEnforceLock(bool _enforceLock) external onlyOwner {
        _setEnforceLock(_enforceLock);
    }

    function setAssetInfo(
        bool _isSupported,
        uint256 _maximumLockCapacity,
        address _asset
    ) external onlyOwner {
        _setAssetInfo(_isSupported, _maximumLockCapacity, _asset);
    }

    function setLockDuration(
        uint128 _minLockDuration,
        uint128 _maxLockDuration
    ) external onlyOwner {
        _setLockDuration(_minLockDuration, _maxLockDuration);
    }

    function lockAsset(
        uint256 _amount,
        address _asset,
        uint128 _lockDuration
    ) external whenNotPaused {
        if (_amount == 0) revert ZeroInput();
        AssetInfo memory asset = assetInfo[_asset];
        if (!asset.isSupported) {
            revert UnsupportedAsset();
        }
        if (totalLocked[_asset] + _amount > asset.maximumLockCapacity) {
            revert MaxLockCapacityExceeded();
        }

        if (
            _lockDuration < lockDuration.minimumLockDuration ||
            _lockDuration > lockDuration.maximumLockDuration
        ) {
            revert InvalidLockDuration();
        }

        UserLock memory userlock = userlocks[msg.sender][_asset];
        uint64 newLockEndTime = userlock.lockEndTime > uint64(block.timestamp + _lockDuration)
            ? userlock.lockEndTime
            : uint64(block.timestamp + _lockDuration);

        userlocks[msg.sender][_asset] = UserLock({
            lockAmount: _amount,
            lockStartTime: uint64(block.timestamp),
            lockEndTime: newLockEndTime
        });

        totalLocked[_asset] += _amount;
        IERC20(_asset).safeTransferFrom(msg.sender, address(this), _amount);
        emit AssetLocked(msg.sender, _asset, _amount, newLockEndTime);
    }

    function lockAssetOnBehalf(
        address _user,
        uint256 _amount,
        address _asset,
        uint128 _lockDuration
    ) external whenNotPaused {
        if (_amount == 0) revert ZeroInput();
        AssetInfo memory asset = assetInfo[_asset];
        if (!asset.isSupported) {
            revert UnsupportedAsset();
        }
        if (totalLocked[_asset] + _amount > asset.maximumLockCapacity) {
            revert MaxLockCapacityExceeded();
        }

        if (
            _lockDuration < lockDuration.minimumLockDuration ||
            _lockDuration > lockDuration.maximumLockDuration
        ) {
            revert InvalidLockDuration();
        }

        UserLock memory userlock = userlocks[_user][_asset];
        uint64 newLockEndTime = userlock.lockEndTime > uint64(block.timestamp + _lockDuration)
            ? userlock.lockEndTime
            : uint64(block.timestamp + _lockDuration);

        userlocks[_user][_asset] = UserLock({
            lockAmount: _amount,
            lockStartTime: uint64(block.timestamp),
            lockEndTime: newLockEndTime 
        });

        totalLocked[_asset] += _amount;
        IERC20(_asset).safeTransferFrom(msg.sender, address(this), _amount);
        emit AssetLocked(msg.sender, _asset, _amount, newLockEndTime);
    }

    function unlockAsset(address _asset) external whenNotPaused {
        if (_asset == address(0)) revert ZeroInput();
        UserLock memory userlock = userlocks[msg.sender][_asset];
        if (userlock.lockAmount == 0) revert NoActiveLock();
        if (enforceLock && block.timestamp < userlock.lockEndTime) {
            revert LockNotEnded();
        }
        delete userlocks[msg.sender][_asset];
        totalLocked[_asset] -= userlock.lockAmount;
        IERC20(_asset).safeTransfer(msg.sender, userlock.lockAmount);
        emit AssetUnlocked(_asset, msg.sender, userlock.lockAmount);
    }

    function getAssetInfo(address _asset) external view returns (AssetInfo memory) {
        return assetInfo[_asset];
    }

    function getAssetInfos(address[] calldata _assets) external view returns (AssetInfo[] memory) {
        AssetInfo[] memory infos = new AssetInfo[](_assets.length);
        for (uint256 i = 0; i < _assets.length; i++) {
            infos[i] = assetInfo[_assets[i]];
        }
        return infos;
    }

    function getUserLock(address _user, address _asset) external view returns (UserLock memory) {
        return userlocks[_user][_asset];
    }

    function getUserLocks(
        address _user,
        address[] memory _assets
    ) external view returns (UserLock[] memory) {
        UserLock[] memory userlock = new UserLock[](_assets.length);
        for (uint256 i = 0; i < _assets.length; i++) {
            userlock[i] = userlocks[_user][_assets[i]];
        }
        return userlock;
    }

    function _setAssetInfo(
        bool _isSupported,
        uint256 _maximumLockCapacity,
        address _asset
    ) internal {
        assetInfo[_asset] = AssetInfo({
            isSupported: _isSupported,
            maximumLockCapacity: _maximumLockCapacity
        });

        emit AssetInfoSet(_asset, _isSupported, _maximumLockCapacity);
    }

    function _setLockDuration(uint128 _minLockDuration, uint128 _maxLockDuration) internal {
        if (_minLockDuration >= _maxLockDuration) {
            revert MinLockCannotBeGreater();
        }
        lockDuration = LockDuration({
            minimumLockDuration: _minLockDuration,
            maximumLockDuration: _maxLockDuration
        });
        emit LockDurationSet(_minLockDuration, _maxLockDuration);
    }

    function _setEnforceLock(bool _enforceLock) internal {
        enforceLock = _enforceLock;
        emit EnforceLockSet(_enforceLock);
    }
}
