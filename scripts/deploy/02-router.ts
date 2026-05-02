import { ethers, network } from "hardhat";
import contractInfo from "../../contractInfo.json";
import config from "../../config.json";
import fs from "fs";

type NetworkConfig = {
  weth?: string;
};

function requireString(raw: unknown, label: string): string {
  if (typeof raw !== "string" || raw.trim() === "") {
    throw new Error(`${label} not configured`);
  }
  return raw.trim();
}

function requireAddress(raw: unknown, label: string): string {
  const address = ethers.getAddress(requireString(raw, label));
  if (address === ethers.ZeroAddress) {
    throw new Error(`${label} cannot be zero address`);
  }
  return address;
}

async function resolveWeth(networkName: string, wethRaw: unknown, contractInfoData: Record<string, string>) {
  if (wethRaw !== undefined && wethRaw !== null && typeof wethRaw !== "string") {
    throw new Error(`weth for network: ${networkName} must be string`);
  }

  const weth = typeof wethRaw === "string" ? wethRaw.trim() : "";

  if (weth === "") {
    const WETH = await ethers.getContractFactory("WETH9");
    const wethContract = await WETH.deploy();
    await wethContract.waitForDeployment();
    const wethAddress = await wethContract.getAddress();
    contractInfoData.OpenCoinWETH = wethAddress;
    console.log("[DEPLOYED] OpenCoinWETH:", wethAddress);
    return wethAddress;
  }

  const wethAddress = requireAddress(weth, `weth for network: ${networkName}`);
  console.log("[SKIP] Using configured WETH:", wethAddress);
  return wethAddress;
}

async function main() {
  const [deployer] = await ethers.getSigners();
  const networkName = network.name;
  const configByNetwork = config as Record<string, NetworkConfig>;
  const networkConfig = configByNetwork[networkName] || {};

  const contractInfoByNetwork = contractInfo as Record<string, Record<string, string>>;
  const contractInfoData = contractInfoByNetwork[networkName] || {};
  const factoryAddress = requireAddress(
    contractInfoData.OpenCoinFactory,
    `OpenCoinFactory in contractInfo.json for network: ${networkName}`
  );

  console.log("Deployer address:", deployer.address);
  console.log(
    "Deployer balance:",
    ethers.formatEther(await ethers.provider.getBalance(deployer.address)),
    "ETH"
  );
  console.log("\n--- Deploying OpenCoinRouter ---");
  console.log("Network:", networkName);
  console.log("factory:", factoryAddress);
  const wethAddress = await resolveWeth(networkName, networkConfig.weth, contractInfoData);

  const Router = await ethers.getContractFactory("OpenCoinRouter");
  const router = await Router.deploy(factoryAddress, wethAddress);
  await router.waitForDeployment();
  const routerAddress = await router.getAddress();

  contractInfoData.OpenCoinRouter = routerAddress;
  contractInfoByNetwork[networkName] = contractInfoData;
  fs.writeFileSync("contractInfo.json", JSON.stringify(contractInfoByNetwork, null, 2));

  console.log("[DEPLOYED] OpenCoinRouter:", routerAddress);
  console.log("contractInfo.json updated for network:", networkName);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
