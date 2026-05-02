pragma solidity =0.6.6;

import '../libraries/OpenCoinLibrary.sol';

contract OpenCoinLibraryHarness {
    function pairFor(address factory, address tokenA, address tokenB) external view returns (address pair) {
        return OpenCoinLibrary.pairFor(factory, tokenA, tokenB);
    }
}

contract InitCodeHashFactoryStub {
    bytes32 public INIT_CODE_PAIR_HASH;

    constructor(bytes32 _initCodePairHash) public {
        INIT_CODE_PAIR_HASH = _initCodePairHash;
    }
}
