// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

/**
 * @title IPoolScanner
 * @notice Interface for pool scanning functionality
 */
interface IPoolScanner {
    
    enum PoolType {
        CURVE,
        AAVE,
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

    // Events
    event PoolRegistered(address indexed poolAddress, PoolType poolType, string name);
    event PoolUpdated(address indexed poolAddress, uint256 totalLiquidity, uint256 timestamp);
    event ScanCompleted(address indexed poolAddress, uint256 blockNumber, uint256 timestamp);
    event ConfigUpdated(uint256 scanInterval, uint256 minLiquidity, bool autoScan);
    event EmergencyPoolDetected(address indexed poolAddress, string reason);

    // Core functions
    function registerPool(
        address poolAddress,
        PoolType poolType,
        address[] calldata tokens,
        string calldata name
    ) external;

    function scanPool(address poolAddress) external;
    function scanAllPools() external;
    function getPoolInfo(address poolAddress) external view returns (PoolInfo memory);
    function getPoolMetrics(address poolAddress) external view returns (PoolMetrics memory);
}
