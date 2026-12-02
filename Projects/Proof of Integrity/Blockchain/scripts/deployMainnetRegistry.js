const path = require("node:path");
const { FetchRequest, JsonRpcProvider } = require("ethers");
if (process.env.MAINNET_RPC_URL) process.env.HARDHAT_NETWORK = "mainnet";
const { checkChainId, deploy, deployedAddress, walletSigner } = require("./sepolia");
const { run } = require("hardhat");

async function main(args) {
  const checkOnly = args.length === 1 && args[0] === "--check-rpc";
  const verifyOnly = args.length === 1 && args[0] === "--verify-only";
  if (args.length && !checkOnly && !verifyOnly) throw new Error("Usage: npm run deploy:registry:mainnet -- [--check-rpc | --verify-only]");
  const url = process.env.MAINNET_RPC_URL;
  if (!url) throw new Error("Set MAINNET_RPC_URL.");
  const request = new FetchRequest(url);
  if (checkOnly) request.timeout = 10000;
  const provider = new JsonRpcProvider(request, 1, { batchMaxCount: 1, staticNetwork: true });
  try {
    await checkChainId(provider, 1n, "Ethereum mainnet", "MAINNET_RPC_URL");
    console.log("Connected to Ethereum mainnet (chain ID 1).");
    if (checkOnly) return;
    const directory = path.resolve(__dirname, "../deployments/mainnet");
    const name = "AllZKParamsRegistry";
    if (!verifyOnly) {
      const contract = await deploy(name, walletSigner(provider, "MAINNET_PRIVATE_KEY"), directory);
      if (!process.env.ETHERSCAN_API_KEY) {
        console.log("Set ETHERSCAN_API_KEY and run npm run verify:registry:mainnet for source verification.");
        return;
      }
      console.log("Waiting for five confirmations before Etherscan verification.");
      await contract.deploymentTransaction().wait(5);
    }
    if (!process.env.ETHERSCAN_API_KEY) throw new Error("Set ETHERSCAN_API_KEY for source verification.");
    const address = deployedAddress(name, directory, "deploy:registry:mainnet");
    try {
      await run("verify:etherscan", { address, contract: `contracts/${name}.sol:${name}` });
    } catch (error) {
      console.error(`Retry verification for ${address} with npm run verify:registry:mainnet`);
      throw error;
    }
  } finally {
    provider.destroy();
  }
}

main(process.argv.slice(2)).catch(error => {
  console.error(error.code ? `Mainnet operation failed (${error.code}).` : error.message);
  process.exitCode = 1;
});
