// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IPoolScanner} from "./interfaces/IPoolScanner.sol";
import {PoolStorage} from "./storage/PoolStorage.sol";
import {PoolCalculations} from "./libraries/PoolCalculations.sol";
import {UniswapV3Scanner} from "./scanners/UniswapV3Scanner.sol";
import {CurveScanner} from "./scanners/CurveScanner.sol";

/**
 * @title StablePoolScannerV2
 * @author exomonk
 * @notice Modular contract for scanning and monitoring stablecoin pools across different protocols
 * @dev Uses modular architecture with separate storage, libraries, and specialized scanners
 */
contract StablePoolScannerV2 is IPoolScanner, Ownable2Step, ReentrancyGuard {
    using PoolCalculations for *;

    // Core components
    PoolStorage public immutable poolStorage;
    UniswapV3Scanner public immutable uniswapV3Scanner;
    CurveScanner public immutable curveScanner;

    // Modifiers
    modifier onlyRegisteredPool(address poolAddress) {
        _onlyRegisteredPool(poolAddress);
        _;
    }

    function _onlyRegisteredPool(address poolAddress) internal view {
        require(poolStorage.registeredPools(poolAddress), "Pool not registered");
    }

    modifier whenNotPaused() {
        _whenNotPaused();
        _;
    }

    function _whenNotPaused() internal view {
        require(!poolStorage.scanningPaused(), "Scanning is paused");
    }

    constructor(
        uint256 _scanInterval,
        uint256 _minLiquidity,
        uint256 _maxSlippage
    ) Ownable(msg.sender) {
        // Deploy storage contract
        poolStorage = new PoolStorage(address(this));
        
        // Deploy specialized scanners
        uniswapV3Scanner = new UniswapV3Scanner(address(poolStorage));
        curveScanner = new CurveScanner(address(poolStorage));
        
        // Set initial configuration
        ScannerConfig memory scannerConfig = ScannerConfig({
            scanInterval: _scanInterval,
            minLiquidity: _minLiquidity,
            maxSlippage: _maxSlippage,
            autoScan: true
        });
        
        poolStorage.updateConfig(scannerConfig);
        
        // Authorize scanners
        poolStorage.setAuthorizedScanner(address(uniswapV3Scanner), true);
        poolStorage.setAuthorizedScanner(address(curveScanner), true);
    }

    /**
     * @notice Register a new stablecoin pool for monitoring
     * @param poolAddress Address of the pool contract
     * @param poolType Type of the pool (Curve, Uniswap, etc.)
     * @param tokens Array of token addresses in the pool
     * @param name Human-readable name for the pool
     */
    function registerPool(
        address poolAddress,
        PoolType poolType,
        address[] calldata tokens,
        string calldata name
    ) external onlyOwner {
        require(poolAddress != address(0), "Invalid pool address");
        require(!poolStorage.registeredPools(poolAddress), "Pool already registered");
        require(tokens.length >= 2, "Pool must have at least 2 tokens");

        PoolInfo memory poolInfo = PoolInfo({
            poolAddress: poolAddress,
            poolType: poolType,
            tokens: tokens,
            reserves: new uint256[](tokens.length),
            totalLiquidity: 0,
            lastUpdated: block.timestamp,
            name: name,
            isStable: PoolCalculations.isStablecoinPool(tokens)
        });

        poolStorage.addPool(poolAddress, poolInfo);

        emit PoolRegistered(poolAddress, poolType, name);
    }

    /**
     * @notice Scan a specific pool and update its metrics
     * @param poolAddress Address of the pool to scan
     */
    function scanPool(address poolAddress) 
        external 
        onlyRegisteredPool(poolAddress) 
        whenNotPaused 
        nonReentrant 
    {
        PoolInfo memory pool = poolStorage.pools(poolAddress);

        if (pool.poolType == PoolType.UNISWAP_V3) {
            uniswapV3Scanner.scanUniswapV3Pool(poolAddress);
        } else if (pool.poolType == PoolType.CURVE) {
            curveScanner.scanCurvePool(poolAddress);
        } else {
            // Fallback to basic scanning
            _scanPoolBasic(poolAddress);
        }

        poolStorage.incrementTotalScanned();
        emit ScanCompleted(poolAddress, block.number, block.timestamp);
    }

    /**
     * @notice Scan all registered active pools
     */
    function scanAllPools() external whenNotPaused nonReentrant {
        ScannerConfig memory scannerConfig = poolStorage.config();
        require(
            block.timestamp >= poolStorage.lastGlobalScan() + scannerConfig.scanInterval, 
            "Scan interval not met"
        );
        
        address[] memory allPools = poolStorage.getAllPools();
        for (uint256 i = 0; i < allPools.length; i++) {
            address poolAddr = allPools[i];
            PoolInfo memory pool = poolStorage.pools(poolAddr);
            
            if (pool.poolType == PoolType.UNISWAP_V3) {
                uniswapV3Scanner.scanUniswapV3Pool(poolAddr);
            } else if (pool.poolType == PoolType.CURVE) {
                curveScanner.scanCurvePool(poolAddr);
            } else {
                _scanPoolBasic(poolAddr);
            }
            
            emit ScanCompleted(poolAddr, block.number, block.timestamp);
        }
        
        poolStorage.updateLastGlobalScan();
    }

    /**
     * @notice Get pool information
     * @param poolAddress Address of the pool
     * @return PoolInfo struct containing pool details
     */
    function getPoolInfo(address poolAddress) 
        external 
        view 
        onlyRegisteredPool(poolAddress) 
        returns (PoolInfo memory) 
    {
        return poolStorage.pools(poolAddress);
    }

    /**
     * @notice Get pool metrics
     * @param poolAddress Address of the pool
     * @return PoolMetrics struct containing pool analytics
     */
    function getPoolMetrics(address poolAddress) 
        external 
        view 
        onlyRegisteredPool(poolAddress) 
        returns (PoolMetrics memory) 
    {
        return poolStorage.poolMetrics(poolAddress);
    }

    /**
     * @notice Get all registered pool addresses
     * @return Array of pool addresses
     */
    function getAllPools() external view returns (address[] memory) {
        return poolStorage.getAllPools();
    }

    /**
     * @notice Get pools by type
     * @param poolType Type of pools to retrieve
     * @return Array of pool addresses of the specified type
     */
    function getPoolsByType(PoolType poolType) external view returns (address[] memory) {
        return poolStorage.getPoolsByType(poolType);
    }

    /**
     * @notice Pause/unpause scanning operations
     * @param paused True to pause, false to unpause
     */
    function setScanningPaused(bool paused) external onlyOwner {
        poolStorage.setScanningPaused(paused);
    }

    /**
     * @notice Update scanner configuration
     * @param _scanInterval New scan interval in seconds
     * @param _minLiquidity Minimum liquidity threshold
     * @param _autoScan Enable/disable automatic scanning
     */
    function updateConfig(
        uint256 _scanInterval,
        uint256 _minLiquidity,
        bool _autoScan
    ) external onlyOwner {
        ScannerConfig memory currentConfig = poolStorage.config();
        currentConfig.scanInterval = _scanInterval;
        currentConfig.minLiquidity = _minLiquidity;
        currentConfig.autoScan = _autoScan;
        
        poolStorage.updateConfig(currentConfig);
        emit ConfigUpdated(_scanInterval, _minLiquidity, _autoScan);
    }

    /**
     * @notice Get current configuration
     * @return Current scanner configuration
     */
    function config() external view returns (ScannerConfig memory) {
        return poolStorage.config();
    }

    /**
     * @notice Get scanning status
     * @return True if scanning is paused
     */
    function scanningPaused() external view returns (bool) {
        return poolStorage.scanningPaused();
    }

    /**
     * @notice Get total pools scanned
     * @return Number of pools scanned
     */
    function totalPoolsScanned() external view returns (uint256) {
        return poolStorage.totalPoolsScanned();
    }

    // Internal functions
    function _scanPoolBasic(address poolAddress) internal {
        PoolInfo memory pool = poolStorage.pools(poolAddress);
        
        // Update reserves using library
        (uint256[] memory reserves, uint256 totalLiquidity) = 
            PoolCalculations.updatePoolReserves(poolAddress, pool.tokens);
        
        poolStorage.updatePoolReserves(poolAddress, reserves, totalLiquidity);
        
        // Update basic metrics
        PoolMetrics memory metrics = poolStorage.poolMetrics(poolAddress);
        metrics.tvl = totalLiquidity;
        metrics.lastScanBlock = block.number;
        metrics.utilizationRate = PoolCalculations.calculateUtilizationRate(totalLiquidity, 1000000);
        
        poolStorage.updatePoolMetrics(poolAddress, metrics);
        
        emit PoolUpdated(poolAddress, totalLiquidity, block.timestamp);
    }
}
