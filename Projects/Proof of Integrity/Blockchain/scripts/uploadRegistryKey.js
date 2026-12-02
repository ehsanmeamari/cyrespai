const { withRegistry } = require("./registryClient");
const { reportError } = require("./sepolia");

async function uploadKey(registry, { method, model, key }) {
  const tx = await registry[method](key);
  const receipt = await tx.wait();
  const stored = await registry.getKey(model, { blockTag: receipt.blockNumber });
  const keyType = registry.interface.getFunction(method).inputs[0];
  const coder = registry.interface.getAbiCoder();
  if (coder.encode([keyType], [stored]) !== coder.encode([keyType], [key])) {
    throw new Error("Registry readback differs from submitted key.");
  }
  return receipt.hash;
}

function runUpload(entry) {
  withRegistry(async registry => {
    console.log(entry.method, await uploadKey(registry, entry));
  }).catch(reportError);
}

module.exports = { runUpload, uploadKey };
