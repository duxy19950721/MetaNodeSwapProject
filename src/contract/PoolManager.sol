// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { Factory } from "./Factory.sol";
import { TickBitmap } from "@uniswap/v3-core/contracts/libraries/TickBitmap.sol";

/**
 * 顶层合约，对应 Pool 页面，负责 Pool 的创建和管理。
 * 功能：
 * 1. 任何人都能创建
 * 2. 创建池子可以指定当前价格、价格范围： [a, b] 和 费率 f；
 * 3. 相同交易对和费率可以有多个池子；不能删除和修改池子
 * 4. 提供获取交易对池子的方法
 */
contract PoolManager is Factory {
    using TickBitmap for mapping(int16 => uint256);

    /**
     * 创建池子
     * @param tokenA 代币0地址
     * @param tokenB 代币1地址
     * @param lowerPrice 价格范围下限
     * @param upperPrice 价格范围上限
     * @param fee 费率
     */
    function createAndInitPoolIfNecessary(
        uint256 poolId,
        address tokenA,
        address tokenB,
        uint256 lowerPrice,
        uint256 upperPrice,
        uint256 fee
    ) public payable returns(bool) {
        (address token0, address token1) = compareAndSwapTokens(tokenA, tokenB);
        
        require(token1 != address(0), "Token1 cannot be zero address");
        require(getPool(token0, token1, fee).token1 == address(0), "Pool already exists");
        
        createPool(poolId, token0, token1, fee, lowerPrice, upperPrice);
        return true;
    }

    /**
     * 获取池子信息
     * @param tokenA 代币A地址
     * @param tokenB 代币B地址
     * @param fee 费率
     * @return 池子信息
     */
    function getPairs(address tokenA, address tokenB, uint256 fee) public view returns (PoolInfo memory) {
        (address token0, address token1) = compareAndSwapTokens(tokenA, tokenB);
        return getPool(token0, token1, fee);
    }

    /**
     * 获取池子信息
     * @return 池子信息
     */
    function getPairsByPoolId(uint256 poolId) public view returns (PoolInfo memory) {
        return getPoolById(poolId);
    }

    /**
     * 比较代币地址，确保 tokenA < tokenB
     * @param tokenA 代币A地址
     * @param tokenB 代币B地址
     * @return token0 代币0地址
     * @return token1 代币1地址
     */
    function compareAndSwapTokens(address tokenA, address tokenB) public pure returns(address token0, address token1) {
        if (tokenA > tokenB) {
            return (tokenA, tokenB);
        }
        return (tokenB, tokenA);
    }

    // ======= 这块代码是AI生成的 end ==========
    /**
     * @dev Updates the gross liquidity for a tick and pool
     */
    function updateTickLiquidityGross(uint256 poolId, int24 tick, int128 liquidityDelta) public {
        uint128 previousLiquidityGross = tickLiquidityGross[poolId][tick];
        uint128 nextLiquidityGross;
        if (liquidityDelta < 0) {
            nextLiquidityGross = previousLiquidityGross - uint128(-liquidityDelta);
        } else {
            nextLiquidityGross = previousLiquidityGross + uint128(liquidityDelta);
        }
        tickLiquidityGross[poolId][tick] = nextLiquidityGross;
    }

    /**
     * @dev Returns the bitmap storage reference for a pool's ticks
     */
    function getTickBitmap(uint256 poolId, int16 wordPos) public view returns (uint256) {
        return tickBitmaps[poolId][wordPos];
    }

    /**
     * @dev Flips a bit in the tick bitmap
     */
    function flipTick(uint256 poolId, int24 tick, int24 tickSpacing) public {
        tickBitmaps[poolId].flipTick(tick, tickSpacing);
    }

    /**
     * @dev Finds the next initialized tick in the bitmap
     */
    function nextInitializedTick(
        uint256 poolId,
        int24 tick,
        int24 tickSpacing,
        bool lte
    ) public view returns (int24 next, bool initialized) {
        return tickBitmaps[poolId].nextInitializedTickWithinOneWord(tick, tickSpacing, lte);
    }
    // ======= 这块代码是AI生成的 end ==========

}