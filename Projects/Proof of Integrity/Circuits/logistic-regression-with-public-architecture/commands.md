The Scenario: A bank has a pre-trained logistic regression model (fixed weights, bias, offset, factor and score thresholds). The bank wants to prove to an auditor: "We ran our model for the client, and exactly the client was classified as Default or Non-default, without revealing the AI company's private model parameters (weights, bias, offset, factor and score thresholds).

Challenge: Circom does not natively support floating-point math --> solution: To scale all decimals by a factor (e.g., 10^3)

Math Translation (Fixed-Point)
scale by PRECISION = 1000 to make it easy to read.

Weights (Private): w = [
"numeric__person_age": -0.055129487993612156,
"numeric__person_income": 0.008896691709732988,
"numeric__person_emp_length": -0.07406873014409429,
"numeric__loan_amnt": -0.3769204218538797,
"numeric__loan_percent_income": 1.1916681502738955,
"numeric__cb_person_cred_hist_length": 0.038243900029467585,
"categorical__person_home_ownership_MORTGAGE": -0.1562256558322073,
"categorical__person_home_ownership_OTHER": 0.30856051363171844,
"categorical__person_home_ownership_OWN": -1.6724133061786026,
"categorical__person_home_ownership_RENT": 0.6913838827022744,
"categorical__loan_intent_DEBTCONSOLIDATION": 0.24235024938108038,
"categorical__loan_intent_EDUCATION": -0.5446605488469071,
"categorical__loan_intent_HOMEIMPROVEMENT": 0.3758908312547182,
"categorical__loan_intent_MEDICAL": 0.07955328929426418,
"categorical__loan_intent_PERSONAL": -0.30142617881132794,
"categorical__loan_intent_VENTURE": -0.6804022079486898,
"categorical__cb_person_default_on_file_N": -0.9851842761084739,
"categorical__cb_person_default_on_file_Y": 0.15648971043152482
]
→ [ -55,  9, -74, -377,  1192, 38, -156, 309, -1672, 691, 242, -545, 376, 80, -301, -680, -985,  156]; 
in Circom.

Bias (Private): b = -0.9109311953589951 → -911;
Offset =  602905736920; // (scaled up by 10^9)
Factor =  28854; // (scaled up by 10^3)

The formula: 
zscaled = (b×P) + ∑(wi × P) × xi // zscaled is exactly z x P
score = ​Offset - (Factor * zscaled)

The circuit will compute the z and score, then apply the score to the threshold logic, and output a public prediction (where 1 = Default, 0 = Non-default), the client's credit score and also loan type for the client.

Step 1: Create a new project directory and install dependencies
mkdir groth16-logistic-regression && cd groth16-logistic-regression
npm init -y
npm install circomlib
npm install -g snarkjs
--------------------------------------------------------------
Step 2: Write the circuit
Create circuits/logistic.circom.
--------------------------------------------------------------
Step 3: Compile the circuit
circom circuits/logistic.circom --r1cs --wasm --sym
or
circom circuits/logistic.circom --r1cs --wasm --sym -l node_modules

## This produces logistic.r1cs (constraints) and a logistic_js/ directory containing the WASM witness generator.

Step 4: Generate a trusted setup (Groth16)
For development, a small local Powers of Tau is sufficient. For production, use a public ceremony file .

# Generate with 14 (supports 16384 constraints)

snarkjs powersoftau new bn128 14 pot14_0000.ptau -v
snarkjs powersoftau contribute pot14_0000.ptau pot14_0001.ptau --name="First" -v
snarkjs powersoftau prepare phase2 pot14_0001.ptau pot14_final.ptau -v

and

snarkjs groth16 setup logistic.r1cs pot14_final.ptau logistic_0000.zkey
snarkjs zkey contribute logistic_0000.zkey logistic_final.zkey --name="1st" -v
snarkjs zkey export verificationkey llogistic_final.zkey verification_key.json

The second parameter of "snarkjs powersoftau new" determines the upper limit of constraints this ceremony can handle, as a power of two. we used 14, so the upper limit is 16384(2^power).

To view the statistical information of a compiled circuit (the basic parameters of the circuit, how many constraints the circuit actually has, ...), we can check with:
snarkjs r1cs info logistic.r1cs
--------------------------------------------------------------
Step 5: Prepare input and generate witness
Create input.json for the client:
A valid "input.json" with real, consistent values introduce based on the following considerations.

// Weights (Private): [ -55,  9, -74, -377,  1192, 38, -156, 309, -1672, 691, 242, -545,                    376, 80, -301, -680, -985,  156];

// Bias (Private): -911;
// Offset(Private): 602905736920; 
// Factor (Private): 28854; 

// Features (Public): [1160, -770, 301, -385, 2355, 556, 0, 0, 0, 1000, 0, 0, 0, 0, 0, 1000, 0, 1000]
// PD = 0 (Non-default)
// Credit Score: 541
// Loan Type: 1 (Deep_Subprime)

Now, generate the witness:
node logistic_js/generate_witness.js logistic_js/logistic.wasm input.json witness.wtns
--------------------------------------------------------------
Step 6: Generate and verify the proof

snarkjs groth16 prove logistic_final.zkey witness.wtns proof.json public.json
snarkjs groth16 verify verification_key.json public.json proof.json

## If the proof is valid, snarkjs outputs OK.

public signals of the circuit generated in public.json:

[
// The Outputs (The Prediction, credit score, loan type and the hash of private data)
 "0",
 "541",
 "1",
// The Outputs (Poseidon cryptographic hash of private data)
 "12721486712101668235454016888257908262080532292808936748248648248706275147848",
// The Public Inputs (The Client Features)
 "1160",
 "21888242871839275222246405745257275088548364400416034343698204186575808494847",
 "301",
 "21888242871839275222246405745257275088548364400416034343698204186575808495232",
 "2355",
 "556",
 "0",
 "0",
 "0",
 "1000",
 "0",
 "0",
 "0",
 "0",
 "0",
 "1000",
 "0",
 "1000"
]
--------------------------------------------------------------
Step 7: Performance Evaluation

Hardware Specifications:
- Chip: Apple M2 Pro chip
- Memory: 16 GB

Average Execution Times:
- Trusted Setup Time In Average: 202.761 seconds (202761 ms)
- Witness Generation Time In Average: 0.125 seconds (125 ms)
- Proof Generation Time In Average: 0.616 seconds (616 ms)
- Proof Verification Time In Average: 0.268 seconds (268 ms)
