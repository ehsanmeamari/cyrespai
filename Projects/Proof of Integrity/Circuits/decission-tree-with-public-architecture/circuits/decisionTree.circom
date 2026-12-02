pragma circom 2.0.0;

include "circomlib/circuits/comparators.circom";
include "circomlib/circuits/poseidon.circom";

// Fixed feature order (10 features used by tree):
// 0 numeric__loan_percent_income                     (x * 1000)
// 1 numeric__person_income                           (x * 1000)
// 2 categorical__person_home_ownership_RENT          (0 or 1000)
// 3 categorical__person_home_ownership_MORTGAGE      (0 or 1000)
// 4 categorical__cb_person_default_on_file_Y         (0 or 1000)
// 5 categorical__loan_intent_HOMEIMPROVEMENT         (0 or 1000)
// 6 categorical__loan_intent_VENTURE                 (0 or 1000)
// 7 categorical__person_home_ownership_OWN           (0 or 1000)
// 8 categorical__loan_intent_DEBTCONSOLIDATION       (0 or 1000)
// 9 categorical__loan_intent_MEDICAL                 (0 or 1000)

template DecisionTree(NUM_FEATURES) {
    signal input features[NUM_FEATURES];
    signal output prediction;               // 0 or 1
    signal output creditScore;
    signal output treeHash;
    
    var NUM_NODES = 37;
    
    // Feature index at each node (-1 = leaf).
    // Order: 0 loan_percent_income, 1 person_income, 2 home_RENT, 3 home_MORTGAGE, 4 person_file_Y,
    // 5 intent_HOMEIMPROVEMENT, 6 intent_VENTURE, 7 home_OWN, 8 intent_DEBTCONSOLIDATION, 9 intent_MEDICAL
    var FEATURE[NUM_NODES] = [
    0, 1, 0, 2, 3, -1, -1, 1, -1, -1, -1, 4, 1, 5, -1, -1, 6, -1, -1,
    7, 1, -1, -1, 8, -1, -1, 2, 1, -1, 7, 4, -1, -1, 9, -1, -1, -1
    ];
    
    // threshold per node scaled by 1000 and floored (0 = unused, leaf nodes)
    var THR[NUM_NODES] = [
    1273, -728, -137, 500, 500, 0, 0, -811, 0, 0, 0, 500, -493, 500, 0, 0, 500, 0, 0, 500, -492, 0,
    0, 500, 0, 0, 500, -729,  0,  500, 500, 0, 0, 500, 0, 0, 0
    ];
    
    // left child node id, taken when feature <= THR[n]
    var LEFT[NUM_NODES] = [
    1, 2, 3, 4, 5, -1, -1, 8, -1, -1, -1, 12, 13, 14, -1, -1, 17, -1, -1,
    20, 21, -1, -1, 24, -1, -1, 27, 28, -1, 30, 31, -1, -1, 34, -1, -1, -1
    ];
    
    // right child node id, taken when feature > THR[n]
    var RIGHT[NUM_NODES] = [
    26, 11, 10, 7, 6, -1, -1, 9, -1, -1, -1, 19, 16, 15, -1, -1, 18, -1, -1,
    23, 22, -1, -1, 25, -1, -1, 36, 29, -1, 33, 32, -1, -1, 35, -1, -1, -1
    ];
    
    // 1 if node n is a leaf, else 0
    var IS_LEAF[NUM_NODES] = [
    0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 0, 0, 0, 1, 1, 0, 1, 1,
    0, 0, 1, 1, 0, 1, 1, 0, 0, 1, 0, 0, 1, 1, 0, 1, 1, 1
    ];
    
    // predicted_class (0/1) for leaf nodes, 0 for internal nodes
    var CLASS[NUM_NODES] = [
    0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1
    ];
    
    // Predicted credit score for each node (0–36).
    // Internal nodes contain illustrative intermediate scores, while leaf nodes (-1 children) represent
    // the final predicted credit score assigned to clients reaching that leaf.
    var CREDIT_SCORE[NUM_NODES] = [
    0, 0, 0, 0, 0, 670, 620, 0, 578, 600,
    452, 0, 0, 0, 616, 564, 0, 637, 668, 0,
    0, 573, 598, 0, 677, 618, 0, 0, 500, 0,
    0, 614, 585, 0, 673, 621, 398
    ];
    
    // ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  === 
    // TREE HASHING
    // ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  ===  === 
    
    // Domain separator for this tree-hashing construction
    var TREE_DOMAIN = 123456789;
    
    // Hash of each node
    component nodeHasher[NUM_NODES];
    
    signal nodeHash[NUM_NODES];
    
    // Sequential hashcomponent s
    component foldHasher[NUM_NODES];
    
    // Intermediate hash states
    signal hashState[NUM_NODES + 1];
    
    // Initial state
    hashState[0] <== TREE_DOMAIN;
    
    // Hash each node and fold it into the running state
    for (var n = 0; n < NUM_NODES; n++) {
        
        // Hash the node index and all six node parameters
        nodeHasher[n] = Poseidon(8);
        
        nodeHasher[n].inputs[0] <== n;
        nodeHasher[n].inputs[1] <== FEATURE[n];
        nodeHasher[n].inputs[2] <== THR[n];
        nodeHasher[n].inputs[3] <== LEFT[n];
        nodeHasher[n].inputs[4] <== RIGHT[n];
        nodeHasher[n].inputs[5] <== IS_LEAF[n];
        nodeHasher[n].inputs[6] <== CLASS[n];
        nodeHasher[n].inputs[7] <== CREDIT_SCORE[n];
        
        nodeHash[n] <== nodeHasher[n].out;
        
        // Combine the previous state with the current node hash
        foldHasher[n] = Poseidon(2);
        
        foldHasher[n].inputs[0] <== hashState[n];
        foldHasher[n].inputs[1] <== nodeHash[n];
        
        hashState[n + 1] <== foldHasher[n].out;
    }
    
    // Final tree hash
    treeHash <== hashState[NUM_NODES];
    
    // branch[n] = 1 → condition true → traversal goes LEFT features[FEATURE[n]] <= THR[n]
    // branch[n] = 0 → condition false → traversal goes RIGHT features[FEATURE[n]] > THR[n]
    signal branch[NUM_NODES];
    component cmp[NUM_NODES];
    for (var n = 0; n < NUM_NODES; n++) {
        // It is an internal (decision) node
        if (IS_LEAF[n] =  = 0) {
            cmp[n] = LessEqThan(48); // bit-width parameter(the maximum size of the inputs is 2^48)
            cmp[n].in[0] <== features[FEATURE[n]];
            cmp[n].in[1] <== THR[n];
            branch[n] <== cmp[n].out;
        } else {
            branch[n] <== 0;
        }
    }
    
    // Level sets (padded with -1)
    var L[6][20];
    
    L[0][0] = 0;
    for (var i = 1; i<20; i++) L[0][i] = -1;
    
    L[1][0] = 1; L[1][1] = 26;
    for (var i = 2; i<20; i++) L[1][i] = -1;
    
    L[2][0] = 2;  L[2][1] = 11; L[2][2] = 27; L[2][3] = 36;
    for (var i = 4; i<20; i++) L[2][i] = -1;
    
    L[3][0] = 3;  L[3][1] = 10; L[3][2] = 12; L[3][3] = 19; L[3][4] = 28; L[3][5] = 29;
    for (var i = 7; i<20; i++) L[3][i] = -1;
    
    L[4][0] = 4;  L[4][1] = 7;  L[4][2] = 13; L[4][3] = 16;
    L[4][4] = 20; L[4][5] = 23; L[4][6] = 30; L[4][7] = 33;
    for (var i = 12; i<20; i++) L[4][i] = -1;
    
    L[5][0] = 5;  L[5][1] = 6;  L[5][2] = 8;  L[5][3] = 9;
    L[5][4] = 14; L[5][5] = 15; L[5][6] = 17; L[5][7] = 18;
    L[5][8] = 21; L[5][9] = 22; L[5][10] = 24; L[5][11] = 25;
    L[5][12] = 31; L[5][13] = 32; L[5][14] = 34; L[5][15] = 35;
    
    // Traversal: 5 mux(multiplexer) steps
    signal node[6];
    // Every client starts at the root (node id 0)
    node[0] <== 0;
    
    component eq[5][20];
    // That candidate's contribution to the next node (zero if it's not the current one)
    signal term[5][20];
    signal acc[5][20];
    
    // Capture leaf results as soon as a leaf is reached.
    signal leafClassTerm[5][20];
    signal leafScoreTerm[5][20];
    
    signal leafClassAcc[5][20];
    signal leafScoreAcc[5][20];
    
    signal leafClass[6];
    signal leafScore[6];
    
    // Initially, no leaf has been reached.
    leafClass[0] <== 0;
    leafScore[0] <== 0;
    
    // The number of real node ids that exist at each depth of the tree
    var LLEN[6] = [1, 2, 4, 6, 8, 16];
    
    
    for (var lev = 0; lev < 5; lev++) {
        
        for (var i = 0; i < 20; i++) {
            
            eq[lev][i] = IsEqual();
            eq[lev][i].in[0] <== node[lev];
            
            if (i < LLEN[lev]) {
                
                var n = L[lev][i];
                
                eq[lev][i].in[1] <== n;
                
                if (IS_LEAF[n] =  = 1) {
                    
                    // We reached a leaf.
                    // Capture its result instead of propagating its node ID.
                    term[lev][i] <== 0;
                    
                    leafClassTerm[lev][i] <== 
                    eq[lev][i].out * CLASS[n];
                    
                    leafScoreTerm[lev][i] <== 
                    eq[lev][i].out * CREDIT_SCORE[n];
                    
                } else {
                    
                    // Continue traversal through the selected child.
                    term[lev][i] <== 
                    eq[lev][i].out * RIGHT[n]
                    + eq[lev][i].out * branch[n]
                    * (LEFT[n] - RIGHT[n]);
                    
                    // This candidate is not a leaf.
                    leafClassTerm[lev][i] <== 0;
                    leafScoreTerm[lev][i] <== 0;
                }
                
            } else {
                
                // Padding slots.
                eq[lev][i].in[1] <== 40;
                
                term[lev][i] <== 0;
                leafClassTerm[lev][i] <== 0;
                leafScoreTerm[lev][i] <== 0;
            }
        }
        
        // Accumulate the next node ID.
        acc[lev][0] <== term[lev][0];
        
        // Accumulate captured leaf class and score.
        leafClassAcc[lev][0] <== leafClassTerm[lev][0];
        leafScoreAcc[lev][0] <== leafScoreTerm[lev][0];
        
        for (var i = 1; i < 20; i++) {
            
            acc[lev][i] <== 
            acc[lev][i-1] + term[lev][i];
            
            leafClassAcc[lev][i] <== 
            leafClassAcc[lev][i-1] + leafClassTerm[lev][i];
            
            leafScoreAcc[lev][i] <== 
            leafScoreAcc[lev][i-1] + leafScoreTerm[lev][i];
        }
        
        // Update the traversal node.
        node[lev+1] <== acc[lev][19];
        
        // Preserve any previously captured leaf result.
        // If a new leaf is reached, add its result.
        leafClass[lev+1] <== 
        leafClass[lev] + leafClassAcc[lev][19];
        
        leafScore[lev+1] <== 
        leafScore[lev] + leafScoreAcc[lev][19];
    }
    
    
    // ---- Final class and credit score extraction ----
    // The final node is guaranteed to be one of the 19 leaf candidates.
    // Extract both prediction class and credit score from that same node.
    component eqf[20];
    signal cls[20];
    signal cacc[20];
    
    signal scoreTerm[20];
    signal scoreAcc[20];
    
    
    for (var i = 0; i < 20; i++) {
        eqf[i] = IsEqual();
        eqf[i].in[0] <== node[5];
        if (i < LLEN[5]) {
            eqf[i].in[1] <== L[5][i];
            // Extract predicted class
            cls[i] <== eqf[i].out * CLASS[L[5][i]];
            
            // Extract credit score from the same final leaf
            scoreTerm[i] <== eqf[i].out * CREDIT_SCORE[L[5][i]];
        } else {
            eqf[i].in[1] <== 40;
            cls[i] <== 0;
            scoreTerm[i] <== 0;
        }
    }
    
    // Accumulate prediction class
    cacc[0] <== cls[0];
    
    for (var i = 1; i < 20; i++) {
        cacc[i] <== cacc[i-1] + cls[i];
    }
    
    prediction <== cacc[19] + leafClass[5];
    
    // Accumulate final credit score
    scoreAcc[0] <== scoreTerm[0];
    
    for (var i = 1; i < 20; i++) {
        scoreAcc[i] <== scoreAcc[i-1] + scoreTerm[i];
    }
    
    creditScore <== scoreAcc[19] + leafScore[5];
}


