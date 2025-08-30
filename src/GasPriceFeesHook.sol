// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import {BaseHook} from "v4-periphery/src/utils/BaseHook.sol";
import {IPoolManager} from "v4-core/interfaces/IPoolManager.sol";
import {Hooks} from "v4-core/libraries/Hooks.sol";
import {PoolKey} from "v4-core/types/PoolKey.sol";
import {BalanceDelta} from "v4-core/types/BalanceDelta.sol";
import {LPFeeLibrary} from "v4-core/libraries/LPFeeLibrary.sol";
import {BeforeSwapDelta, BeforeSwapDeltaLibrary} from "v4-core/types/BeforeSwapDelta.sol";
import {SwapParams, ModifyLiquidityParams} from "v4-core/types/PoolOperation.sol";
import {BalanceDeltaLibrary} from "v4-core/types/BalanceDelta.sol";

import {console} from "forge-std/console.sol";

error DynamicFeesDisabled();

contract GasPriceFeesHook is BaseHook {
    using LPFeeLibrary for uint24;

    uint128 public movingAvgGasPrice;
    uint104 public movingAvgGasPriceCount; // how many times has the movingAvgGasPrice been updated

    uint24 public constant BASE_FEE = 5000; // 0.5%

    constructor(IPoolManager _poolManager) BaseHook(_poolManager) {
        updateMovingAverageGasPrice();
    }

    function getHookPermissions() public pure override returns (Hooks.Permissions memory) {
        return Hooks.Permissions({
            beforeInitialize: true,
            afterInitialize: false,
            beforeAddLiquidity: true,
            afterAddLiquidity: true,
            beforeRemoveLiquidity: false,
            afterRemoveLiquidity: false,
            beforeSwap: true,
            afterSwap: true,
            beforeDonate: false,
            afterDonate: false,
            beforeSwapReturnDelta: false,
            afterSwapReturnDelta: false,
            afterAddLiquidityReturnDelta: false,
            afterRemoveLiquidityReturnDelta: false
        });
    }

    function _beforeInitialize(address, PoolKey calldata key, uint160) internal pure override returns (bytes4) {
        if (!key.fee.isDynamicFee()) {
            revert DynamicFeesDisabled();
        }

        return this.beforeInitialize.selector;
    }

    function _beforeSwap(address, PoolKey calldata key, SwapParams calldata, bytes calldata)
        internal
        view
        override
        returns (bytes4, BeforeSwapDelta, uint24)
    {
        uint24 newFee = getFee();
        uint24 newFeeWithFlag = newFee | LPFeeLibrary.OVERRIDE_FEE_FLAG;

        return (this.beforeSwap.selector, BeforeSwapDeltaLibrary.ZERO_DELTA, newFeeWithFlag);
    }

    function _afterSwap(address, PoolKey calldata, SwapParams calldata, BalanceDelta, bytes calldata)
        internal
        override
        returns (bytes4, int128)
    {
        updateMovingAverageGasPrice();
        return (this.afterSwap.selector, 0);
    }

    function updateMovingAverageGasPrice() internal {
        uint128 gasPrice = uint128(tx.gasprice);
        movingAvgGasPrice = ((movingAvgGasPrice * movingAvgGasPriceCount) + gasPrice) / (movingAvgGasPriceCount + 1);
        movingAvgGasPriceCount++;
    }

    function getFee() public view returns (uint24) {
        uint128 currentGasPrice = uint128(tx.gasprice);

        if (currentGasPrice > (movingAvgGasPrice * 115) / 100) {
            return BASE_FEE / 2;
        }

        if (currentGasPrice < (movingAvgGasPrice * 85) / 100) {
            return BASE_FEE * 2;
        }

        return BASE_FEE;
    }

    function _afterAddLiquidity(
        address sender,
        PoolKey calldata key,
        ModifyLiquidityParams calldata params,
        BalanceDelta delta,
        BalanceDelta feesAccrued,
        bytes calldata hookData
    ) internal override returns (bytes4, BalanceDelta) {
        console.log("Hook's afterAddLiquidity");
        console.log("SENDER:: ", sender);

        return (this.afterAddLiquidity.selector, BalanceDeltaLibrary.ZERO_DELTA);
    }

    function _beforeAddLiquidity(
        address sender,
        PoolKey calldata key,
        ModifyLiquidityParams calldata params,
        bytes calldata hookData
    ) internal override returns (bytes4) {
        console.log("Hook's beforeAddLiquidity");
        console.log("SENDER:: ", sender);

        return this.beforeAddLiquidity.selector;
    }
}
