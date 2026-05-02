import "@nomicfoundation/hardhat-foundry";
import type { HardhatUserConfig } from "hardhat/config";
import "@nomicfoundation/hardhat-toolbox";
import "hardhat-abi-exporter";
import * as dotenv from "dotenv";
dotenv.config();
import "hardhat-contract-sizer";
import "hardhat-gas-reporter";
import "@typechain/hardhat";

const accounts =
  process.env.PRIVATE_KEY !== undefined ? [process.env.PRIVATE_KEY] : [];

const outputSelection = {
  '*': {
    '*': [
      'abi',
      'evm.bytecode',
      'evm.deployedBytecode',
      'evm.methodIdentifiers',
      'metadata',
      'storageLayout'  // 用于升级验证
    ],
    '': ['ast']  // 源代码 AST
  },
};

const config: HardhatUserConfig = {
  // 编译配置
  solidity: {
    compilers: [
      {
        version: "0.8.28",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
          viaIR: true,
          outputSelection,
        },
      },
      {
        version: "0.5.16",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
        },
      },
      {
        version: "0.6.6",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
        },
      },
    ],
  },

  // 设置单个测试用例的最大执行时间
  mocha: {
    timeout: 10 * 60 * 1000,
  },

  // 网络配置
  networks: {
    bsc: {
      url: process.env.BSC_RPC_URL || "https://bsc.drpc.org",
      accounts,
      chainId: 56,
    },
    bscTest: {
      url: process.env.BSC_TEST_RPC_URL || "https://bsc-testnet-rpc.publicnode.com",
      accounts,
      chainId: 97,
    },
  },

  // gas报告配置
  gasReporter: {
    currency: "USDT",
    enabled: !!process.env.REPORT_GAS,
  },

  // 合约大小报告配置
  contractSizer: {
    alphaSort: true,
    disambiguatePaths: false,
    runOnCompile: true,
    strict: false,
    only: [],
  },

  // ABI导出配置
  abiExporter: {
    path: "./abis",
    runOnCompile: true,
    clear: true,
    flat: false,
    pretty: false,
    except: ["lib"],
  },

  // 合约验证配置
  etherscan: {
    apiKey: process.env.ETHERSCAN_API_KEY as string,
  },

  // 覆盖配置
  paths: {
    sources: "./contracts",
    tests: "./test",
    cache: "./cache",
    artifacts: "./artifacts",
  },

  // typechain配置
  typechain: {
    outDir: "typechain-types",
    target: "ethers-v6",
  },
};

export default config;
