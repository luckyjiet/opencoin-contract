pragma solidity =0.5.16;

import '../OpenCoinERC20.sol';

contract ERC20 is OpenCoinERC20 {
    constructor(uint _totalSupply) public {
        _mint(msg.sender, _totalSupply);
    }
}
