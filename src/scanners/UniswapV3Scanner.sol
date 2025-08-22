// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {IPoolScanner} from "../interfaces/IPoolScanner.sol";
import {IUniswapV3Pool} from "../interfaces/IUniswapV3Pool.sol";
import {PoolCalculations} from "../libraries/PoolCalculations.sol";
import {PoolStorage} from "../storage/PoolStorage.sol";

/**
 * @title UniswapV3Scanner
 * @notice Specialized scanner for Uniswap V3 pools
 */
contract UniswapV3Scanner {
    using PoolCalculations for *;

    PoolStorage public immutable poolStorage;

    constructor(address _poolStorage) {
        poolStorage = PoolStorage(_poolStorage);
    }

    /**
     * @notice Scan Uniswap V3 pool and update metrics
     * @param poolAddress Address of the Uniswap V3 pool
     */
    function scanUniswapV3Pool(address poolAddress) external {
        require(poolStorage.registeredPools(poolAddress), "Pool not registered");
        
        IPoolScanner.PoolInfo memory poolInfo = poolStorage.pools(poolAddress);
        require(poolInfo.poolType == IPoolScanner.PoolType.UNISWAP_V3, "Not Uniswap V3 pool");

        // Get current pool state
        (uint160 sqrtPriceX96, int24 tick,,,,,) = PoolCalculations.getUniswapV3Slot0(poolAddress);
        uint128 liquidity = PoolCalculations.getUniswapV3Liquidity(poolAddress);
        uint24 fee = PoolCalculations.getUniswapV3Fee(poolAddress);
        
        // Calculate token reserves from liquidity and price
        (uint256 reserve0, uint256 reserve1) = PoolCalculations.calculateV3Reserves(
            sqrtPriceX96, 
            liquidity, 
            tick
        );
        
        // Update reserves in storage
        uint256[] memory reserves = new uint256[](2);
        reserves[0] = reserve0;
        reserves[1] = reserve1;
        uint256 totalLiquidity = reserves[0] + reserves[1];
        
        poolStorage.updatePoolReserves(poolAddress, reserves, totalLiquidity);

        // Calculate metrics
        IPoolScanner.PoolMetrics memory metrics = poolStorage.poolMetrics(poolAddress);
        
        // Estimate volume from reserve changes (simplified)
        if (metrics.lastScanBlock > 0) {
            uint256[] memory previousReserves = poolInfo.reserves;
            metrics.volume24h = PoolCalculations.estimateVolume(previousReserves, reserves);
        }

        // Calculate APY based on fee tier
        metrics.apy = PoolCalculations.calculateUniswapV3APY(
            poolAddress,
            metrics.volume24h,
            totalLiquidity,
            fee
        );

        // Update other metrics
        metrics.tvl = totalLiquidity;
        metrics.utilizationRate = PoolCalculations.calculateUtilizationRate(totalLiquidity, 1000000);
        metrics.lastScanBlock = block.number;

        // Calculate fees based on fee tier (0.05%, 0.3%, or 1%)
        metrics.fees24h = (metrics.volume24h * fee) / 1000000;

        poolStorage.updatePoolMetrics(poolAddress, metrics);
    }

    /**
     * @notice Get detailed Uniswap V3 pool information
     * @param poolAddress Address of the pool
     * @return sqrtPriceX96 Current price in sqrt format
     * @return tick Current tick
     * @return liquidity Current liquidity
     * @return fee Fee tier (500, 3000, 10000)
     * @return token0 Address of token0
     * @return token1 Address of token1
     */
    function getUniswapV3Details(address poolAddress) 
        external 
        view 
        returns (
            uint160 sqrtPriceX96,
            int24 tick,
            uint128 liquidity,
            uint24 fee,
            address token0,
            address token1
        ) 
    {
        IUniswapV3Pool pool = IUniswapV3Pool(poolAddress);
        
        (sqrtPriceX96, tick,,,,,) = pool.slot0();
        liquidity = pool.liquidity();
        fee = pool.fee();
        token0 = pool.token0();
        token1 = pool.token1();
    }
}
