// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../contracts/swap-core/interfaces/IOpenCoinFactory.sol";
import "../contracts/swap-core/interfaces/IOpenCoinPair.sol";

contract OpenCoinFactoryTest is Test {
    address private constant TOKEN_A = 0x1000000000000000000000000000000000000000;
    address private constant TOKEN_B = 0x2000000000000000000000000000000000000000;

    IOpenCoinFactory private factory;

    function setUp() public {
        factory = IOpenCoinFactory(_deploy("contracts/swap-core/OpenCoinFactory.sol:OpenCoinFactory", abi.encode(address(this))));
    }

    function testCreatePairStoresPairInBothTokenOrders() public {
        address pairAddress = factory.createPair(TOKEN_A, TOKEN_B);

        assertTrue(pairAddress != address(0), "pair not created");
        assertEq(factory.getPair(TOKEN_A, TOKEN_B), pairAddress, "forward pair mismatch");
        assertEq(factory.getPair(TOKEN_B, TOKEN_A), pairAddress, "reverse pair mismatch");
        assertEq(factory.allPairs(0), pairAddress, "allPairs mismatch");
        assertEq(factory.allPairsLength(), 1, "allPairs length mismatch");

        IOpenCoinPair pair = IOpenCoinPair(pairAddress);
        assertEq(pair.factory(), address(factory), "pair factory mismatch");
        assertEq(pair.token0(), TOKEN_A, "token0 mismatch");
        assertEq(pair.token1(), TOKEN_B, "token1 mismatch");
    }

    function testCreatePairRevertsForDuplicatePair() public {
        factory.createPair(TOKEN_A, TOKEN_B);

        vm.expectRevert(bytes("OpenCoin: PAIR_EXISTS"));
        factory.createPair(TOKEN_A, TOKEN_B);
    }

    function testSetFeeToRequiresFeeToSetter() public {
        address feeTo = address(0xBEEF);

        vm.prank(address(0xCAFE));
        vm.expectRevert(bytes("OpenCoin: FORBIDDEN"));
        factory.setFeeTo(feeTo);

        factory.setFeeTo(feeTo);
        assertEq(factory.feeTo(), feeTo, "feeTo mismatch");
    }

    function testInitCodePairHashMatchesOpenCoinPairCreationCode() public view {
        bytes32 expectedHash = keccak256(vm.getCode("contracts/swap-core/OpenCoinPair.sol:OpenCoinPair"));

        assertEq(factory.INIT_CODE_PAIR_HASH(), expectedHash, "init code hash mismatch");
    }

    function _deploy(string memory artifactPath, bytes memory args) private returns (address deployed) {
        bytes memory bytecode = abi.encodePacked(vm.getCode(artifactPath), args);

        assembly {
            deployed := create(0, add(bytecode, 32), mload(bytecode))
        }

        require(deployed != address(0), "deploy failed");
    }
}
