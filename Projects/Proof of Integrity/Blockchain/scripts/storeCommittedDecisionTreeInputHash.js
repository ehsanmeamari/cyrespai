const { toBeHex } = require("ethers");
const { uploadInputHash } = require("./uploadInputHash");
const { reportError } = require("./sepolia");

const defaultHash = toBeHex(12781529323235760701750401313565914373128346055302845379112052927005277927016n, 32);

function storeCommittedDecisionTreeInputHash(args = [], connect) {
  return uploadInputHash("storeCommittedDecisionTreeInputHash", "committedDecisionTreeInputHash", args.length ? args : [defaultHash], connect);
}

if (require.main === module) storeCommittedDecisionTreeInputHash(process.argv.slice(2)).catch(reportError);
module.exports = { storeCommittedDecisionTreeInputHash };