// Maps a score to a category code:
// 1 = Deep_Subprime, 2 = Subprime, 3 = Near_Prime, 4 = Prime, 5 = Super_Prime
template Category() {
    signal input score;        // scaled linear score z_scaled
    signal output category;    // 1..5
    
    // Score thresholds (scaled up by 10^9)
    var T_DeepSubPrime = 300;
    var T_SubPrime = 580;
    var T_NearPrime = 620;
    var T_Prime = 660;
    var T_SuperPrime = 720;
    
    // Bits must be large enough to hold `score` and the thresholds without overflow.
    component gteDeepSubPrime = GreaterEqThan(32);
    component gteSubPrime = GreaterEqThan(32);
    component gteNearPrime = GreaterEqThan(32);
    component gtePrime = GreaterEqThan(32);
    component gteSuperPrime = GreaterEqThan(32);
    
    gteDeepSubPrime.in[0] <== score;  gteDeepSubPrime.in[1] <== T_DeepSubPrime;
    gteSubPrime.in[0] <== score;  gteSubPrime.in[1] <== T_SubPrime;
    gteNearPrime.in[0] <== score;  gteNearPrime.in[1] <== T_NearPrime;
    gtePrime.in[0] <== score;  gtePrime.in[1] <== T_Prime;
    gteSuperPrime.in[0] <== score;  gteSuperPrime.in[1] <== T_SuperPrime;
    
    // Monotonic chain: Because the thresholds are ordered, exactly one code comes out.
    component ltMin = LessThan(32);
    component gtMax = GreaterThan(32);
    
    ltMin.in[0] <== score;
    ltMin.in[1] <== 300;
    
    gtMax.in[0] <== score;
    gtMax.in[1] <== 850;
    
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

template DecisionTreeCircuit(NUM_FEATURES) {
    signal input features[NUM_FEATURES];
    signal output prediction;
    signal output creditScore;
    signal output category;     // 1..5
    signal output treeHash;
    
    component tree; //component instance, an uninstantiated DecisionTree circuit
    
    // Instantiate the i‑th sub‑circuit. Now it exists as a black box with(empty inside ): input features[NUM_FEATURES], output prediction
    tree = DecisionTree(NUM_FEATURES);
    
    for (var i = 0; i < NUM_FEATURES; i++) {
        tree.features[i] <== features[i];
    }
    
    // PD = 1 → client is predicted to DEFAULT  →  HIGH RISK (PD = 1)  →  REJECT loan application
    // PD = 0 → client is predicted to NOT-DEFAULT →  LOW  RISK (PD = 0)  →  APPROVE loan application
    prediction <== tree.prediction; // Output
    creditScore <== tree.creditScore; // Output 2: Client credit score
    
    // Categorize the score
    component categorizer = Category();
    categorizer.score <== tree.creditScore;
    category <== categorizer.category; // Output 3: Client loan class
    
    // Output $: The tree is identical for all clients
    treeHash <== tree.treeHash;
}

// 10 features for the client
component main {public [features]} = DecisionTreeCircuit(10);