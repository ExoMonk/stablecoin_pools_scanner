// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {IPoolScanner} from "../interfaces/IPoolScanner.sol";
import {IUniswapV3Pool} from "../interfaces/IUniswapV3Pool.sol";
import {ICurvePool} from "../interfaces/ICurvePool.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title PoolCalculations
 * @notice Library for pool-specific calculations and metrics
 */
library PoolCalculations {

    /**
     * @notice Calculate APY for Uniswap V3 pools
     * @param poolAddress Address of the Uniswap V3 pool
     * @param volume24h 24-hour trading volume
     * @param tvl Total value locked
     * @param fee Fee tier (500, 3000, 10000 = 0.05%, 0.3%, 1%)
     * @return apy Annual percentage yield
     */
    function calculateUniswapV3APY(
        address poolAddress,
        uint256 volume24h,
        uint256 tvl,
        uint24 fee
    ) internal view returns (uint256 apy) {
        if (volume24h == 0 || tvl == 0) return 0;
        
        // Fee is in hundredths of a bip (1/1000000)
        uint256 dailyFees = (volume24h * fee) / 1000000;
        apy = (dailyFees * 365 * 100) / tvl;
    }

    /**
     * @notice Calculate APY for Curve pools based on virtual price growth
     * @param poolAddress Address of the Curve pool
     * @param previousVirtualPrice Previous virtual price snapshot
     * @param currentVirtualPrice Current virtual price
     * @param timeDelta Time difference in seconds
     * @return apy Annual percentage yield
     */
    function calculateCurveAPY(
        address poolAddress,
        uint256 previousVirtualPrice,
        uint256 currentVirtualPrice,
        uint256 timeDelta
    ) internal view returns (uint256 apy) {
        if (previousVirtualPrice == 0 || currentVirtualPrice <= previousVirtualPrice || timeDelta == 0) {
            return 0;
        }
        
        // Calculate growth rate
        uint256 growthRate = ((currentVirtualPrice - previousVirtualPrice) * 1e18) / previousVirtualPrice;
        
        // Annualize the growth rate
        uint256 secondsPerYear = 365 * 24 * 3600;
        apy = (growthRate * secondsPerYear * 100) / (timeDelta * 1e18);
    }

    /**
     * @notice Calculate utilization rate for a pool
     * @param totalLiquidity Current total liquidity
     * @param baseAmount Base amount for calculation
     * @return utilizationRate Utilization rate as percentage
     */
    function calculateUtilizationRate(
        uint256 totalLiquidity,
        uint256 baseAmount
    ) internal pure returns (uint256 utilizationRate) {
        if (totalLiquidity == 0) return 0;
        return (totalLiquidity * 100) / (totalLiquidity + baseAmount);
    }

    /**
     * @notice Update pool reserves by querying token balances
     * @param poolAddress Address of the pool
     * @param tokens Array of token addresses
     * @return reserves Array of token reserves
     * @return totalLiquidity Sum of all reserves
     */
    function updatePoolReserves(
        address poolAddress,
        address[] memory tokens
    ) internal view returns (uint256[] memory reserves, uint256 totalLiquidity) {
        reserves = new uint256[](tokens.length);
        totalLiquidity = 0;
        
        for (uint256 i = 0; i < tokens.length; i++) {
            try IERC20(tokens[i]).balanceOf(poolAddress) returns (uint256 balance) {
                reserves[i] = balance;
                totalLiquidity += balance;
            } catch {
                reserves[i] = 0;
            }
        }
    }

    /**
     * @notice Get Uniswap V3 pool slot0 data
     * @param poolAddress Address of the Uniswap V3 pool
     * @return sqrtPriceX96 Current price in sqrt format
     * @return tick Current tick
     * @return observationIndex Current observation index
     * @return observationCardinality Current observation cardinality
     * @return observationCardinalityNext Next observation cardinality
     * @return feeProtocol Fee protocol
     * @return unlocked Whether the pool is unlocked
     */
    function getUniswapV3Slot0(address poolAddress) 
        internal 
        view 
        returns (
            uint160 sqrtPriceX96,
            int24 tick,
            uint16 observationIndex,
            uint16 observationCardinality,
            uint16 observationCardinalityNext,
            uint8 feeProtocol,
            bool unlocked
        ) 
    {
        try IUniswapV3Pool(poolAddress).slot0() returns (
            uint160 _sqrtPriceX96,
            int24 _tick,
            uint16 _observationIndex,
            uint16 _observationCardinality,
            uint16 _observationCardinalityNext,
            uint8 _feeProtocol,
            bool _unlocked
        ) {
            return (_sqrtPriceX96, _tick, _observationIndex, _observationCardinality, _observationCardinalityNext, _feeProtocol, _unlocked);
        } catch {
            return (0, 0, 0, 0, 0, 0, false);
        }
    }

    /**
     * @notice Get Uniswap V3 pool liquidity
     * @param poolAddress Address of the Uniswap V3 pool
     * @return liquidity Current liquidity
     */
    function getUniswapV3Liquidity(address poolAddress) internal view returns (uint128 liquidity) {
        try IUniswapV3Pool(poolAddress).liquidity() returns (uint128 _liquidity) {
            return _liquidity;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Get Uniswap V3 pool fee
     * @param poolAddress Address of the Uniswap V3 pool
     * @return fee Fee tier
     */
    function getUniswapV3Fee(address poolAddress) internal view returns (uint24 fee) {
        try IUniswapV3Pool(poolAddress).fee() returns (uint24 _fee) {
            return _fee;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Calculate token reserves from Uniswap V3 liquidity and price
     * @param sqrtPriceX96 Current price in sqrt format
     * @param liquidity Current liquidity
     * @param tick Current tick
     * @return reserve0 Calculated reserve of token0
     * @return reserve1 Calculated reserve of token1
     */
    function calculateV3Reserves(
        uint160 sqrtPriceX96,
        uint128 liquidity,
        int24 tick
    ) internal pure returns (uint256 reserve0, uint256 reserve1) {
        if (liquidity == 0 || sqrtPriceX96 == 0) {
            return (0, 0);
        }
        
        // Simplified calculation - in practice would need more complex math
        // This is a basic approximation for demonstration
        uint256 price = (uint256(sqrtPriceX96) * uint256(sqrtPriceX96)) >> 192;
        
        if (price > 0) {
            reserve0 = uint256(liquidity) / price;
            reserve1 = (uint256(liquidity) * price) >> 96;
        }
        
        return (reserve0, reserve1);
    }

    /**
     * @notice Get Curve pool virtual price
     * @param poolAddress Address of the Curve pool
     * @return virtualPrice Current virtual price
     */
    function getCurveVirtualPrice(address poolAddress) internal view returns (uint256 virtualPrice) {
        try ICurvePool(poolAddress).get_virtual_price() returns (uint256 price) {
            return price;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Get Curve pool fee
     * @param poolAddress Address of the Curve pool
     * @return fee Trading fee
     */
    function getCurveFee(address poolAddress) internal view returns (uint256 fee) {
        try ICurvePool(poolAddress).fee() returns (uint256 _fee) {
            return _fee;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Get Curve pool admin fee
     * @param poolAddress Address of the Curve pool
     * @return adminFee Admin fee
     */
    function getCurveAdminFee(address poolAddress) internal view returns (uint256 adminFee) {
        try ICurvePool(poolAddress).admin_fee() returns (uint256 _adminFee) {
            return _adminFee;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Get Curve pool amplification coefficient
     * @param poolAddress Address of the Curve pool
     * @return amplificationCoeff Amplification coefficient
     */
    function getCurveAmplificationCoeff(address poolAddress) internal view returns (uint256 amplificationCoeff) {
        try ICurvePool(poolAddress).A() returns (uint256 _A) {
            return _A;
        } catch {
            return 0;
        }
    }

    /**
     * @notice Update Curve pool reserves by querying balances
     * @param poolAddress Address of the Curve pool
     * @param tokens Array of token addresses (for fallback)
     * @return reserves Array of token reserves
     * @return totalLiquidity Sum of all reserves
     */
    function updateCurveReserves(
        address poolAddress,
        address[] memory tokens
    ) internal view returns (uint256[] memory reserves, uint256 totalLiquidity) {
        reserves = new uint256[](tokens.length);
        totalLiquidity = 0;
        
        ICurvePool pool = ICurvePool(poolAddress);
        
        for (uint256 i = 0; i < tokens.length; i++) {
            try pool.balances(i) returns (uint256 balance) {
                reserves[i] = balance;
                totalLiquidity += balance;
            } catch {
                // Fallback to ERC20 balance query
                try IERC20(tokens[i]).balanceOf(poolAddress) returns (uint256 balance) {
                    reserves[i] = balance;
                    totalLiquidity += balance;
                } catch {
                    reserves[i] = 0;
                }
            }
        }
    }

    /**
     * @notice Calculate Curve pool fees
     * @param volume24h 24-hour trading volume
     * @param fee Trading fee rate
     * @param adminFee Admin fee rate
     * @return fees24h Total fees earned in 24h
     */
    function calculateCurveFees(
        uint256 volume24h,
        uint256 fee,
        uint256 adminFee
    ) internal pure returns (uint256 fees24h) {
        if (volume24h == 0 || fee == 0) return 0;
        
        // Curve fees are typically in basis points (10000 = 100%)
        uint256 totalFees = (volume24h * fee) / 10000;
        
        // Admin fee is taken from the total fees
        uint256 adminFeePortion = (totalFees * adminFee) / 10000;
        
        // Return net fees to LPs
        return totalFees - adminFeePortion;
    }

    /**
     * @notice Validate if tokens represent a stablecoin pool
     * @param tokens Array of token addresses
     * @return isStable True if considered a stablecoin pool
     */
    function isStablecoinPool(address[] memory tokens) internal pure returns (bool isStable) {
        // Basic validation - at least 2 tokens
        // In practice, this would check against known stablecoin addresses
        return tokens.length >= 2;
    }

    /**
     * @notice Estimate trading volume from reserve changes
     * @param previousReserves Previous reserve snapshot
     * @param currentReserves Current reserves
     * @return estimatedVolume Estimated trading volume
     */
    function estimateVolume(
        uint256[] memory previousReserves,
        uint256[] memory currentReserves
    ) internal pure returns (uint256 estimatedVolume) {
        if (previousReserves.length != currentReserves.length) return 0;
        
        for (uint256 i = 0; i < previousReserves.length; i++) {
            if (currentReserves[i] > previousReserves[i]) {
                estimatedVolume += currentReserves[i] - previousReserves[i];
            } else if (previousReserves[i] > currentReserves[i]) {
                estimatedVolume += previousReserves[i] - currentReserves[i];
            }
        }
    }
}
