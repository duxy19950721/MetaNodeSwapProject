// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import { PoolManager } from "./PoolManager.sol";
import { Factory } from "./Factory.sol";
import { SafeERC20 } from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import { ERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { Math } from "@openzeppelin/contracts/utils/math/Math.sol";
/**
 * 对应 Position 页面，负责 LP 头寸和流动性的管理。
 * 功能：
 * 1. 任何人都可以添加流动性，添加流动性只能在指定价格范围 [a, b]，不能自定义范围；
 * 2. 流动性提供者可以减少添加的流动性，并提取减少流动性对应的两种代币；
 */
contract PositionManager is ERC20 {

    using SafeERC20 for IERC20;

    PoolManager public poolManager;

    constructor(address _poolManager) ERC20("DXY", "DXY") {
        poolManager = PoolManager(_poolManager);
    }

    struct PositionInfo {
        address token0;
        address token1;
        uint256 amount0;
        uint256 amount1;
        uint256 liquidity;
        uint256 fee;
        // 记录这个区间里面的流动性提供者信息
        address[] rewardUsers;
        mapping(uint256 => mapping(address => uint256)) rewards;
    }
    // 存储价格区间及流动性信息,粒度精细到价格区间
    mapping(uint256 => mapping(uint256 => PositionInfo)) public positions;

    /**
     * 添加流动性
     * @param tokenA 代币A地址
     * @param tokenB 代币B地址
     * @param fee 费率
     * @param tickLower 价格区间下限索引
     * @param tickUpper 价格区间上限索引
     * @param amountA 代币A数量
     * @param amountB 代币B数量
     * @return 是否成功
     */
    function addLiquidity (
        address tokenA, 
        address tokenB, 
        uint256 fee,
        int24 tickLower,
        int24 tickUpper,
        uint256 amountA, 
        uint256 amountB
    ) public payable returns(bool) {
        // 这里面先不考虑参数校验了，只考虑主线流程
        int24 tickSpacing = 60; 

        // 得到交易对的信息
        (address token0, address token1) = poolManager.compareAndSwapTokens(tokenA, tokenB);
        Factory.PoolInfo memory poolInfo = poolManager.getPairs(token0, token1, fee);

        // ======= 这块代码是AI生成的 start ==========
        // 维护位图和 Tick 流动性 (下边界)
        if (poolManager.tickLiquidityGross(poolInfo.poolId, tickLower) == 0) {
            poolManager.flipTick(poolInfo.poolId, tickLower, tickSpacing);
        }
        poolManager.updateTickLiquidityGross(poolInfo.poolId, tickLower, int128(uint128(amountA)));

        // 维护位图和 Tick 流动性 (上边界)
        if (poolManager.tickLiquidityGross(poolInfo.poolId, tickUpper) == 0) {
            poolManager.flipTick(poolInfo.poolId, tickUpper, tickSpacing);
        }
        poolManager.updateTickLiquidityGross(poolInfo.poolId, tickUpper, int128(uint128(amountB)));
        // ======= 这块代码是AI生成的 end ==========

        // 获取头寸信息 (暂用 tickLower)
        PositionInfo storage positionInfo = positions[poolInfo.poolId][uint256(int256(tickLower))];
        // 计算新价格
        uint256 newPrice = calculatePrice(positionInfo, int256(amountA), int256(amountB));
        // 判断新价格是否溢出池子价格范围
        if (overflowPoolPriceRange(poolInfo, newPrice)) {
            revert("New price is out of pool price range");
        }
        // 转账代币到池子
        if (amountA > 0) {
            IERC20(tokenA).safeTransferFrom(msg.sender, address(this), amountA);
        }
        if (amountB > 0) {
            IERC20(tokenB).safeTransferFrom(msg.sender, address(this), amountB);
        }
        // 更新流动性信息
        updatePositionInfo(positionInfo, token0, token1, amountA, amountB, true);

        // 流动性变了之后，再更新池子的当前价格
        poolInfo.sqrtPriceX96 = Math.sqrt(newPrice);

        return true;
    }

    /**
     * 移除流动性
     * @param tokenA 代币A地址
     * @param tokenB 代币B地址
     * @param fee 费率
     * @param tickLower 价格区间下限索引
     * @param tickUpper 价格区间上限索引
     * @param amountA 代币A数量
     * @param amountB 代币B数量
     * @return 是否成功
     */
    function removeLiquidity (
        address tokenA, 
        address tokenB, 
        uint256 fee,
        int24 tickLower,
        int24 tickUpper,
        uint256 amountA, 
        uint256 amountB
    ) public payable returns(bool) {
        // 得到交易对的信息
        int24 tickSpacing = 60;
        (address token0, address token1) = poolManager.compareAndSwapTokens(tokenA, tokenB);
        Factory.PoolInfo memory poolInfo = poolManager.getPairs(token0, token1, fee);
        
        // 获取头寸信息
        PositionInfo storage positionInfo = positions[poolInfo.poolId][uint256(int256(tickLower))];

        // ======= 这块代码是AI生成的 start ==========
        // 1. 维护位图和 Tick 流动性 (下边界)
        poolManager.updateTickLiquidityGross(poolInfo.poolId, tickLower, -int128(uint128(amountA)));
        if (poolManager.tickLiquidityGross(poolInfo.poolId, tickLower) == 0) {
            poolManager.flipTick(poolInfo.poolId, tickLower, tickSpacing);
        }

        // 2. 维护位图和 Tick 流动性 (上边界)
        poolManager.updateTickLiquidityGross(poolInfo.poolId, tickUpper, -int128(uint128(amountB)));
        if (poolManager.tickLiquidityGross(poolInfo.poolId, tickUpper) == 0) {
            poolManager.flipTick(poolInfo.poolId, tickUpper, tickSpacing);
        }
        // ======= 这块代码是AI生成的 end ==========

        // 计算新价格
        uint256 newPrice = calculatePrice(positionInfo, -int256(amountA), -int256(amountB));
        // 判断新价格是否溢出池子价格范围
        if (overflowPoolPriceRange(poolInfo, newPrice)) {
            revert("New price is out of pool price range");
        }

        
        // 更新流动性信息
        updatePositionInfo(positionInfo, token0, token1, amountA, amountB, false);

        // 更新池子的当前价格
        poolInfo.sqrtPriceX96 = Math.sqrt(newPrice);

        // 流动性变了之后，再转账代币到池子
        if (amountA > 0) {
            IERC20(tokenA).safeTransferFrom(address(this), msg.sender, amountA);
        }
        if (amountB > 0) {
            IERC20(tokenB).safeTransferFrom(address(this), msg.sender, amountB);
        }

        return true;
    }

    /**
     * 计算新价格
     * @param positionInfo 头寸信息
     * @param amountA 代币A数量
     * @param amountB 代币B数量
     * @return newPrice 新价格
     */
    function calculatePrice(
        PositionInfo storage positionInfo,
        int256 amountA, 
        int256 amountB
    ) internal view returns(uint256 newPrice) {
        int256 amount0 = int256(positionInfo.amount0) + amountA;
        int256 amount1 = int256(positionInfo.amount1) + amountB;
        return uint256(amount1 / amount0);
    }

    /**
     * 判断新价格是否溢出池子价格范围
     * @param poolInfo 池子信息
     * @param newPrice 新价格
     * @return 是否溢出
     */
    function overflowPoolPriceRange(Factory.PoolInfo memory poolInfo, uint256 newPrice) public pure returns(bool) {
        return newPrice < poolInfo.lowerPrice || newPrice > poolInfo.upperPrice;
    }

    function updatePositionInfo(
        PositionInfo storage positionInfo, 
        address token0,
        address token1,
        uint256 amountA, 
        uint256 amountB,
        bool add
    ) internal {
        if (add) {
            // 更新流动性信息
            positionInfo.amount0 += amountA;
            positionInfo.amount1 += amountB;
            positionInfo.liquidity = amountA * amountB;
            // 更新这个区间的流动性提供者的分配数据，后续需要根据这个数据进行分配
            positionInfo.rewardUsers.push(msg.sender);
            positionInfo.rewards[msg.sender][token0] += amountA;
            positionInfo.rewards[msg.sender][token1] += amountB;
        } else {
            // 更新流动性信息
            positionInfo.amount0 -= amountA;
            positionInfo.amount1 -= amountB;
            positionInfo.liquidity = positionInfo.amount0 * positionInfo.amount1;
            // 更新这个区间的流动性提供者的分配数据，后续需要根据这个数据进行分配
            // 注意: 如果用户完全移除流动性，应该从数组中移除用户，这里暂时不处理
            // positionInfo.rewardUsers - 需要实现查找和删除特定用户的逻辑
            positionInfo.rewards[msg.sender][token0] -= amountA;
            positionInfo.rewards[msg.sender][token1] -= amountB;
        }
        
    }
    
    function getTickLiquidityGross(uint256 poolId, int24 tick) public view returns(uint128) {
        return poolManager.tickLiquidityGross(poolId, tick);
    }
}