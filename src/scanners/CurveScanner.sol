// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {IPoolScanner} from "../interfaces/IPoolScanner.sol";
import {ICurvePool} from "../interfaces/ICurvePool.sol";
import {PoolCalculations} from "../libraries/PoolCalculations.sol";
import {PoolStorage} from "../storage/PoolStorage.sol";

/**
 * @title CurveScanner
 * @notice Specialized scanner for Curve pools
 */
contract CurveScanner {
    using PoolCalculations for *;

    PoolStorage public immutable poolStorage;

    // Store previous virtual prices for APY calculation
    mapping(address => uint256) public previousVirtualPrices;
    mapping(address => uint256) public lastVirtualPriceUpdate;

    constructor(address _poolStorage) {
        poolStorage = PoolStorage(_poolStorage);
    }

    /**
     * @notice Scan Curve pool and update metrics
     * @param poolAddress Address of the Curve pool
     */
    function scanCurvePool(address poolAddress) external {
        require(poolStorage.registeredPools(poolAddress), "Pool not registered");
        
        IPoolScanner.PoolInfo memory poolInfo = poolStorage.pools(poolAddress);
        require(poolInfo.poolType == IPoolScanner.PoolType.CURVE, "Not Curve pool");

        // Get current pool state
        uint256 virtualPrice = PoolCalculations.getCurveVirtualPrice(poolAddress);
        uint256 fee = PoolCalculations.getCurveFee(poolAddress);
        uint256 adminFee = PoolCalculations.getCurveAdminFee(poolAddress);
        uint256 amplificationCoeff = PoolCalculations.getCurveAmplificationCoeff(poolAddress);
        
        // Get token balances
        (uint256[] memory reserves, uint256 totalLiquidity) = 
            PoolCalculations.updateCurveReserves(poolAddress, poolInfo.tokens);
        
        poolStorage.updatePoolReserves(poolAddress, reserves, totalLiquidity);

        // Calculate metrics
        IPoolScanner.PoolMetrics memory metrics = poolStorage.poolMetrics(poolAddress);
        
        // Calculate APY from virtual price growth
        uint256 previousVPrice = previousVirtualPrices[poolAddress];
        uint256 lastUpdate = lastVirtualPriceUpdate[poolAddress];
        
        if (previousVPrice > 0 && lastUpdate > 0) {
            uint256 timeDelta = block.timestamp - lastUpdate;
            metrics.apy = PoolCalculations.calculateCurveAPY(
                poolAddress,
                previousVPrice,
                virtualPrice,
                timeDelta
            );
        }

        // Estimate volume from reserve changes
        if (metrics.lastScanBlock > 0) {
            uint256[] memory previousReserves = poolInfo.reserves;
            metrics.volume24h = PoolCalculations.estimateVolume(previousReserves, reserves);
        }

        // Update other metrics
        metrics.tvl = totalLiquidity;
        metrics.utilizationRate = PoolCalculations.calculateUtilizationRate(totalLiquidity, 1000000);
        metrics.lastScanBlock = block.number;

        // Calculate fees based on Curve's fee structure
        metrics.fees24h = PoolCalculations.calculateCurveFees(
            metrics.volume24h,
            fee,
            adminFee
        );

        poolStorage.updatePoolMetrics(poolAddress, metrics);

        // Store current virtual price for next calculation
        previousVirtualPrices[poolAddress] = virtualPrice;
        lastVirtualPriceUpdate[poolAddress] = block.timestamp;
    }

    /**
     * @notice Get detailed Curve pool information
     * @param poolAddress Address of the pool
     * @return virtualPrice Current virtual price
     * @return fee Trading fee
     * @return adminFee Admin fee
     * @return amplificationCoeff Amplification coefficient
     * @return balances Array of token balances
     */
    function getCurveDetails(address poolAddress) 
        external 
        view 
        returns (
            uint256 virtualPrice,
            uint256 fee,
            uint256 adminFee,
            uint256 amplificationCoeff,
            uint256[] memory balances
        ) 
    {
        ICurvePool pool = ICurvePool(poolAddress);
        IPoolScanner.PoolInfo memory poolInfo = poolStorage.pools(poolAddress);
        
        virtualPrice = PoolCalculations.getCurveVirtualPrice(poolAddress);
        fee = PoolCalculations.getCurveFee(poolAddress);
        adminFee = PoolCalculations.getCurveAdminFee(poolAddress);
        amplificationCoeff = PoolCalculations.getCurveAmplificationCoeff(poolAddress);
        
        balances = new uint256[](poolInfo.tokens.length);
        for (uint256 i = 0; i < poolInfo.tokens.length; i++) {
            try pool.balances(i) returns (uint256 balance) {
                balances[i] = balance;
            } catch {
                balances[i] = 0;
            }
        }
    }

    /**
     * @notice Get expected output for a trade (for slippage calculation)
     * @param poolAddress Address of the pool
     * @param i Index of input token
     * @param j Index of output token
     * @param dx Amount of input token
     * @return dy Expected output amount
     */
    function getCurveExpectedOutput(
        address poolAddress,
        int128 i,
        int128 j,
        uint256 dx
    ) external view returns (uint256 dy) {
        try ICurvePool(poolAddress).get_dy(i, j, dx) returns (uint256 _dy) {
            return _dy;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Calculate current slippage for a trade
     * @param poolAddress Address of the pool
     * @param i Index of input token
     * @param j Index of output token
     * @param dx Amount of input token
     * @return slippageBps Slippage in basis points
     */
    function calculateSlippage(
        address poolAddress,
        int128 i,
        int128 j,
        uint256 dx
    ) external view returns (uint256 slippageBps) {
        if (dx == 0) return 0;
        
        uint256 expectedOutput = this.getCurveExpectedOutput(poolAddress, i, j, dx);
        if (expectedOutput == 0) return 10000; // 100% slippage if no output
        
        // Calculate slippage: (1 - (actual_output / ideal_output)) * 10000
        // For simplicity, assume ideal output equals input (1:1 for stablecoins)
        if (expectedOutput >= dx) {
            return 0; // No slippage
        } else {
            return ((dx - expectedOutput) * 10000) / dx;
        }
    }

    /**
     * @notice Get historical virtual price for APY calculation
     * @param poolAddress Address of the pool
     * @return previousPrice Previous virtual price
     * @return lastUpdate Timestamp of last update
     */
    function getVirtualPriceHistory(address poolAddress) 
        external 
        view 
        returns (uint256 previousPrice, uint256 lastUpdate) 
    {
        return (previousVirtualPrices[poolAddress], lastVirtualPriceUpdate[poolAddress]);
    }
}
