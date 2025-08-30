// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Test, console} from "forge-std/Test.sol";
import {GasPriceFeesHook} from "../src/GasPriceFeesHook.sol";
import {LPRebalanceRouter} from "../src/LPRebalanceRouter.sol";

import {Deployers} from "@uniswap/v4-core/test/utils/Deployers.sol";
import {ModifyLiquidityParams} from "@uniswap/v4-core/src/types/PoolOperation.sol";
import {IHooks} from "@uniswap/v4-core/src/interfaces/IHooks.sol";
import {BalanceDelta} from "@uniswap/v4-core/src/types/BalanceDelta.sol";
import {Currency} from "@uniswap/v4-core/src/types/Currency.sol";
import {CurrencyLibrary} from "@uniswap/v4-core/src/types/Currency.sol";
import {CurrencySettler} from "@uniswap/v4-core/test/utils/CurrencySettler.sol";
import {PoolKey} from "@uniswap/v4-core/src/types/PoolKey.sol";
import {IERC20Minimal} from "@uniswap/v4-core/src/interfaces/external/IERC20Minimal.sol";
import {Hooks} from "@uniswap/v4-core/src/libraries/Hooks.sol";
import {LPFeeLibrary} from "@uniswap/v4-core/src/libraries/LPFeeLibrary.sol";

contract LPRebalanceRouterTest is Test, Deployers {
    LPRebalanceRouter public router;
    GasPriceFeesHook public gasPriceFeesHook;
    PoolKey public poolKey;

    function setUp() public {
        deployFreshManagerAndRouters();

        router = new LPRebalanceRouter(manager);
        console.log("ROUTER:: ", address(router));

        (currency0, currency1) = deployAndMint2Currencies();

        approveCurrencies();
        deployHook();
        deployPool();
    }

    function test_addLiquidity() external {
        router.addLiquidity(
            poolKey,
            ModifyLiquidityParams({tickLower: -60, tickUpper: 60, liquidityDelta: 10 ether, salt: 0}),
            bytes("3334")
        );
    }

    function approveCurrencies() internal {
        IERC20Minimal(Currency.unwrap(currency0)).approve(address(router), type(uint256).max);
        IERC20Minimal(Currency.unwrap(currency1)).approve(address(router), type(uint256).max);
    }

    function deployHook() internal returns (GasPriceFeesHook hook) {
        uint160 flags = uint160(Hooks.BEFORE_SWAP_FLAG) | uint160(Hooks.AFTER_SWAP_FLAG)
            | uint160(Hooks.BEFORE_INITIALIZE_FLAG) | uint160(Hooks.AFTER_ADD_LIQUIDITY_FLAG)
            | uint160(Hooks.BEFORE_ADD_LIQUIDITY_FLAG);

        vm.txGasPrice(20 gwei);
        deployCodeTo("GasPriceFeesHook.sol", abi.encode(manager), address(flags));

        gasPriceFeesHook = GasPriceFeesHook(address(flags));

        return gasPriceFeesHook;
    }

    function deployPool() internal {
        (poolKey,) = initPool(currency0, currency1, gasPriceFeesHook, LPFeeLibrary.DYNAMIC_FEE_FLAG, SQRT_PRICE_1_1);

        IHooks hooks = IHooks(address(gasPriceFeesHook));
    }
}
