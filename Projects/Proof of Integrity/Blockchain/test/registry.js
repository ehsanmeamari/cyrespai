const assert = require("node:assert/strict");
const { BrowserProvider, ContractFactory, id, ZeroAddress } = require("ethers");
const { network, artifacts } = require("hardhat");
const { uploadKey } = require("../scripts/uploadRegistryKey");
const { storeCommittedRegressionInputHash } = require("../scripts/storeCommittedRegressionInputHash");
const { storeCommittedDecisionTreeInputHash } = require("../scripts/storeCommittedDecisionTreeInputHash");
const entries = [
  require("../scripts/storeRegressionKey"),
  require("../scripts/storeCommittedRegressionKey"),
  require("../scripts/storeDecisionTreeKey"),
  require("../scripts/storeCommittedDecisionTreeKey"),
];

describe("AllZKParamsRegistry", function () {
  it("separates role management from key replacement for all four models", async function () {
    const provider = new BrowserProvider(network.provider);
    provider.pollingInterval = 20;
    const owner = await provider.getSigner(0);
    const verifyKeyAdmin = await provider.getSigner(1);
    const reader = await provider.getSigner(2);
    const { abi, bytecode } = await artifacts.readArtifact("AllZKParamsRegistry");
    const registry = await new ContractFactory(abi, bytecode, owner).deploy();
    await registry.waitForDeployment();
    assert.equal(await registry.owner(), owner.address);
    assert.equal(await registry.verifyKeyAdmin(), owner.address);
    await assert.rejects(registry.getKey(0), /Key not registered/);
    await uploadKey(registry, entries[0]);
    await assert.rejects(registry.setVerifyKeyAdmin(ZeroAddress), /Zero verifyKeyAdmin/);
    await (await registry.setVerifyKeyAdmin(verifyKeyAdmin.address)).wait();
    const writer = registry.connect(verifyKeyAdmin);
    await assert.rejects(writer.setVerifyKeyAdmin(reader.address), /Owner required/);
    for (const entry of entries) {
      await assert.rejects(registry[entry.method](entry.key), /VerifyKeyAdmin required/);
      await uploadKey(writer, entry);
    }
    const original = entries[0].key;
    const replacement = { ...original, alpha: original.alpha.slice().reverse(), ic: original.ic.slice().reverse() };
    await uploadKey(writer, { ...entries[0], key: replacement });
    await assert.rejects(writer.storeRegressionKey({ ...original, ic: [] }), /Invalid IC length/);
    const publicReader = registry.connect(reader);
    for (const entry of entries) {
      const actual = await publicReader.getKey(entry.model);
      const expected = entry.model === 0 ? replacement : entry.key;
      const type = registry.interface.getFunction(entry.method).inputs[0];
      const coder = registry.interface.getAbiCoder();
      assert.equal(coder.encode([type], [actual]), coder.encode([type], [expected]));
    }
    await assert.rejects(writer.transferOwnership(reader.address), /Owner required/);
    await (await registry.transferOwnership(reader.address)).wait();
    await assert.rejects(registry.setVerifyKeyAdmin(owner.address), /Owner required/);
    await (await publicReader.setVerifyKeyAdmin(owner.address)).wait();
    assert.equal(await registry.verifyKeyAdmin(), owner.address);
  });

  it("assigns hash writes independently and replaces each model's hash", async function () {
    const provider = new BrowserProvider(network.provider);
    const owner = await provider.getSigner(0);
    const verifyKeyAdmin = await provider.getSigner(1);
    const hashAdmin = await provider.getSigner(2);
    const { abi, bytecode } = await artifacts.readArtifact("AllZKParamsRegistry");
    const registry = await new ContractFactory(abi, bytecode, owner).deploy();
    await registry.waitForDeployment();

    const regression = id("regression input");
    const tree = id("decision tree input");
    const replacement = id("updated regression input");
    assert.equal(await registry.hashAdmin(), owner.address);
    await (await registry.setVerifyKeyAdmin(verifyKeyAdmin.address)).wait();
    await (await registry.storeCommittedRegressionInputHash(regression)).wait();
    await assert.rejects(registry.connect(verifyKeyAdmin).setHashAdmin(hashAdmin.address), /Owner required/);
    await assert.rejects(registry.setHashAdmin(ZeroAddress), /Zero hashAdmin/);
    await (await registry.setHashAdmin(hashAdmin.address)).wait();
    assert.equal(await registry.verifyKeyAdmin(), verifyKeyAdmin.address);
    for (const caller of [owner, verifyKeyAdmin]) {
      const denied = registry.connect(caller);
      await assert.rejects(denied.storeCommittedRegressionInputHash(replacement), /HashAdmin required/);
      await assert.rejects(denied.storeCommittedDecisionTreeInputHash(tree), /HashAdmin required/);
    }
    const writer = registry.connect(hashAdmin);
    await assert.rejects(writer.storeRegressionKey(entries[0].key), /VerifyKeyAdmin required/);
    const connect = action => action(writer);
    await assert.rejects(storeCommittedDecisionTreeInputHash(["0xab"], connect), /64 hexadecimal digits/);
    await storeCommittedDecisionTreeInputHash([tree], connect);
    assert.equal(await registry.committedRegressionInputHash(), regression);
    await storeCommittedRegressionInputHash([replacement], connect);
    assert.equal(await registry.committedRegressionInputHash(), replacement);
    assert.equal(await registry.committedDecisionTreeInputHash(), tree);

    await storeCommittedRegressionInputHash([], connect);
    assert.equal(BigInt(await registry.committedRegressionInputHash()), 12721486712101668235454016888257908262080532292808936748248648248706275147848n);
    await storeCommittedDecisionTreeInputHash([], connect);
    assert.equal(BigInt(await registry.committedDecisionTreeInputHash()), 12781529323235760701750401313565914373128346055302845379112052927005277927016n);
  });
});
