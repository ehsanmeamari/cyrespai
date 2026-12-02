pragma circom 2.0.0;

include "circomlib/circuits/comparators.circom";

// Computes the linear score Z for one client
template LinearScore(NUM_FEATURES, PRECISION) {
    signal input features[NUM_FEATURES]; // features are public (the client's data)
    signal output z_scaled;
    signal output score;
    
    // ---- HARDCODED MODEL ----
    // weights, bias, offset, factor and score categories are private (the bank's trained model)
    var Weights[26] = [ -55,  9, -74, -377,  1192, 38, -156, 309, -1672, 691, 242, -545, 376, 80, -301, -680, -985,  156];
    var Bias = -911;   
    var Offset =  602905736920; // (scaled up by 10^9)
    var Factor =  28854; // (scaled up by 10^3)
    // --------------------------

    // 1. Calculate the individual products w_i * x_i because circom only allows quadratic constraints (one multiplication per constraint)
    signal products[NUM_FEATURES];
    for (var i = 0; i < NUM_FEATURES; i++) {
        products[i] <== Weights[i] * features[i]; // a mathematical constraint 
    }

    // 2. Sum them all up linearly (no signal multiplications allowed here)
    signal sum_products;
    var sum = 0;
    for (var i = 0; i < NUM_FEATURES; i++) {
        // Linear equations are always allowed in ZK.
        sum += products[i]; // a compile-time variable. It doesn't create constraints 
    }
    sum_products <== sum; // creates a linear constraint

    // 3. Add the scaled bias (adjusted for precision)
    z_scaled <== sum_products + (Bias * PRECISION);

    // 4. Calculate the score
    score <== Offset - (Factor * z_scaled);
}

// Maps a (scaled) score to a category code:
// 1 = Deep_Subprime, 2 = Subprime, 3 = Near_Prime, 4 = Prime, 5 = Super_Prime
template Category() {
    signal input score;        // scaled linear score z_scaled
    signal output category;    // 1..5

    // Score thresholds (scaled up by 10^9)
    var T_DeepSubPrime = 300000000000;
    var T_SubPrime     = 580000000000;
    var T_NearPrime    = 620000000000;
    var T_Prime        = 660000000000;
    var T_SuperPrime   = 720000000000;

    // Bits must be large enough to hold `score` and the thresholds without overflow.
    component gteDeepSubPrime    = GreaterEqThan(48);
    component gteSubPrime    = GreaterEqThan(48);
    component gteNearPrime   = GreaterEqThan(48);
    component gtePrime       = GreaterEqThan(48);
    component gteSuperPrime  = GreaterEqThan(48);

    gteDeepSubPrime.in[0]   <== score;  gteDeepSubPrime.in[1]   <== T_DeepSubPrime;
    gteSubPrime.in[0]   <== score;  gteSubPrime.in[1]   <== T_SubPrime;
    gteNearPrime.in[0]  <== score;  gteNearPrime.in[1]  <== T_NearPrime;
    gtePrime.in[0]      <== score;  gtePrime.in[1]      <== T_Prime;
    gteSuperPrime.in[0] <== score;  gteSuperPrime.in[1] <== T_SuperPrime;

    // Monotonic chain: Because the thresholds are ordered, exactly one code comes out.
    component ltMin = LessThan(64);
    component gtMax = GreaterThan(64);

    ltMin.in[0] <== score;
    ltMin.in[1] <== 300000000000;

    gtMax.in[0] <== score;
    gtMax.in[1] <== 850000000000;

    signal isOutOfRange;
    isOutOfRange <== ltMin.out + gtMax.out;

    category <== (1 - isOutOfRange) * (
        gteDeepSubPrime.out +
        gteSubPrime.out +
        gteNearPrime.out +
        gtePrime.out +
        gteSuperPrime.out
    );
    
}

// Single-client Logistic Regression circuit
template LogisticRegression(NUM_FEATURES, PRECISION, THRESHOLD) {
    // Public Inputs
    signal input features[NUM_FEATURES]; //  It holds the private data for client
    
    // Public Outputs
    signal output prediction;
    signal output creditScore;
    signal output category;     // 1..5

    component scorer      = LinearScore(NUM_FEATURES, PRECISION); // It spawns a new LinearScore instance
    component gte         = LessEqThan(32);
    component categorizer = Category();
        
    for (var i = 0; i < NUM_FEATURES; i++) {
            scorer.features[i] <== features[i];
        }

    // 4. Threshold Logic using GreaterEqThan component
    // Comparing against 0 (meaning Z >= 0).
    // 32 bits is safe for our small numbers to prevent overflow attacks.
    gte.in[0] <== scorer.z_scaled;
    gte.in[1] <== THRESHOLD;
    
    // PD = 1 → client is predicted to DEFAULT  →  HIGH RISK (PD = 1)  →  REJECT loan application
    // PD = 0 → client is predicted to NOT-DEFAULT →  LOW  RISK (PD = 0)  →  APPROVE loan application
    prediction <== gte.out; // Output 1

    signal quotient;
    quotient <-- scorer.score \ 1000000000;
    creditScore <== quotient; // Output 2: Client credit score

    // 5. Categorize the score
    categorizer.score <== scorer.score;  
    category <== categorizer.category; // Output 3: Client loan class
    
}

// One client with 18 features. 
// Precision is 1000. Threshold is 0 (which represents 0.5 probability).
component main {public [features]} = LogisticRegression(18, 1000, 0);