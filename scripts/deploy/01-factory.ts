import { ethers, network } from "hardhat";
import contractInfo from "../../contractInfo.json";
import config from "../../config.json";
import fs from "fs";

type NetworkConfig = {
  feeToSetter?: string;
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

function resolveConfiguredAddress(raw: unknown, label: string, deployerAddress: string): string {
  if (raw === undefined || raw === null) {
    return deployerAddress;
  }
  if (typeof raw !== "string") {
    throw new Error(`${label} must be string`);
  }

  const value = raw.trim();
  if (value === "") {
    return deployerAddress;
  }
  return requireAddress(value, label);
}

async function main() {
  const [deployer] = await ethers.getSigners();
  const networkName = network.name;
  const configByNetwork = config as Record<string, NetworkConfig>;
  const networkConfig = configByNetwork[networkName] || {};

  const feeToSetter = resolveConfiguredAddress(
    networkConfig.feeToSetter,
    `feeToSetter for network: ${networkName}`,
    deployer.address
  );

  console.log("Deployer address:", deployer.address);
  console.log(
    "Deployer balance:",
    ethers.formatEther(await ethers.provider.getBalance(deployer.address)),
    "ETH"
  );
  console.log("\n--- Deploying OpenCoinFactory ---");
  console.log("Network:", networkName);
  console.log("feeToSetter:", feeToSetter);

  const Factory = await ethers.getContractFactory("OpenCoinFactory");
  const factory = await Factory.deploy(feeToSetter);
  await factory.waitForDeployment();
  const factoryAddress = await factory.getAddress();

  const contractInfoByNetwork = contractInfo as Record<string, Record<string, string>>;
  const contractInfoData = contractInfoByNetwork[networkName] || {};
  contractInfoData.OpenCoinFactory = factoryAddress;
  contractInfoByNetwork[networkName] = contractInfoData;
  fs.writeFileSync("contractInfo.json", JSON.stringify(contractInfoByNetwork, null, 2));

  console.log("[DEPLOYED] OpenCoinFactory:", factoryAddress);
  console.log("contractInfo.json updated for network:", networkName);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
