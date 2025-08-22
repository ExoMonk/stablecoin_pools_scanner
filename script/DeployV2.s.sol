// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {StablePoolScannerV2} from "../src/StablePoolScannerV2.sol";

contract StablePoolScannerV2Script is Script {

    uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
    address deployer = vm.addr(deployerPrivateKey);

    // Configuration parameters for the scanner
    uint256 constant SCAN_INTERVAL = 3600; // 1 hour in seconds
    uint256 constant MIN_LIQUIDITY = 1000000 * 10**18; // 1M tokens minimum liquidity
    uint256 constant MAX_SLIPPAGE = 500; // 5% in basis points (500/10000)

    StablePoolScannerV2 public stablePoolScanner;

    function setUp() public {}

    function run() public {
        console.log("> Deployer address:", deployer);
        console.log("> Scan interval:", SCAN_INTERVAL, "seconds");
        console.log("> Min liquidity:", MIN_LIQUIDITY);
        console.log("> Max slippage:", MAX_SLIPPAGE, "basis points");

        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy the modular scanner (automatically deploys storage & scanners)
        stablePoolScanner = new StablePoolScannerV2(
            SCAN_INTERVAL,
            MIN_LIQUIDITY,
            MAX_SLIPPAGE
        );
        
        vm.stopBroadcast();

        console.log("> StablePoolScannerV2 deployed at:", address(stablePoolScanner));
        console.log("> PoolStorage deployed at:", address(stablePoolScanner.poolStorage()));
        console.log("> UniswapV3Scanner deployed at:", address(stablePoolScanner.uniswapV3Scanner()));
        console.log("> CurveScanner deployed at:", address(stablePoolScanner.curveScanner()));
    }
}
