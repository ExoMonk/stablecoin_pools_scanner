// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

/**
 * @title ICurvePool
 * @notice Interface for Curve pool contracts
 */
interface ICurvePool {
    function get_virtual_price() external view returns (uint256);
    function admin_fee() external view returns (uint256);
    function fee() external view returns (uint256);
    function balances(uint256 i) external view returns (uint256);
    function coins(uint256 i) external view returns (address);
    function A() external view returns (uint256);
    function get_dy(int128 i, int128 j, uint256 dx) external view returns (uint256);
}
