// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Test} from "forge-std/Test.sol";
import {StablePoolScanner} from "../src/StablePoolScanner.sol";

contract StablePoolScannerTest is Test {
    StablePoolScanner public stablePoolScanner;
    
    // Test configuration
    uint256 constant SCAN_INTERVAL = 3600; // 1 hour
    uint256 constant MIN_LIQUIDITY = 1000000 * 10**18; // 1M tokens
    uint256 constant MAX_SLIPPAGE = 500; // 5% in basis points

    // Mock pool data
    address constant MOCK_POOL = 0x1234567890123456789012345678901234567890;
    address constant MOCK_TOKEN_1 = 0xc1C96a44f7552f1d1F8E8D8e8d8e8D8E8d8e8d8E;
    address constant MOCK_TOKEN_2 = 0xB1C96A44f7552f1D1F8e8d8E8D8E8D8E8D8E8d8E;

    function setUp() public {
        stablePoolScanner = new StablePoolScanner(
            SCAN_INTERVAL,
            MIN_LIQUIDITY,
            MAX_SLIPPAGE
        );
    }

    function test_InitialConfig() public view {
        (uint256 scanInterval, uint256 minLiquidity, uint256 maxSlippage, bool autoScan) = stablePoolScanner.config();
        assertEq(scanInterval, SCAN_INTERVAL);
        assertEq(minLiquidity, MIN_LIQUIDITY);
        assertEq(maxSlippage, MAX_SLIPPAGE);
        assertTrue(autoScan);
    }

    function test_RegisterPool() public {
        address[] memory tokens = new address[](2);
        tokens[0] = MOCK_TOKEN_1;
        tokens[1] = MOCK_TOKEN_2;

        stablePoolScanner.registerPool(
            MOCK_POOL,
            StablePoolScanner.PoolType.CURVE,
            tokens,
            "Test Curve Pool"
        );

        assertTrue(stablePoolScanner.registeredPools(MOCK_POOL));
        assertEq(stablePoolScanner.poolCountByType(StablePoolScanner.PoolType.CURVE), 1);
        
        address[] memory allPools = stablePoolScanner.getAllPools();
        assertEq(allPools.length, 1);
        assertEq(allPools[0], MOCK_POOL);
    }

    function test_RegisterPoolRevertsForInvalidAddress() public {
        address[] memory tokens = new address[](2);
        tokens[0] = MOCK_TOKEN_1;
        tokens[1] = MOCK_TOKEN_2;

        vm.expectRevert("Invalid pool address");
        stablePoolScanner.registerPool(
            address(0),
            StablePoolScanner.PoolType.CURVE,
            tokens,
            "Test Pool"
        );
    }

    function test_RegisterPoolRevertsForInsufficientTokens() public {
        address[] memory tokens = new address[](1);
        tokens[0] = MOCK_TOKEN_1;

        vm.expectRevert("Pool must have at least 2 tokens");
        stablePoolScanner.registerPool(
            MOCK_POOL,
            StablePoolScanner.PoolType.CURVE,
            tokens,
            "Test Pool"
        );
    }

    function test_UpdateConfig() public {
        uint256 newScanInterval = 7200; // 2 hours
        uint256 newMinLiquidity = 2000000 * 10**18; // 2M tokens
        bool newAutoScan = false;

        stablePoolScanner.updateConfig(newScanInterval, newMinLiquidity, newAutoScan);

        (uint256 scanInterval, uint256 minLiquidity, uint256 maxSlippage, bool autoScan) = stablePoolScanner.config();
        assertEq(scanInterval, newScanInterval);
        assertEq(minLiquidity, newMinLiquidity);
        assertEq(autoScan, newAutoScan);
        assertEq(maxSlippage, MAX_SLIPPAGE);
    }   

    function test_PauseUnpauseScanning() public {
        stablePoolScanner.setScanningPaused(true);
        assertTrue(stablePoolScanner.scanningPaused());

        stablePoolScanner.setScanningPaused(false);
        assertFalse(stablePoolScanner.scanningPaused());
    }
}
