const { Contract, getAddress, isAddress, ZeroAddress } = require("ethers");
const { artifacts } = require("hardhat");
const { deployedAddress, runOnSepolia, walletSigner } = require("./sepolia");

function registryAddress() {
  const configured = process.env.REGISTRY_ADDRESS?.trim();
  const address = configured || deployedAddress("AllZKParamsRegistry");
  if (!isAddress(address) || getAddress(address) === ZeroAddress) {
    throw new Error("Expected a valid nonzero registry address. Check REGISTRY_ADDRESS or the saved Sepolia deployment.");
  }
  return getAddress(address);
}

function withRegistry(action) {
  return runOnSepolia(async provider => {
    const address = registryAddress();
    if (await provider.getCode(address) === "0x") {
      throw new Error(`No contract at ${address} on Sepolia. Check the registry deployment address.`);
    }
    const { abi } = await artifacts.readArtifact("AllZKParamsRegistry");
    const registry = new Contract(address, abi, walletSigner(provider));
    await action(registry);
  });
}

module.exports = { withRegistry };
