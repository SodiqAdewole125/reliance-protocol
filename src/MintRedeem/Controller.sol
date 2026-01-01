// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import '@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol';
import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import {PausableUpgradeable} from '@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol';
import {SafeERC20} from '@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol';
import {Order, OrderType, MintRedeemMode, RequestStatus} from 'src/MintRedeem/Structs.sol';
import {IAssetReserve} from 'src/interfaces/IAssetReserve.sol';

import 'src/RLX.sol';
import 'src/interfaces/IMinter.sol';
import 'src/interfaces/IRedeemer.sol';

contract Controller is AccessControlUpgradeable, OwnableUpgradeable, PausableUpgradeable {
    using SafeERC20 for IERC20;
    mapping(address collateralAsset => IMinter minter) public minters;
    mapping(address collateralAsset => IRedeemer redeemer) public redeemers;
    mapping(address user => bool) public isMintWhitelisted;
    mapping(address user => bool) public isRedeemWhitelisted;

    error RLXTokenNotSupported();
    error ZeroInputNotAllowed();
    error AssetNotSupported();
    error OperationNotAllowed();

    event MinterIsSet(address indexed collateralAsset, IMinter minter);
    event RedeemerIsSet(address indexed collateralAsset, IRedeemer redeemer);
    event AssetReserveSet(address indexed assetReserve);
    event OrderWaitingPeriodIsSet(uint24 orderWaitingPeriod);
    event MintWhitelistEnforcementSet(bool enabled);
    event RedeemWhitelistEnforcementSet(bool enabled);
    event UserWMintWhitelistSet(address indexed user, bool isWhitelisted);
    event UserRedeemWhitelistSet(address indexed user, bool isWhitelisted);
    event Mint(
        address indexed benefactor,
        address indexed collateralAsset,
        uint256 collateralAmount,
        uint256 rlxAmountMinted
    );

    event Redeem(
        address indexed originalBenefactor,
        address indexed beneficiary,
        address indexed collateralAsset,
        uint256 collateralAmount,
        uint256 rlxAmount
    );

    RLX public rlxToken;
    address public assetReserve;
    uint24 public orderWaitingPeriod;
    bool public isMintWhitelistEnforced;
    bool public isRedeemWhitelistEnforced;

    function initialize(
        address initialOwner,
        address rlxTokenProxy,
        address _assetReserve
    ) public initializer {
        __Ownable_init(initialOwner);
        _grantRole(DEFAULT_ADMIN_ROLE, initialOwner);
        rlxToken = RLX(rlxTokenProxy);
        _setAssetReserve(_assetReserve);
        _setOrderWaitingPeriod(7 days);
    }

    function configureAsset(
        address _collateralAsset,
        address _minter,
        address _redeemer
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        if (_collateralAsset == address(rlxToken)) revert RLXTokenNotSupported();
        _setMinter(_collateralAsset, _minter);
        _setRedeemer(_collateralAsset, _redeemer);
    }

    function setAssetReserve(address _assetReserve) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setAssetReserve(_assetReserve);
    }

    function setOrderWaitingPeriod(
        uint24 _orderWaitingPeriod
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setOrderWaitingPeriod(_orderWaitingPeriod);
    }

    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    function setMintWhitelistEnforcement(bool _enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setMintWhitelistEnforcement(_enabled);
    }

    function setRedeemWhitelistEnforcement(bool _enabled) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setRedeemWhitelistEnforcement(_enabled);
    }

    function setMintWhitelisted(
        address _user,
        bool isWhitelisted
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setMintWhitelisted(_user, isWhitelisted);
    }

    function setRedeemWhitelisted(
        address _user,
        bool isWhitelisted
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        _setRedeemWhitelisted(_user, isWhitelisted);
    }

    function mint(
        address _beneficiary,
        address _collateralAsset,
        uint256 _collateralAmount,
        uint256 _minRlxAmount,
        bytes calldata _additionalData
    ) external whenNotPaused enforceMintWhitelist(msg.sender) {
        if (_collateralAsset == address(0) || _collateralAmount == 0 || _beneficiary == address(0))
            revert ZeroInputNotAllowed();
        if (minters[_collateralAsset] == IMinter(address(0))) revert AssetNotSupported();

        // tranferring funds to the this contract

        IERC20(_collateralAsset).safeTransferFrom(msg.sender, address(this), _collateralAmount);

        // Creating an Order

        Order memory order = Order({
            orderType: OrderType.MINT,
            expiry: block.timestamp + orderWaitingPeriod,
            benefactor: msg.sender,
            beneficiary: _beneficiary,
            collateralAsset: _collateralAsset,
            collateralAmount: _collateralAmount,
            rlxAmount: _minRlxAmount,
            additionalData: _additionalData
        });

        MintRedeemMode mintMode = getMintMode(order.collateralAsset, order.collateralAmount);
        require(mintMode == MintRedeemMode.INSTANT);
        _mint(order);

        // I will need to figure out the minting will be done.
    }

    function redeem(
        address _beneficiary,
        address _collateralAsset,
        uint256 _rlxAmount,
        uint256 _minCollateralAmount,
        bytes calldata _additionalData
    ) external whenNotPaused enforceRedeemWhitelisted(msg.sender) {
        if (_collateralAsset == address(0) || _rlxAmount == 0 || _beneficiary == address(0))
            revert ZeroInputNotAllowed();
        if (redeemers[_collateralAsset] == IRedeemer(address(0))) revert AssetNotSupported();
        // Creating a redeem Order

        Order memory order = Order({
            orderType: OrderType.REDEEM,
            expiry: block.timestamp + orderWaitingPeriod,
            benefactor: msg.sender,
            beneficiary: _beneficiary,
            collateralAsset: _collateralAsset,
            collateralAmount: _minCollateralAmount,
            rlxAmount: _rlxAmount,
            additionalData: _additionalData
        });

        // I will need to figure out how the redeeming will be done.

        MintRedeemMode redemptionMode = getRedemptionMode(
            order.collateralAsset,
            order.rlxAmount
        );

        if (redemptionMode != MintRedeemMode.INSTANT) {
            revert OperationNotAllowed();
        }

        _redeem(order, order.benefactor);
    }

    function getMintMode(
        address _collateralAsset,
        uint256 _collateralAmount
    ) public view returns (MintRedeemMode) {
        return minters[_collateralAsset].getMintMode(_collateralAsset, _collateralAmount);
    }

    function getRedemptionMode(
        address _collateralAsset,
        uint256 _rlxAmount
    ) public view returns (MintRedeemMode) {
        return redeemers[_collateralAsset].getRedemptionMode(_collateralAsset, _rlxAmount);
    }

    function quoteDeposit(
        address _collateralAsset,
        uint256 _amount
    ) external view returns (uint256) {
        return minters[_collateralAsset].quoteDeposit(_collateralAsset, _amount);
    }

    function quoteRedemption(
        address _collateralAsset,
        uint256 _rlxTokenAmount
    ) external view returns (uint256) {
        return redeemers[_collateralAsset].quoteRedeem(_collateralAsset, _rlxTokenAmount);
    }

    modifier enforceMintWhitelist(address _user) {
        if (isMintWhitelistEnforced && !isMintWhitelisted[msg.sender]) revert OperationNotAllowed();
        _;
    }
    modifier enforceRedeemWhitelisted(address _user) {
        if (isRedeemWhitelistEnforced && !isRedeemWhitelisted[msg.sender])
            revert OperationNotAllowed();
        _;
    }

    function _mint(Order memory order) internal {
        // Transffering funds to the assetReserve

        IERC20(order.collateralAsset).safeTransfer(assetReserve, order.collateralAmount);

        // @Todo: this will be done better in the StableMinter contract.

        uint256 rlxAmountMinted = minters[order.collateralAsset].mint(order);

        emit Mint(order.benefactor, order.collateralAsset, order.collateralAmount, rlxAmountMinted);
    }

    function _redeem(Order memory _order, address _originalBenefactor) internal {
        uint256 collateralAmount = redeemers[_order.collateralAsset].redeem(_order);
        IAssetReserve(assetReserve).processRedemption(
            _order.beneficiary,
            _order.collateralAsset,
            collateralAmount
        );

        emit Redeem(
            _originalBenefactor,
            _order.beneficiary,
            _order.collateralAsset,
            collateralAmount,
            _order.rlxAmount
        );
    }

    function _setMinter(address _collateralAsset, address _minter) internal {
        if (_minter == address(0)) revert ZeroInputNotAllowed();
        IMinter minter = IMinter(_minter);
        if (!minter.isAssetSupported(_collateralAsset)) revert AssetNotSupported();
        minters[_collateralAsset] = minter;
        emit MinterIsSet(_collateralAsset, minter);
    }

    function _setRedeemer(address _collateralAsset, address _redeemer) internal {
        if (_redeemer == address(0)) revert ZeroInputNotAllowed();
        IRedeemer redeemer = IRedeemer(_redeemer);
        if (!redeemer.isAssetSupported(_collateralAsset)) revert AssetNotSupported();
        redeemers[_collateralAsset] = redeemer;
        emit RedeemerIsSet(_collateralAsset, redeemer);
    }

    function _setAssetReserve(address _assetReserve) internal {
        if (_assetReserve == address(0)) revert ZeroInputNotAllowed();
        assetReserve = _assetReserve;
        emit AssetReserveSet(_assetReserve);
    }

    function _setOrderWaitingPeriod(uint24 _orderWaitingPeriod) internal {
        orderWaitingPeriod = _orderWaitingPeriod;
        emit OrderWaitingPeriodIsSet(_orderWaitingPeriod);
    }

    function _setMintWhitelistEnforcement(bool _enabled) internal {
        isMintWhitelistEnforced = _enabled;
        emit MintWhitelistEnforcementSet(_enabled);
    }

    function _setRedeemWhitelistEnforcement(bool _enabled) internal {
        isRedeemWhitelistEnforced = _enabled;
        emit RedeemWhitelistEnforcementSet(_enabled);
    }

    function _setMintWhitelisted(address _user, bool isWhitelisted) internal {
        isMintWhitelisted[_user] = isWhitelisted;
        emit UserWMintWhitelistSet(_user, isWhitelisted);
    }

    function _setRedeemWhitelisted(address _user, bool isWhitelisted) internal {
        isRedeemWhitelisted[_user] = isWhitelisted;
        emit UserRedeemWhitelistSet(_user, isWhitelisted);
    }
}
