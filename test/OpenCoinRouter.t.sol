// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../contracts/swap-core/interfaces/IOpenCoinCallee.sol";
import "../contracts/swap-core/interfaces/IOpenCoinFactory.sol";
import "../contracts/swap-core/interfaces/IOpenCoinPair.sol";
import "../contracts/swap-periphery/interfaces/IOpenCoinRouter02.sol";

interface ITestERC20 {
    function approve(address spender, uint256 value) external returns (bool);
    function transfer(address to, uint256 value) external returns (bool);
    function balanceOf(address owner) external view returns (uint256);
}

contract OpenCoinRouterTest is Test {
    IOpenCoinFactory private factory;
    IOpenCoinRouter02 private router;
    address private weth;
    ITestERC20 private tokenA;
    ITestERC20 private tokenB;

    function setUp() public {
        vm.deal(address(this), 1_000 ether);

        factory = IOpenCoinFactory(_deploy("contracts/swap-core/OpenCoinFactory.sol:OpenCoinFactory", abi.encode(address(this))));
        weth = _deploy("contracts/swap-periphery/test/WETH9.sol:WETH9", "");
        router = IOpenCoinRouter02(_deploy("contracts/swap-periphery/OpenCoinRouter.sol:OpenCoinRouter", abi.encode(address(factory), weth)));
        tokenA = ITestERC20(_deploy("contracts/swap-periphery/test/ERC20.sol:ERC20", abi.encode(1000 ether)));
        tokenB = ITestERC20(_deploy("contracts/swap-periphery/test/ERC20.sol:ERC20", abi.encode(1000 ether)));
    }

    receive() external payable {}

    function testConstructorStoresFactoryAndWETH() public view {
        assertEq(router.factory(), address(factory), "factory mismatch");
        assertEq(router.WETH(), weth, "WETH mismatch");
    }

    function testAddLiquidityCreatesPairAndInitializesReserves() public {
        uint256 amountA = 10 ether;
        uint256 amountB = 40 ether;

        address pairAddress = _addERC20Liquidity(amountA, amountB);

        assertTrue(pairAddress != address(0), "pair not created");
        assertEq(factory.allPairsLength(), 1, "allPairs length mismatch");
        assertEq(pairAddress, _pairFor(address(factory), address(tokenA), address(tokenB)), "pairFor mismatch");

        IOpenCoinPair pair = IOpenCoinPair(pairAddress);
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        if (pair.token0() == address(tokenA)) {
            assertEq(uint256(reserve0), amountA, "reserve0 tokenA mismatch");
            assertEq(uint256(reserve1), amountB, "reserve1 tokenB mismatch");
        } else {
            assertEq(uint256(reserve0), amountB, "reserve0 tokenB mismatch");
            assertEq(uint256(reserve1), amountA, "reserve1 tokenA mismatch");
        }
        assertGt(pair.balanceOf(address(this)), 0, "liquidity not minted");
    }

    function testRemoveLiquidityReturnsERC20Tokens() public {
        address pairAddress = _addERC20Liquidity(10 ether, 40 ether);
        IOpenCoinPair pair = IOpenCoinPair(pairAddress);
        uint256 liquidity = pair.balanceOf(address(this));
        uint256 tokenABefore = tokenA.balanceOf(address(this));
        uint256 tokenBBefore = tokenB.balanceOf(address(this));

        assertTrue(pair.approve(address(router), liquidity), "pair approve failed");
        router.removeLiquidity(
            address(tokenA),
            address(tokenB),
            liquidity,
            0,
            0,
            address(this),
            type(uint256).max
        );

        assertEq(pair.balanceOf(address(this)), 0, "LP balance not burned");
        assertGt(tokenA.balanceOf(address(this)), tokenABefore, "tokenA not returned");
        assertGt(tokenB.balanceOf(address(this)), tokenBBefore, "tokenB not returned");
    }

    function testAddAndRemoveLiquidityETHUsesNativeToken() public {
        address pairAddress = _addETHLiquidity(50 ether, 10 ether);
        IOpenCoinPair pair = IOpenCoinPair(pairAddress);
        uint256 liquidity = pair.balanceOf(address(this));
        uint256 tokenBefore = tokenA.balanceOf(address(this));
        uint256 ethBefore = address(this).balance;

        assertTrue(pair.approve(address(router), liquidity), "pair approve failed");
        router.removeLiquidityETH(
            address(tokenA),
            liquidity,
            0,
            0,
            address(this),
            type(uint256).max
        );

        assertEq(pair.balanceOf(address(this)), 0, "LP balance not burned");
        assertGt(tokenA.balanceOf(address(this)), tokenBefore, "token not returned");
        assertGt(address(this).balance, ethBefore, "ETH not returned");
    }

    function testSwapExactTokensForTokensTradesERC20() public {
        _addERC20Liquidity(100 ether, 100 ether);
        uint256 amountIn = 1 ether;
        address[] memory path = _path(address(tokenA), address(tokenB));
        uint256[] memory expectedAmounts = router.getAmountsOut(amountIn, path);
        uint256 tokenBBefore = tokenB.balanceOf(address(this));

        assertTrue(tokenA.approve(address(router), amountIn), "tokenA approve failed");
        router.swapExactTokensForTokens(
            amountIn,
            0,
            path,
            address(this),
            type(uint256).max
        );

        assertEq(tokenB.balanceOf(address(this)) - tokenBBefore, expectedAmounts[1], "tokenB output mismatch");
    }

    function testSwapExactETHForTokensUsesNativeTokenInput() public {
        _addETHLiquidity(100 ether, 10 ether);
        uint256 amountIn = 1 ether;
        address[] memory path = _path(weth, address(tokenA));
        uint256[] memory expectedAmounts = router.getAmountsOut(amountIn, path);
        uint256 tokenBefore = tokenA.balanceOf(address(this));

        router.swapExactETHForTokens{value: amountIn}(
            0,
            path,
            address(this),
            type(uint256).max
        );

        assertEq(tokenA.balanceOf(address(this)) - tokenBefore, expectedAmounts[1], "token output mismatch");
    }

    function testSwapExactTokensForETHUsesNativeTokenOutput() public {
        _addETHLiquidity(100 ether, 10 ether);
        uint256 amountIn = 1 ether;
        address[] memory path = _path(address(tokenA), weth);
        uint256[] memory expectedAmounts = router.getAmountsOut(amountIn, path);
        uint256 ethBefore = address(this).balance;

        assertTrue(tokenA.approve(address(router), amountIn), "tokenA approve failed");
        router.swapExactTokensForETH(
            amountIn,
            0,
            path,
            address(this),
            type(uint256).max
        );

        assertEq(address(this).balance - ethBefore, expectedAmounts[1], "ETH output mismatch");
    }

    function testFlashSwapBorrowsAndRepaysToken() public {
        address pairAddress = _addERC20Liquidity(100 ether, 100 ether);
        IOpenCoinPair pair = IOpenCoinPair(pairAddress);
        (uint112 reserve0Before, uint112 reserve1Before,) = pair.getReserves();
        address borrowToken = pair.token0();
        uint256 amountOut = 1 ether;
        uint256 repayAmount = (amountOut * 1000) / 997 + 1;
        uint256 fee = repayAmount - amountOut;
        OpenCoinFlashBorrower borrower = new OpenCoinFlashBorrower();

        assertTrue(ITestERC20(borrowToken).transfer(address(borrower), fee), "fee pre-fund failed");
        pair.swap(amountOut, 0, address(borrower), abi.encode(borrowToken, repayAmount, address(this)));

        (uint112 reserve0After, uint112 reserve1After,) = pair.getReserves();
        assertEq(uint256(reserve0After), uint256(reserve0Before) + fee, "borrow token reserve mismatch");
        assertEq(uint256(reserve1After), uint256(reserve1Before), "other reserve mismatch");
        assertEq(borrower.lastPair(), pairAddress, "callback pair mismatch");
        assertEq(borrower.lastSender(), address(this), "callback sender mismatch");
        assertEq(borrower.lastAmount0(), amountOut, "callback amount0 mismatch");
        assertEq(borrower.lastAmount1(), 0, "callback amount1 mismatch");
    }

    function _addERC20Liquidity(uint256 amountA, uint256 amountB) private returns (address pairAddress) {
        assertTrue(tokenA.approve(address(router), amountA), "tokenA approve failed");
        assertTrue(tokenB.approve(address(router), amountB), "tokenB approve failed");

        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            amountA,
            amountB,
            0,
            0,
            address(this),
            type(uint256).max
        );

        pairAddress = factory.getPair(address(tokenA), address(tokenB));
    }

    function _addETHLiquidity(uint256 amountToken, uint256 amountETH) private returns (address pairAddress) {
        assertTrue(tokenA.approve(address(router), amountToken), "tokenA approve failed");

        router.addLiquidityETH{value: amountETH}(
            address(tokenA),
            amountToken,
            0,
            0,
            address(this),
            type(uint256).max
        );

        pairAddress = factory.getPair(address(tokenA), weth);
        assertTrue(pairAddress != address(0), "ETH pair not created");
    }

    function _path(address tokenIn, address tokenOut) private pure returns (address[] memory path) {
        path = new address[](2);
        path[0] = tokenIn;
        path[1] = tokenOut;
    }

    function _pairFor(address factoryAddress, address tokenAAddress, address tokenBAddress) private view returns (address) {
        (address token0, address token1) = tokenAAddress < tokenBAddress
            ? (tokenAAddress, tokenBAddress)
            : (tokenBAddress, tokenAAddress);
        bytes32 salt = keccak256(abi.encodePacked(token0, token1));
        return address(uint160(uint256(keccak256(abi.encodePacked(
            hex"ff",
            factoryAddress,
            salt,
            IOpenCoinFactory(factoryAddress).INIT_CODE_PAIR_HASH()
        )))));
    }

    function _deploy(string memory artifactPath, bytes memory args) private returns (address deployed) {
        bytes memory bytecode = abi.encodePacked(vm.getCode(artifactPath), args);

        assembly {
            deployed := create(0, add(bytecode, 32), mload(bytecode))
        }

        require(deployed != address(0), "deploy failed");
    }
}

contract OpenCoinFlashBorrower is IOpenCoinCallee {
    address public lastPair;
    address public lastSender;
    uint256 public lastAmount0;
    uint256 public lastAmount1;

    function openCoinCall(address sender, uint256 amount0, uint256 amount1, bytes calldata data) external override {
        (address repayToken, uint256 repayAmount, address expectedSender) = abi.decode(data, (address, uint256, address));

        require(sender == expectedSender, "unexpected sender");
        require(amount0 > 0 || amount1 > 0, "nothing borrowed");

        lastPair = msg.sender;
        lastSender = sender;
        lastAmount0 = amount0;
        lastAmount1 = amount1;

        require(ITestERC20(repayToken).transfer(msg.sender, repayAmount), "repay failed");
    }
}
