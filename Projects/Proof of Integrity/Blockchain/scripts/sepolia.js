const { ContractFactory, JsonRpcProvider, Wallet, isAddress } = require("ethers");
const fs = require("node:fs");
const path = require("node:path");
const { randomUUID } = require("node:crypto");
// The explorer task must use the same Sepolia RPC as the deployment wallet.
if (require.main === module && process.env.SEPOLIA_RPC_URL) process.env.HARDHAT_NETWORK = "sepolia";
const { artifacts, run } = require("hardhat");
const deploymentDirectory = path.resolve(__dirname, "../deployments/sepolia");

async function deploy(name, signer, directory = deploymentDirectory) {
  fs.mkdirSync(directory, { recursive: true });
  const { abi, bytecode } = await artifacts.readArtifact(name);
  const contract = await new ContractFactory(abi, bytecode, signer).deploy();
  console.log(`${name} transaction ${contract.deploymentTransaction().hash}`);
  await contract.waitForDeployment();
  const address = await contract.getAddress();
  const file = path.join(directory, `${name}.json`);
  const temp = `${file}.${randomUUID()}.tmp`;
  const record = { address, transactionHash: contract.deploymentTransaction().hash };
  console.log(`${name} address ${address}`);
  fs.writeFileSync(temp, JSON.stringify(record, null, 2) + "\n");
  fs.renameSync(temp, file);
  console.log(`Saved deployment to ${file}`);
  return contract;
}

function deployCommand(name) {
  return name === "AllZKParamsRegistry" ? "deploy:registry" : "deploy:verifier";
}

function deployedAddress(name, directory = deploymentDirectory, command = deployCommand(name)) {
  const file = path.join(directory, `${name}.json`);
  if (!fs.existsSync(file)) throw new Error(`Missing ${file}. Expected a deployment record from npm run ${command}.`);
  const { address } = JSON.parse(fs.readFileSync(file, "utf8"));
  if (!isAddress(address)) throw new Error(`Invalid contract address in ${file}.`);
  return address;
}

async function deployAndVerify(name, provider, verifyOnly, directory = deploymentDirectory, runTask = run) {
  if (!process.env.ETHERSCAN_API_KEY) throw new Error("Set ETHERSCAN_API_KEY for contract source verification.");
  let address;
  if (verifyOnly) {
    address = deployedAddress(name, directory);
  } else {
    const contract = await deploy(name, walletSigner(provider), directory);
    address = await contract.getAddress();
    console.log("Waiting for five confirmations before Etherscan verification.");
    await contract.deploymentTransaction().wait(5);
  }
  try {
    await runTask("verify:etherscan", { address, contract: `contracts/${name}.sol:${name}` });
  } catch (error) {
    console.error(`Retry verification for ${address} with npm run ${deployCommand(name)} -- --verify-only`);
    throw error;
  }
}

function walletSigner(provider, variable = "SEPOLIA_PRIVATE_KEY") {
  const key = process.env[variable];
  if (!/^(0x)?[0-9a-f]{64}$/i.test(key || "")) throw new Error(`Set ${variable}.`);
  return new Wallet(key, provider);
}

async function checkChainId(provider, chainIdExpected, network, urlVariable) {
  for (let attempt = 1; attempt <= 3; attempt++) {
    let chainId;
    try {
      chainId = await provider.send("eth_chainId", []);
    } catch (error) {
      const code = error.code;
      const transient = ["ETIMEDOUT", "TIMEOUT", "ECONNRESET", "EAI_AGAIN"].includes(code);
      if (!transient || attempt === 3) {
        throw new Error(`${network} RPC chain-ID check failed (${code || "RPC error"}). Check ${urlVariable} and connectivity. No transaction was submitted.`);
      }
      console.warn(`${network} RPC chain-ID check failed (${code}); retrying (${attempt + 1}/3).`);
      await new Promise(resolve => setTimeout(resolve, 1000 * attempt));
      continue;
    }
    if (BigInt(chainId) !== chainIdExpected) throw new Error(`${urlVariable} must point to ${network} (chain ID ${chainIdExpected}).`);
    return;
  }
}

async function runOnSepolia(action) {
  const url = process.env.SEPOLIA_RPC_URL;
  if (!url) throw new Error("Set SEPOLIA_RPC_URL.");
  const provider = new JsonRpcProvider(url, 11155111);
  try {
    await checkChainId(provider, 11155111n, "Sepolia", "SEPOLIA_RPC_URL");
    await action(provider);
  } finally {
    provider.destroy();
  }
}

function reportError(error) {
  console.error(error.code ? `Sepolia operation failed (${error.code}).` : error.message);
  process.exitCode = 1;
}

if (require.main === module) {
  runOnSepolia(async provider => {
    const options = process.argv.slice(3);
    const verifyOnly = options.length === 1 && options[0] === "--verify-only";
    if (options.length && !verifyOnly) throw new Error("Unknown deployment option. Use --verify-only to retry.");
    switch (process.argv[2]) {
      case "check-rpc": return console.log("Connected to Sepolia (11155111).");
      case "deploy-registry": return deployAndVerify("AllZKParamsRegistry", provider, verifyOnly);
      case "deploy-verifier": return deployAndVerify("Groth16Verifier", provider, verifyOnly);
      default: throw new Error("Choose check-rpc, deploy-registry or deploy-verifier.");
    }
  }).catch(reportError);
}

module.exports = { checkChainId, deploy, deployedAddress, deployAndVerify, runOnSepolia, walletSigner, reportError };
