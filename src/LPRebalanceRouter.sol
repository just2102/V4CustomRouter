// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.26;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IPoolManager} from "@uniswap/v4-core/src/interfaces/IPoolManager.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {ModifyLiquidityParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {BalanceDelta} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {Currency, CurrencyLibrary} from "v4-core/types/Currency.sol";
import {CurrencySettler} from "@uniswap/v4-core/test/utils/CurrencySettler.sol";
import {TransientStateLibrary} from "v4-core/libraries/TransientStateLibrary.sol";

import {console} from "forge-std/console.sol";

contract LPRebalanceRouter is Ownable {
    IPoolManager public manager;

    using CurrencyLibrary for Currency;
    using CurrencySettler for Currency;
    using TransientStateLibrary for IPoolManager;

    event LiquidityAdded(PoolKey key, ModifyLiquidityParams params, bytes hookData, address indexed sender);

    struct CallbackData {
        address sender;
        ModifyLiquidityParams params;
        PoolKey key;
        bytes hookData;
    }

    error CallerNotManager();

    constructor(IPoolManager _manager) Ownable(msg.sender) {
        manager = _manager;
    }

    function addLiquidity(PoolKey memory key, ModifyLiquidityParams memory params, bytes calldata hookData)
        external
        payable
    {
        (BalanceDelta callerDelta, BalanceDelta feesAccrued) = abi.decode(
            manager.unlock(abi.encode(CallbackData(msg.sender, params, key, hookData))), (BalanceDelta, BalanceDelta)
        );

        emit LiquidityAdded(key, params, hookData, msg.sender);
    }

    function unlockCallback(bytes calldata rawData) external returns (bytes memory) {
        if (msg.sender != address(manager)) revert CallerNotManager();
        CallbackData memory data = abi.decode(rawData, (CallbackData));

        // here we can implement custom logic
        // before or after calling the manager.modifyLiquidity.
        // the current implementation does not change the usual Uni flow

        // Call modifyLiquidity on the PM
        (BalanceDelta callerDelta, BalanceDelta feesAccrued) =
            manager.modifyLiquidity(data.key, data.params, data.hookData);

        settleCurrencies(data.key, data.sender);

        return abi.encode(callerDelta, feesAccrued);
    }

    function settleCurrencies(PoolKey memory key, address sender) internal {
        int256 deltaAfter0 = manager.currencyDelta(address(this), key.currency0);
        int256 deltaAfter1 = manager.currencyDelta(address(this), key.currency1);

        if (deltaAfter0 < 0) {
            key.currency0.settle(manager, sender, uint256(-deltaAfter0), false);
        }
        if (deltaAfter1 < 0) {
            key.currency1.settle(manager, sender, uint256(-deltaAfter1), false);
        }

        if (deltaAfter0 > 0) {
            key.currency0.take(manager, sender, uint256(deltaAfter0), false);
        }
        if (deltaAfter1 > 0) {
            key.currency1.take(manager, sender, uint256(deltaAfter1), false);
        }
    }
}
