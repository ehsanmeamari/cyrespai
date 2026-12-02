const { isHexString } = require("ethers");
const { withRegistry } = require("./registryClient");

async function uploadInputHash(method, getter, args, connect = withRegistry) {
  const [hash] = args;
  if (args.length !== 1 || !isHexString(hash, 32)) {
    throw new Error("Pass one input hash as 0x followed by 64 hexadecimal digits.");
  }
  await connect(async registry => {
    const tx = await registry[method](hash);
    console.log(method, tx.hash);
    const receipt = await tx.wait();
    const stored = await registry[getter]({ blockTag: receipt.blockNumber });
    if (stored.toLowerCase() !== hash.toLowerCase()) {
      throw new Error("Registry readback differs from submitted input hash.");
    }
  });
}

module.exports = { uploadInputHash };
