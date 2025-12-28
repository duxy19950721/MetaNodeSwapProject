// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

/**
 * Pool 的工厂合约
 */
contract Factory {
    // 池子信息
    struct PoolInfo {
        uint256 poolId;
        address token0;
        address token1;
        uint256 lowerPrice;
        uint256 upperPrice;
        uint256 fee;
        uint256 sqrtPriceX96;
        uint128 liquidity;
    }
    // 存储池子信息:token0-token1-fee
    mapping(address => mapping(address => mapping(uint256 => PoolInfo))) public pools;
    mapping(uint256 => PoolInfo) poolsMappingById;

    // Mapping to store the bitmap of initialized ticks for each pool
    // poolId => (wordPos => bitmap)
    mapping(uint256 => mapping(int16 => uint256)) public tickBitmaps;
    
    // Mapping to store the total gross liquidity at each tick for each pool
    // poolId => (tick => liquidityGross)
    mapping(uint256 => mapping(int24 => uint128)) public tickLiquidityGross;

    function createPool(
        uint256 poolId,
        address token0, 
        address token1, 
        uint256 fee, 
        uint256 lowerPrice, 
        uint256 upperPrice
    ) public {
        PoolInfo storage poolInfo = pools[token0][token1][fee];
        poolInfo.poolId = poolId;
        poolInfo.token0 = token0;
        poolInfo.token1 = token1;
        poolInfo.lowerPrice = lowerPrice;
        poolInfo.upperPrice = upperPrice;
        poolInfo.fee = fee;
        poolInfo.sqrtPriceX96 = 0;

        poolsMappingById[poolId] = poolInfo;
    }

    /**
     * 获取池子
     * @param token0 代币0地址
     * @param token1 代币1地址
     * @param fee 费率
     * @return 池子信息
     */
    function getPool(address token0, address token1, uint256 fee) internal view returns (PoolInfo storage) {
        return pools[token0][token1][fee];
    }
    function getPoolById(uint256 poolId) internal view returns (PoolInfo storage) {
        return poolsMappingById[poolId];
    }
}