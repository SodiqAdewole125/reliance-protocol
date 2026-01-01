// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import 'openzeppelin-contracts/contracts/token/ERC20/IERC20.sol';
import {ERC20PermitUpgradeable} from '@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PermitUpgradeable.sol';
import '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import {OwnableUpgradeable} from '@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol';
import '@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20VotesUpgradeable.sol';
import {ERC20Upgradeable} from '@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol';

contract RLX is OwnableUpgradeable, ERC20Upgradeable, ERC20PermitUpgradeable {
    error CallerNotMinter();
    error CallerNotRedeemer();
    error InvalidBurnAmount();
    mapping(address => uint256) public mintingAllowance;
    mapping(address => uint256) public mintAllowedAfter;
    mapping(address => bool) public allowedFrom;
    mapping(address => bool) public allowedTo;

    event Mint(address indexed minter, uint256 amount);
    event SetAllowedFrom(address indexed from, bool isAllowedFrom);
    event SetAllowedTo(address indexed to, bool isAllowedTo);
    event MinterIsSet(address indexed minter);
    event RedeemerIsSet(address indexed redeemer);

    address public minter;
    address public redeemer;

    function initialize(address intialOwner) public initializer {
        __Ownable_init(intialOwner);
        __ERC20_init('ReliaX', 'RLX');
        __ERC20Permit_init('ReliaX');
        transferOwnership(intialOwner);
    }

    function setMinter(address _minter) external onlyOwner {
        _setMinter(_minter);
    }

    function setRedeemer(address _redeemer) external onlyOwner {
        _setRedeemer(_redeemer);
    }

    function mint(address _to, uint256 amount) external onlyMinter {
        _mint(_to, amount);
        emit Mint(_to, amount);
    }

    function burn(address from, uint256 amount) external onlyRedeemer {
        if (amount == 0) revert InvalidBurnAmount();
        _burn(from, amount);
    }

    function burn(uint256 amount) external {
        _burn(msg.sender, amount);
    }

    modifier onlyMinter() {
        if (msg.sender != address(minter)) revert CallerNotMinter();
        _;
    }

    modifier onlyRedeemer() {
        if (msg.sender != redeemer) revert CallerNotRedeemer();
        _;
    }

    function _setMinter(address _minter) internal {
        minter = _minter;
        emit MinterIsSet(_minter);
    }

    function _setRedeemer(address _redeemer) internal {
        redeemer = _redeemer;
        emit RedeemerIsSet(_redeemer);
    }
}
