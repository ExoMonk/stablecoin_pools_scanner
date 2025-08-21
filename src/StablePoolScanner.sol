// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Ownable2Step, Ownable} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";


/**
 * @title StablePoolScanner
 * @author exomonk
 * @notice Contract for scanning stablecoin pools
 */
contract StablePoolScanner is Ownable2Step, ReentrancyGuard {

    enum PoolType {
        CURVE,
        AAVE,
        UNISWAP_V2,
        UNISWAP_V3,
        BALANCER,
        SUSHISWAP,
        CUSTOM
    }

    struct PoolInfo {
        address poolAddress;
        PoolType poolType;
        address[] tokens;
        uint256[] reserves;
        uint256 totalLiquidity;
        uint256 lastUpdated;
        string name;
        bool isStable;
    }

    struct PoolMetrics {
        uint256 volume24h;
        uint256 fees24h;
        uint256 apy;
        uint256 tvl;
        uint256 utilizationRate;
        uint256 lastScanBlock;
    }

    struct ScannerConfig {
        uint256 scanInterval;
        uint256 minLiquidity;
        uint256 maxSlippage;
        bool autoScan;
    }

    mapping(address => PoolInfo) public pools;
    mapping(address => PoolMetrics) public poolMetrics;
    mapping(address => bool) public registeredPools;
    mapping(PoolType => uint256) public poolCountByType;

    address[] public poolAddresses;
    ScannerConfig public config;
    
    uint256 public totalPoolsScanned;
    uint256 public lastGlobalScan;
    bool public scanningPaused;

    // Events
    event PoolRegistered(address indexed poolAddress, PoolType poolType, string name);
    event PoolUpdated(address indexed poolAddress, uint256 totalLiquidity, uint256 timestamp);
    event ScanCompleted(address indexed poolAddress, uint256 blockNumber, uint256 timestamp);
    event ConfigUpdated(uint256 scanInterval, uint256 minLiquidity, bool autoScan);
    event EmergencyPoolDetected(address indexed poolAddress, string reason);

    // Modifiers
    modifier onlyRegisteredPool(address poolAddress) {
        _onlyRegisteredPool(poolAddress);
        _;
    }
    function _onlyRegisteredPool(address poolAddress) internal view {
        require(registeredPools[poolAddress], "Pool not registered");
    }

    modifier whenNotPaused() {
        _whenNotPaused();
        _;
    }
    function _whenNotPaused() internal view {
        require(!scanningPaused, "Scanning is paused");
    }

    constructor(
        uint256 _scanInterval,
        uint256 _minLiquidity,
        uint256 _maxSlippage
    ) Ownable(msg.sender) {
        config = ScannerConfig({
            scanInterval: _scanInterval,
            minLiquidity: _minLiquidity,
            maxSlippage: _maxSlippage,
            autoScan: true
        });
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
        require(!registeredPools[poolAddress], "Pool already registered");
        require(tokens.length >= 2, "Pool must have at least 2 tokens");

        pools[poolAddress] = PoolInfo({
            poolAddress: poolAddress,
            poolType: poolType,
            tokens: tokens,
            reserves: new uint256[](tokens.length),
            totalLiquidity: 0,
            lastUpdated: block.timestamp,
            name: name,
            isStable: _isStablecoinPool(tokens)
        });

        registeredPools[poolAddress] = true;
        poolAddresses.push(poolAddress);
        poolCountByType[poolType]++;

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
        PoolInfo storage pool = pools[poolAddress];

        _updatePoolReserves(poolAddress);
        _updatePoolMetrics(poolAddress);

        pool.lastUpdated = block.timestamp;
        totalPoolsScanned++;

        emit ScanCompleted(poolAddress, block.number, block.timestamp);
    }

    /**
     * @notice Scan all registered active pools
     */
    function scanAllPools() external whenNotPaused nonReentrant {
        require(block.timestamp >= lastGlobalScan + config.scanInterval, "Scan interval not met");
        
        for (uint256 i = 0; i < poolAddresses.length; i++) {
            address poolAddr = poolAddresses[i];
            _scanPoolInternal(poolAddr);
        }
        
        lastGlobalScan = block.timestamp;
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
        return pools[poolAddress];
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
        return poolMetrics[poolAddress];
    }

    /**
     * @notice Get all registered pool addresses
     * @return Array of pool addresses
     */
    function getAllPools() external view returns (address[] memory) {
        return poolAddresses;
    }

    /**
     * @notice Pause/unpause scanning operations
     * @param paused True to pause, false to unpause
     */
    function setScanningPaused(bool paused) external onlyOwner {
        scanningPaused = paused;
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
        config.scanInterval = _scanInterval;
        config.minLiquidity = _minLiquidity;
        config.autoScan = _autoScan;
        
        emit ConfigUpdated(_scanInterval, _minLiquidity, _autoScan);
    }


    // Internal functions
    function _updatePoolReserves(address poolAddress) internal {
        PoolInfo storage pool = pools[poolAddress];
        
        for (uint256 i = 0; i < pool.tokens.length; i++) {
            try IERC20(pool.tokens[i]).balanceOf(poolAddress) returns (uint256 balance) {
                pool.reserves[i] = balance;
            } catch {
                pool.reserves[i] = 0;
            }
        }
        
        uint256 totalLiq = 0;
        for (uint256 i = 0; i < pool.reserves.length; i++) {
            totalLiq += pool.reserves[i];
        }
        pool.totalLiquidity = totalLiq;
        
        emit PoolUpdated(poolAddress, totalLiq, block.timestamp);
    }

    function _updatePoolMetrics(address poolAddress) internal {
        PoolMetrics storage metrics = poolMetrics[poolAddress];
        PoolInfo storage pool = pools[poolAddress];
        
        metrics.tvl = pool.totalLiquidity;
        metrics.lastScanBlock = block.number;
        
        if (pool.totalLiquidity > 0) {
            metrics.utilizationRate = (pool.totalLiquidity * 100) / (pool.totalLiquidity + 1000000);
        }
    }

    function _scanPoolInternal(address poolAddress) internal {
        _updatePoolReserves(poolAddress);
        _updatePoolMetrics(poolAddress);
        
        pools[poolAddress].lastUpdated = block.timestamp;
        emit ScanCompleted(poolAddress, block.number, block.timestamp);
    }

    function _isStablecoinPool(address[] memory tokens) internal pure returns (bool) {
        return tokens.length >= 2;
    }

}
