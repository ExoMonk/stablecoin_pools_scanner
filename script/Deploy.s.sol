// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {StablePoolScanner} from "../src/StablePoolScanner.sol";

contract StablePoolScannerScript is Script {

    uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
    address deployer = vm.addr(deployerPrivateKey);

    // Configuration parameters for the scanner
    uint256 constant SCAN_INTERVAL = 3600; // 1 hour in seconds
    uint256 constant MIN_LIQUIDITY = 1000000 * 10**18; // 1M tokens minimum liquidity
    uint256 constant MAX_SLIPPAGE = 500; // 5% in basis points (500/10000)

    StablePoolScanner public stablePoolScanner;

    function setUp() public {}

    function run() public {
        console.log("> Deployer address:", deployer);
        console.log("> Scan interval:", SCAN_INTERVAL, "seconds");
        console.log("> Min liquidity:", MIN_LIQUIDITY);
        console.log("> Max slippage:", MAX_SLIPPAGE, "basis points");

        vm.startBroadcast(deployerPrivateKey);
        stablePoolScanner = new StablePoolScanner(
            SCAN_INTERVAL,
            MIN_LIQUIDITY,
            MAX_SLIPPAGE
        );
        vm.stopBroadcast();

        console.log("> StablePoolScanner deployed at:", address(stablePoolScanner));
    }
}
