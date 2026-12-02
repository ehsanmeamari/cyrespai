# Logistic regression verifier on Sepolia

`Groth16Verifier` verifies proofs generated from this project's logistic regression circuit. Its 21 public signals are the prediction, credit score, category, and 18 customer features in circuit order.

The circuit computes the displayed credit score using an integer-division witness hint. The constraints do not enforce that division, so a valid proof alone cannot establish that the displayed credit score is correct.

## Test locally

Use Node.js 22.13 or newer and run these commands from the repository root:

```sh
npm ci
npm test
```

The tests deploy the verifier on Hardhat, check a proof for `input.json`, and confirm that changing the prediction invalidates the proof.

## Deploy and verify on Sepolia

Copy `.env.example` to `.env`. Set `SEPOLIA_RPC_URL`, `SEPOLIA_PRIVATE_KEY` for a wallet funded with Sepolia ETH, and `ETHERSCAN_API_KEY`.

```sh
npm run check:rpc
npm run deploy:verifier
```

The read-only RPC check confirms chain ID 11155111 and retries transient connection failures. The deployment command saves the confirmed address and transaction hash in `deployments/sepolia/Groth16Verifier.json`. After five confirmations it submits the Solidity source to Sepolia Etherscan. To retry source verification using the saved address, run:

```sh
npm run deploy:verifier -- --verify-only
```

The retry requires the RPC URL and Etherscan API key and sends no transaction.

## Rebuild from the circuit

The included Solidity verifier and test proof share a development proving key. Retain its matching final key and WASM to generate new proofs for the same verifier. With Circom 2, snarkjs and Python 3 installed, `bash build.sh` replaces the local setup artifacts, builds a fresh key, verifies the sample proof and exports the matching verifier and fixture. Run `npm test` and deploy that new verifier for proofs from the new setup.

## Verification key registry

### Deploy the registry on Ethereum mainnet

Install dependencies with `npm ci`. In your local `.env`, set `MAINNET_RPC_URL`
to an Ethereum mainnet RPC endpoint and `MAINNET_PRIVATE_KEY` to the signing key
of a wallet funded with ETH for gas. This wallet receives the owner, `verifyKeyAdmin`, and
`hashAdmin` roles. Keep the signing key private.

```sh
npm run check:rpc:mainnet
npm run deploy:registry:mainnet
```

The read-only check retries temporary connection failures and needs only the RPC URL.
If it repeatedly reports `ECONNRESET`, check connectivity to your RPC provider
or set `MAINNET_RPC_URL` to another Ethereum mainnet endpoint and repeat the check.

The command compiles the contract, checks chain ID 1, and broadcasts a deployment
transaction. After confirmation it saves the address and transaction hash in
`deployments/mainnet/AllZKParamsRegistry.json`. Each successful run deploys a
new registry and replaces that file.

With `ETHERSCAN_API_KEY` set, the deploy command also verifies the source on
Etherscan after five confirmations. To verify an existing deployment, set
`MAINNET_RPC_URL` and `ETHERSCAN_API_KEY`, then run `npm run verify:registry:mainnet`.
This reads the saved mainnet address and requires no signing key or gas.

### Deploy and use the registry on Sepolia

Run `npm run deploy:registry` to deploy the lookup contract on Sepolia and verify its
source on Etherscan. Set `SEPOLIA_RPC_URL`, `SEPOLIA_PRIVATE_KEY`, and `ETHERSCAN_API_KEY`
in `.env`. The deployer saves the address in `deployments/sepolia/AllZKParamsRegistry.json`
and waits for five confirmations before verification. To retry verification using
the saved address, run `npm run deploy:registry -- --verify-only`. Upload scripts use the saved Sepolia deployment address by default.
Set `REGISTRY_ADDRESS` in `.env` to override it. The deployer initially holds the owner, `verifyKeyAdmin`, and `hashAdmin` roles.
The owner can call `setVerifyKeyAdmin(address)` to replace the verification key writer or
`transferOwnership(address)` to hand over role management. Ownership transfer
preserves both role assignments. The owner can call `setHashAdmin(address)` to
assign the input hash writer. Only `hashAdmin` can call `storeCommittedRegressionInputHash(bytes32)`
and `storeCommittedDecisionTreeInputHash(bytes32)`. Anyone can read the latest values
with `committedRegressionInputHash()` and `committedDecisionTreeInputHash()`.

Run the relevant script with the signing key for the current `verifyKeyAdmin` in `SEPOLIA_PRIVATE_KEY`.
Each script submits its model's complete key and checks every coordinate at the
confirmation block. Rerunning a script replaces that model's entry.

```sh
node --env-file=.env scripts/storeRegressionKey.js
node --env-file=.env scripts/storeCommittedRegressionKey.js
node --env-file=.env scripts/storeDecisionTreeKey.js
node --env-file=.env scripts/storeCommittedDecisionTreeKey.js
```

Anyone can call `getKey(model)` using model IDs 0 through 3 in the order above.
A lookup before the model's first upload reverts with `Key not registered`.

To upload a committed model's input hash, use the current `hashAdmin` wallet in
`SEPOLIA_PRIVATE_KEY`. Each script uses its built-in model hash by default. To override it,
pass a 0x-prefixed, 32-byte hexadecimal argument. Each script reads back its model's hash at the confirmation block.

```sh
node --env-file=.env scripts/storeCommittedRegressionInputHash.js
node --env-file=.env scripts/storeCommittedDecisionTreeInputHash.js
```
