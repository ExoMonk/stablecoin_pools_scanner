// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {IPoolScanner} from "../interfaces/IPoolScanner.sol";

/**
 * @title PoolStorage
 * @notice Centralized storage for pool data and configuration
 */
contract PoolStorage {

    // State variables
    mapping(address => IPoolScanner.PoolInfo) internal _pools;
    mapping(address => IPoolScanner.PoolMetrics) internal _poolMetrics;
    mapping(address => bool) public registeredPools;
    mapping(IPoolScanner.PoolType => uint256) public poolCountByType;
    
    address[] public poolAddresses;
    IPoolScanner.ScannerConfig internal _config;
    
    uint256 public totalPoolsScanned;
    uint256 public lastGlobalScan;
    bool public scanningPaused;

    // Access control
    address public owner;
    mapping(address => bool) public authorizedScanners;

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    modifier onlyAuthorized() {
        require(authorizedScanners[msg.sender] || msg.sender == owner, "Not authorized");
        _;
    }

    constructor(address _owner) {
        owner = _owner;
        authorizedScanners[_owner] = true;
    }

    function setAuthorizedScanner(address scanner, bool authorized) external onlyOwner {
        authorizedScanners[scanner] = authorized;
    }

    function updateConfig(IPoolScanner.ScannerConfig memory newConfig) external onlyAuthorized {
        _config = newConfig;
    }

    function config() external view returns (IPoolScanner.ScannerConfig memory) {
        return _config;
    }

    function addPool(
        address poolAddress,
        IPoolScanner.PoolInfo memory poolInfo
    ) external onlyAuthorized {
        require(!registeredPools[poolAddress], "Pool already registered");
        
        _pools[poolAddress] = poolInfo;
        registeredPools[poolAddress] = true;
        poolAddresses.push(poolAddress);
        poolCountByType[poolInfo.poolType]++;
    }

    function updatePoolMetrics(
        address poolAddress,
        IPoolScanner.PoolMetrics memory metrics
    ) external onlyAuthorized {
        require(registeredPools[poolAddress], "Pool not registered");
        _poolMetrics[poolAddress] = metrics;
    }

    function updatePoolReserves(
        address poolAddress,
        uint256[] memory reserves,
        uint256 totalLiquidity
    ) external onlyAuthorized {
        require(registeredPools[poolAddress], "Pool not registered");
        _pools[poolAddress].reserves = reserves;
        _pools[poolAddress].totalLiquidity = totalLiquidity;
        _pools[poolAddress].lastUpdated = block.timestamp;
    }

    // View functions for accessing pool data
    function pools(address poolAddress) external view returns (IPoolScanner.PoolInfo memory) {
        return _pools[poolAddress];
    }

    function poolMetrics(address poolAddress) external view returns (IPoolScanner.PoolMetrics memory) {
        return _poolMetrics[poolAddress];
    }

    function incrementTotalScanned() external onlyAuthorized {
        totalPoolsScanned++;
    }

    function updateLastGlobalScan() external onlyAuthorized {
        lastGlobalScan = block.timestamp;
    }

    function setScanningPaused(bool paused) external onlyAuthorized {
        scanningPaused = paused;
    }

    // View functions
    function getAllPools() external view returns (address[] memory) {
        return poolAddresses;
    }

    function getPoolsByType(IPoolScanner.PoolType poolType) external view returns (address[] memory) {
        address[] memory result = new address[](poolCountByType[poolType]);
        uint256 index = 0;
        
        for (uint256 i = 0; i < poolAddresses.length; i++) {
            if (_pools[poolAddresses[i]].poolType == poolType) {
                result[index] = poolAddresses[i];
                index++;
            }
        }
        
        return result;
    }
}
