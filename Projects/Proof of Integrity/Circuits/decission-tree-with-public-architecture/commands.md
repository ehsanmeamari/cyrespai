The Scenario: A bank has a pre-trained decision tree model (fixed decision tree for all clients). The bank wants to prove to an auditor: "We ran our model for each client, and exactly the client were classified as Default or Non-default, without revealing the AI company's private model parameters.

Challenge: Circom does not natively support floating-point math --> solution: To scale all decimals by a factor (e.g., 10^3)
Math Translation (Fixed-Point)
scale by PRECISION = 1000 to make it easy to read.

The base decision tree intended for this circuit is provided in the "decision_tree_rules.json" file.
​
The circuit traverses the decision tree based on the feature values ​​for each client until it reaches a leaf node. Then outputs the predicted class associated with that leaf (where predicted_class:1 = Default, predicted_class:0 = Non-default), the client's credit score and also loan type for the client.

Step 1: Create a new project directory and install dependencies
mkdir groth16-decision-tree && cd groth16-decision-tree
npm init -y
npm install circomlib
npm install -g snarkjs
--------------------------------------------------------------
Step 2: Write the batch circuit
Create circuits/decisionTree.circom.
--------------------------------------------------------------
Step 3: Compile the circuit
circom circuits/decisionTree.circom --r1cs --wasm --sym 
or
circom circuits/decisionTree.circom --r1cs --wasm --sym -l node_modules

This produces decisionTree.r1cs (constraints) and a decisionTree_js/ directory containing the WASM witness generator.
--------------------------------------------------------------
Step 4: Generate a trusted setup (Groth16)
For development, a small local Powers of Tau is sufficient. For production, use a public ceremony file .
# Generate with 19 (supports 524288 constraints)
snarkjs powersoftau new bn128 19 pot19_0000.ptau -v
snarkjs powersoftau contribute pot19_0000.ptau pot19_0001.ptau --name="First" -v
snarkjs powersoftau prepare phase2 pot19_0001.ptau pot19_final.ptau -v

and

snarkjs groth16 setup decisionTree.r1cs pot19_final.ptau decisionTree_0000.zkey
snarkjs zkey contribute decisionTree_0000.zkey decisionTree_final.zkey --name="1st" -v
snarkjs zkey export verificationkey decisionTree_final.zkey verification_key.json

The second parameter of "snarkjs powersoftau new" determines the upper limit of constraints this ceremony can handle, as a power of two. we used 19, so the upper limit is 524288(2^power). 

To view the statistical information of a compiled circuit (the basic parameters of the circuit, how many constraints the circuit actually has, ...), we can check with:
snarkjs r1cs info decisionTree.r1cs
--------------------------------------------------------------
Step 5: Prepare input and generate witness
Create input.json  for 3 clients:
A valid "input.json" with real, consistent values introduce based on the following considerations.

// Client Features = [1227, -255, 0, 1000, 0, 0, 1000, 0, 0, 0] 
// node0(1227 <= 1273) -> node1(-255 > -728) -> node11(0 <= 500) -> node12(-255 > -493) -> node16(1000 > 500) -> node18(predicted_class = 0 -> non-Default) and (score = 668 -> Prime)

Now, generate the witness:
node decisionTree_js/generate_witness.js decisionTree_js/decisionTree.wasm input.json witness.wtns
--------------------------------------------------------------
Step 6: Generate and verify the proof

snarkjs groth16 prove decisionTree_final.zkey witness.wtns proof.json public.json
snarkjs groth16 verify verification_key.json public.json proof.json

If the proof is valid, snarkjs outputs OK.
--------------------------------------------------------------
public signals of the circuit generated in public.json:

[
// The Outputs (Prediction, credit score and loan type and the hash of private data)
 "0",
 "668",
 "4", // Prime
// The Outputs (Poseidon cryptographic hash of private data)
 "20947217049968972824548454337241862177590840496293642041529647148865749261367",
// The Public Inputs (The Client features)
 "1227",
 "21888242871839275222246405745257275088548364400416034343698204186575808495362",
 "0",
 "1000",
 "0",
 "0",
 "1000",
 "0",
 "0",
 "0"
]
--------------------------------------------------------------
Step 7: Performance Evaluation

Hardware Specifications:
- Chip: Apple M2 Pro chip
- Memory: 16 GB

Average Execution Times:
- Trusted Setup Time In Average: 4541.270 seconds (4541270 ms)
- Witness Generation Time In Average: 0.218 seconds (218 ms)
- Proof Generation Time In Average: 2.814 seconds (2814 ms)
- Proof Verification Time In Average: 0.248 seconds (248 ms)

