// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { PoolManager } from "./PoolManager.sol";
import { TickMath } from "@uniswap/v3-core/contracts/libraries/TickMath.sol";
import { TickBitmap } from "@uniswap/v3-core/contracts/libraries/TickBitmap.sol";
import { Pool } from "./Pool.sol";
import { PositionManager } from "./PositionManager.sol";
import { SqrtPriceMath } from "@uniswap/v3-core/contracts/libraries/SqrtPriceMath.sol";

/**
 * 对应 Swap 页面，负责预估价格和交易。
 */
contract SwapRouter {
    
    PoolManager public poolManager;
    PositionManager public positionManager;

    constructor(address _poolManager, address _positionManager) {
        poolManager = PoolManager(_poolManager);
        positionManager = PositionManager(_positionManager);
    }

    function swapExact0For1(
        uint256 poolId,
        uint256 amount0In
    ) public returns(uint256 amount1Out) {
        // 先把钱从用户转到当前合约里面

        // 获取池子信息
        PoolManager.PoolInfo memory poolInfo = poolManager.getPairsByPoolId(poolId);

        // 计算实际转出多少钱
        // 1. 获取当前价格
        uint256 currentPrice = poolInfo.sqrtPriceX96 ** 2;
        // 2. 计算在哪个流动性区间里
        int24 currentTick = TickMath.getTickAtSqrtRatio(uint160(poolInfo.sqrtPriceX96));
        int24 tickSpacing = 60;
        
        // 3. 寻找下一个流动性区间，假设此处价格上涨
        (int24 nextTick, bool initialized) = poolManager.nextInitializedTick(
            poolId,
            currentTick, 
            tickSpacing, 
            false
        );
        
        // 4. 获取边界价格
        uint160 nextSqrtPriceX96 = TickMath.getSqrtRatioAtTick(nextTick);

        // 5. 计算当前区间的 ΔX (使用池子当前的流动性 L)
        uint256 deltaX = SqrtPriceMath.getAmount0Delta(
            uint160(poolInfo.sqrtPriceX96),
            nextSqrtPriceX96,
            poolInfo.liquidity, // 这里需要 PoolInfo 包含 liquidity 字段
            false
        );
        // 4. 根据amountIn和ΔX比较判断是否在当前流动性就可以进行swap
        if (amount0In >= deltaX) {
            // 5. 如果当前区间足够swap，则进行swap，计算手续费，更新价格
            
        } else {
            // 6. 如果当前区间不够swap，
            // 6.1 则计算nextTick对应的流动性区间，然后进行swap和剩余ΔX
            // 6.2 循环处理直到ΔX=0或者找不到下一个流动性区间
        }

        // 判断是否需要给用户转回去多少钱，交易
        return uint256(0);
    }

    function swap0ForExact1(
        uint256 poolId,
        uint256 amount1Out
    ) public returns(uint256 amount0In) {
        return uint256(0);
    }
}