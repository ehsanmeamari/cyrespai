// SPDX-License-Identifier: GPL-3.0


pragma solidity >=0.7.0 <0.9.0;


contract AllZKParamsRegistry {
    enum Model { Regression, CommittedRegression, DecisionTree, CommittedDecisionTree }

    struct VerificationKey {
        uint256[2] alpha;
        uint256[4] beta;
        uint256[4] gamma;
        uint256[4] delta;
        uint256[2][] ic;
    }

    address public owner;
    address public admin;
    address public admin2;
    bytes32 public committedRegressionInputHash;
    bytes32 public committedDecisionTreeInputHash;
    mapping(Model => VerificationKey) private keys;

    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    event AdminChanged(address indexed previousAdmin, address indexed newAdmin);
    event Admin2Changed(address indexed previousAdmin2, address indexed newAdmin2);
    event KeyStored(Model indexed model);

    constructor() {
        owner = msg.sender;
        admin = msg.sender;
        admin2 = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
        emit AdminChanged(address(0), msg.sender);
        emit Admin2Changed(address(0), msg.sender);
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "Owner required");
        _;
    }

    function setAdmin(address newAdmin) external onlyOwner {
        require(newAdmin != address(0), "Zero admin");
        emit AdminChanged(admin, newAdmin);
        admin = newAdmin;
    }

    modifier onlyAdmin2() {
        require(msg.sender == admin2, "Admin2 required");
        _;
    }

    function setAdmin2(address newAdmin2) external onlyOwner {
        require(newAdmin2 != address(0), "Zero admin2");
        emit Admin2Changed(admin2, newAdmin2);
        admin2 = newAdmin2;
    }

    function storeCommittedRegressionInputHash(bytes32 inputHash) external onlyAdmin2 {
        committedRegressionInputHash = inputHash;
    }

    function storeCommittedDecisionTreeInputHash(bytes32 inputHash) external onlyAdmin2 {
        committedDecisionTreeInputHash = inputHash;
    }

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

    function store(Model model, VerificationKey calldata key, uint256 expectedPoints) private {
        require(msg.sender == admin, "Admin required");
        require(key.ic.length == expectedPoints, "Invalid IC length");
        keys[model] = key;
        emit KeyStored(model);
    }

    function getKey(Model model) external view returns (VerificationKey memory) {
        require(keys[model].ic.length != 0, "Key not registered");
        return keys[model];
    }
}
