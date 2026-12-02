require("@nomicfoundation/hardhat-verify");
const { subtask } = require("hardhat/config");
const { TASK_COMPILE_SOLIDITY_GET_SOLC_BUILD, TASK_COMPILE_SOLIDITY_RUN_SOLCJS } = require("hardhat/builtin-tasks/task-names");

// Use the compiler pinned in package-lock.json, including on offline builds.
subtask(TASK_COMPILE_SOLIDITY_GET_SOLC_BUILD).setAction(async () => ({
  compilerPath: require.resolve("solc/soljson.js"),
  isSolcJs: true,
  version: "0.8.26",
  longVersion: require("solc").version().split(".Emscripten")[0],
}));

// Consume the pinned compiler output directly to avoid truncating large JSON over a pipe.
subtask(TASK_COMPILE_SOLIDITY_RUN_SOLCJS).setAction(async ({ input }) =>
  JSON.parse(require("solc").compile(JSON.stringify(input)))
);

module.exports = {
  solidity: "0.8.26",
  networks: {
    ...(process.env.SEPOLIA_RPC_URL && { sepolia: { url: process.env.SEPOLIA_RPC_URL, chainId: 11155111 } }),
    ...(process.env.MAINNET_RPC_URL && { mainnet: { url: process.env.MAINNET_RPC_URL, chainId: 1 } }),
  },
  etherscan: { apiKey: process.env.ETHERSCAN_API_KEY || "" },
};
