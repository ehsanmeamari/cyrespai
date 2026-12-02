const { toBeHex } = require("ethers");
const { uploadInputHash } = require("./uploadInputHash");
const { reportError } = require("./sepolia");

const defaultHash = toBeHex(12721486712101668235454016888257908262080532292808936748248648248706275147848n, 32);

function storeCommittedRegressionInputHash(args = [], connect) {
  return uploadInputHash("storeCommittedRegressionInputHash", "committedRegressionInputHash", args.length ? args : [defaultHash], connect);
}

if (require.main === module) storeCommittedRegressionInputHash(process.argv.slice(2)).catch(reportError);
module.exports = { storeCommittedRegressionInputHash };
