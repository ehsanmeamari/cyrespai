// SPDX-License-Identifier: GPL-3.0


pragma solidity >=0.7.0 <0.9.0;


/// @notice Publishes the latest Groth16 verification key for each model and the latest input hash for each committed model.
contract AllZKParamsRegistry {
    // The enum order defines the numeric model IDs used by clients of getKey (0 through 3).
    enum Model { Regression, CommittedRegression, DecisionTree, CommittedDecisionTree }

    // alpha is a G1 point (two coordinates). beta, gamma and delta are G2 points
    // (four field elements each). ic holds one constant G1 point followed by one per public input.
    struct VerificationKey {
        uint256[2] alpha;
        uint256[4] beta;
        uint256[4] gamma;
        uint256[4] delta;
        uint256[2][] ic;
    }

    /// @notice Account that can transfer ownership and assign either writer role.
    address public owner;
    /// @notice Account authorized to store verification keys for all four models.
    address public verifyKeyAdmin;
    /// @notice Account authorized to store input hashes for both committed models.
    address public hashAdmin;
    // Each hash is zero at deployment. The hash admin can overwrite either value independently.
    bytes32 public committedRegressionInputHash;
    bytes32 public committedDecisionTreeInputHash;
    mapping(Model => VerificationKey) private keys;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event VerifyKeyAdminChanged(address indexed previousVerifyKeyAdmin, address indexed newVerifyKeyAdmin);
    event HashAdminChanged(address indexed previousHashAdmin, address indexed newHashAdmin);
    event KeyStored(Model indexed model);

    /// @notice Assigns ownership and both writer roles to the deployer.
    constructor() {
        owner = msg.sender;
        verifyKeyAdmin = msg.sender;
        hashAdmin = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
        emit VerifyKeyAdminChanged(address(0), msg.sender);
        emit HashAdminChanged(address(0), msg.sender);
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Owner required");
        _;
    }

    /// @notice Lets the owner assign verification key writes to a nonzero address.
    function setVerifyKeyAdmin(address newVerifyKeyAdmin) external onlyOwner {
        require(newVerifyKeyAdmin != address(0), "Zero verifyKeyAdmin");
        emit VerifyKeyAdminChanged(verifyKeyAdmin, newVerifyKeyAdmin);
        verifyKeyAdmin = newVerifyKeyAdmin;
    }

    modifier onlyHashAdmin() {
        require(msg.sender == hashAdmin, "HashAdmin required");
        _;
    }

    /// @notice Lets the owner assign committed input hash writes to a nonzero address.
    function setHashAdmin(address newHashAdmin) external onlyOwner {
        require(newHashAdmin != address(0), "Zero hashAdmin");
        emit HashAdminChanged(hashAdmin, newHashAdmin);
        hashAdmin = newHashAdmin;
    }

    /// @notice Records the hash supplied by the hash admin for the committed regression model.
    function storeCommittedRegressionInputHash(bytes32 inputHash) external onlyHashAdmin {
        committedRegressionInputHash = inputHash;
    }

    /// @notice Records the hash supplied by the hash admin for the committed decision tree model.
    function storeCommittedDecisionTreeInputHash(bytes32 inputHash) external onlyHashAdmin {
        committedDecisionTreeInputHash = inputHash;
    }

    /// @notice Transfers role management to a new owner. Both writer roles retain their current holders.
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Zero owner");
        emit OwnershipTransferred(owner, newOwner);
        owner = newOwner;
    }

    function storeRegressionKey(VerificationKey calldata key) external {
        store(Model.Regression, key, 22);
    }

    function storeCommittedRegressionKey(VerificationKey calldata key) external {
        store(Model.CommittedRegression, key, 23);
    }

    function storeDecisionTreeKey(VerificationKey calldata key) external {
        store(Model.DecisionTree, key, 14);
    }

    function storeCommittedDecisionTreeKey(VerificationKey calldata key) external {
        store(Model.CommittedDecisionTree, key, 15);
    }

    // All four key setters use this check. Each circuit requires one more IC point than
    // its number of public inputs. A successful write replaces the entire key for that model.
    function store(Model model, VerificationKey calldata key, uint256 expectedPoints) private {
        require(msg.sender == verifyKeyAdmin, "VerifyKeyAdmin required");
        require(key.ic.length == expectedPoints, "Invalid IC length");
        keys[model] = key;
        emit KeyStored(model);
    }

    /// @notice Returns the latest key for the requested model. Reverts until its first key is stored.
    function getKey(Model model) external view returns (VerificationKey memory) {
        require(keys[model].ic.length != 0, "Key not registered");
        return keys[model];
    }
}
