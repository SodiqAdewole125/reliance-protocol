// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import '@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC4626Upgradeable.sol';
import {IERC20} from '@openzeppelin/contracts/token/ERC20/IERC20.sol';
import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';
import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import '@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PermitUpgradeable.sol';
import {PausableUpgradeable} from '@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol';
import '@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol';
import '@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol';
import {IRLX} from 'src/interfaces/IRLX.sol';

import {Silo} from './utils/Silo.sol';

struct UserCooldown {
    uint120 cooldownEnd;
    uint256 cooldownAmount;
}

contract sRLX is
    OwnableUpgradeable,
    ERC4626Upgradeable,
    ERC20PermitUpgradeable,
    PausableUpgradeable,
    AccessControlUpgradeable
{
    using SafeERC20 for IERC20;
    /*//////////////////////////////////////////////////////////////
                             ERRORS
    //////////////////////////////////////////////////////////////*/

    error CooldownOn();
    error CooldownOff();
    error WithdrawNotYetRipe();
    error ExcessWithdrawalAmount();
    error ExcessiveRedeemAmount();
    error InvalidToken();
    error TokenStillVesting();
    error ZeroAmountInvalid();
    error InvalidCooldown();
    error AlreadyBlacklisted();
    error AddressNotBlacklisted();
    error BlacklistedAddressNotAllowed();
    error ZeroNotAllowed();
    error MinimumSharesViolation();
    error VestingStillOn();
    error OperationNotAllowed();
    error OnlyYieldDistributor();
    error InvalidCooldownAmount();

    /*//////////////////////////////////////////////////////////////
                             EVENTS
    //////////////////////////////////////////////////////////////*/

    event UnstakeRequested(
        address indexed staker,
        uint256 shares,
        uint256 assets,
        uint120 cooldownEnd
    );

    event CooldownDurationSet(uint24 cooldownDuration);

    event VestingPeriodSet(uint256 vestingPeriod);

    event RewardsReceived(uint256 amount);

    event Unstaked(address indexed receiver, uint256 amount);

    bytes32 public constant BLACKLISTED_ADDRESS = keccak256('BLACKLISTED_ADDRESS');

    uint256 public vestingPeriod;
    uint256 public lastDistributionTimestamp;
    uint24 public cooldownDuration;
    uint256 public vestingAmount;
    uint256 public constant MIN_SHARES = 1 ether;

    Silo public silo;
    mapping(address => UserCooldown) public cooldowns;

    address public yieldDistributor;

    function initialize(address initialOwner, address RLX) public initializer {
        __ERC20_init('Staked RLX', 'sRLX');
        __ERC4626_init(IERC20(RLX));
        __ERC20Permit_init('Staked RLX');
        __Ownable_init(initialOwner);
        __AccessControl_init();

        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        _setVestingPeriod(8 hours);
        _setCooldownDuration(30 days);
        _setVestingPeriod(8 hours);
        _setYieldDistributor(yieldDistributor);
    }

    function decimals() public view override(ERC20Upgradeable, ERC4626Upgradeable) returns (uint8) {
        return super.decimals();
    }

    function setSilo(address _silo) external onlyOwner {
        _setSilo(_silo);
    }

    function setYieldDistributor(address _yieldDistributor) external {
        _setYieldDistributor(_yieldDistributor);
    }

    function deposit(
        uint256 assets,
        address receiver
    ) public virtual override whenNotPaused returns (uint256) {
        return super.deposit(assets, receiver);
    }

    function withdraw(
        uint256 assets,
        address receiver,
        address owner
    ) public virtual override whenNotPaused returns (uint256) {
        // I need to check this line as I go on
        if (cooldownDuration != 0) revert CooldownOn();
        return super.withdraw(assets, receiver, owner);
    }

    function mint(
        uint256 shares,
        address receiver
    ) public virtual override whenNotPaused returns (uint256) {
        return super.mint(shares, receiver);
    }

    function redeem(
        uint256 shares,
        address receiver,
        address owner
    ) public virtual override whenNotPaused returns (uint256) {
        if (cooldownDuration != 0) revert CooldownOn();
        return super.redeem(shares, receiver, owner);
    }

    function cooldownAssets(uint256 assets) external whenNotPaused returns (uint256 shares) {
        if (cooldownDuration == 0) revert CooldownOff();
        if (assets > maxWithdraw(msg.sender)) revert ExcessWithdrawalAmount();

        shares = previewWithdraw(assets);
        uint120 newCooldownEnd = uint120(block.timestamp) + cooldownDuration;
        cooldowns[msg.sender].cooldownEnd = cooldowns[msg.sender].cooldownEnd > newCooldownEnd
            ? cooldowns[msg.sender].cooldownEnd
            : newCooldownEnd;
        cooldowns[msg.sender].cooldownAmount += assets;

        _withdraw(msg.sender, address(silo), msg.sender, assets, shares);
        emit UnstakeRequested(msg.sender, shares, assets, cooldowns[msg.sender].cooldownEnd);
    }

    function cooldownShares(uint256 shares) external whenNotPaused returns (uint256 assets) {
        if (cooldownDuration == 0) revert CooldownOff();
        if (shares > maxRedeem(msg.sender)) revert ExcessiveRedeemAmount();
        assets = previewRedeem(shares);
        uint120 newCooldownEnd = uint120(block.timestamp) + cooldownDuration;
        cooldowns[msg.sender].cooldownEnd = cooldowns[msg.sender].cooldownEnd > newCooldownEnd
            ? cooldowns[msg.sender].cooldownEnd
            : newCooldownEnd;
        cooldowns[msg.sender].cooldownAmount += assets;
        _withdraw(msg.sender, address(silo), msg.sender, assets, shares);
        emit UnstakeRequested(msg.sender, shares, assets, cooldowns[msg.sender].cooldownEnd);
    }

    function setCooldownDuration(uint24 _cooldownDuration) external onlyOwner {
        _setCooldownDuration(_cooldownDuration);
    }

    function _setCooldownDuration(uint24 _cooldownDuration) internal {
        cooldownDuration = _cooldownDuration;
        emit CooldownDurationSet(_cooldownDuration);
    }

    function setVestingPeriod(uint256 _vestingPeriod) external onlyOwner {
        uint256 unvestedAmount = getUnvestedAmount();
        if (unvestedAmount > 0) revert TokenStillVesting();
        _setVestingPeriod(_vestingPeriod);
    }

    function _setVestingPeriod(uint256 _vestingPeriod) internal onlyOwner {
        vestingPeriod = _vestingPeriod;
        emit VestingPeriodSet(_vestingPeriod);
    }

    function totalAssets() public view override returns (uint256) {
        return IERC20(asset()).balanceOf(address(this)) - getUnvestedAmount();
    }

    function recoverToken(address token, address to, uint256 amount) external onlyOwner {
        if (token == address(asset())) revert InvalidToken();
        IERC20(token).safeTransfer(to, amount);
    }

    function getUnvestedAmount() public view returns (uint256) {
        uint256 timeSinceLastDistribution = block.timestamp - lastDistributionTimestamp;
        if (timeSinceLastDistribution >= vestingPeriod) {
            return 0;
        }

        uint256 deltaT = (vestingPeriod - lastDistributionTimestamp);
        return (deltaT * vestingAmount) / vestingPeriod;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    // I have not completed this function yet

    function transferInRewards(uint256 _amount) external onlyYieldDistributor {
        if (_amount == 0) revert ZeroAmountInvalid();
        _updateVestingAmount(_amount);
        // Transfer asset from the rewarder to this contract
        IERC20(asset()).safeTransferFrom(msg.sender, address(this), _amount);
        emit RewardsReceived(_amount);
    }

    

    function unstake(address receiver) external whenNotPaused {
        if (hasRole(BLACKLISTED_ADDRESS, msg.sender)) revert OperationNotAllowed();

        UserCooldown memory userCooldown = cooldowns[msg.sender];
        uint256 assets = userCooldown.cooldownAmount;

        if (assets == 0) revert InvalidCooldownAmount();

        if (block.timestamp >= userCooldown.cooldownEnd || cooldownDuration == 0) {
            userCooldown.cooldownEnd = 0;
            userCooldown.cooldownAmount = 0;

            silo.withdraw(receiver, assets);
        } else {
            revert InvalidCooldown();
        }

        emit Unstaked(receiver, assets);
    }

    function renounceRole(bytes32, address) public virtual override {
        revert OperationNotAllowed();
    }

    function _deposit(
        address caller,
        address receiver,
        uint256 assets,
        uint256 shares
    ) internal override {
        if (hasRole(BLACKLISTED_ADDRESS, caller) || hasRole(BLACKLISTED_ADDRESS, receiver))
            revert BlacklistedAddressNotAllowed();
        if (assets == 0 || shares == 0) revert ZeroNotAllowed();
        super._deposit(caller, receiver, assets, shares);
        _checkMinShares();
    }

    function _withdraw(
        address caller,
        address receiver,
        address _owner,
        uint256 assets,
        uint256 shares
    ) internal override {
        if (
            hasRole(BLACKLISTED_ADDRESS, caller) ||
            hasRole(BLACKLISTED_ADDRESS, receiver) ||
            hasRole(BLACKLISTED_ADDRESS, _owner)
        ) {
            revert BlacklistedAddressNotAllowed();
        }
        if (assets == 0 || shares == 0) revert ZeroNotAllowed();
        super._withdraw(caller, receiver, _owner, assets, shares);
        _checkMinShares();
    }

    function _update(address from, address to, uint256 value) internal override {
        if (hasRole(BLACKLISTED_ADDRESS, from) && to != address(0)) {
            revert BlacklistedAddressNotAllowed();
        }
        if (hasRole(BLACKLISTED_ADDRESS, to)) revert BlacklistedAddressNotAllowed();

        super._update(from, to, value);
    }

    function _updateVestingAmount(uint256 _newVestingAmount) internal {
        if (getUnvestedAmount() > 0) revert VestingStillOn();

        vestingAmount = _newVestingAmount;
        lastDistributionTimestamp = block.timestamp;
    }

    function addToBlackList(address target) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (hasRole(BLACKLISTED_ADDRESS, target)) revert AlreadyBlacklisted();
        _grantRole(BLACKLISTED_ADDRESS, target);
    }

    function removeFromBlackList(address target) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (!hasRole(BLACKLISTED_ADDRESS, target)) revert AddressNotBlacklisted();
        _revokeRole(BLACKLISTED_ADDRESS, target);
    }

    function _checkMinShares() internal view {
        uint256 _totalSupply = totalSupply();
        if (_totalSupply > 0 && _totalSupply < MIN_SHARES) {
            revert MinimumSharesViolation();
        }
    }

    function _setSilo(address _silo) internal {
        silo = Silo(_silo);
    }

    function getUserCooldown(address _user) external view returns (UserCooldown memory) {
        return cooldowns[_user];
    }

    function _setYieldDistributor(address _yieldDistributor) internal {
        yieldDistributor = _yieldDistributor;
    }

    modifier onlyYieldDistributor() {
        if (msg.sender != yieldDistributor) revert OnlyYieldDistributor();
        _;
    }
}
