import json
import numpy as np
import pandas as pd

from pathlib import Path

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.pipeline import Pipeline
from sklearn.tree import DecisionTreeClassifier


# =====================================================
# PATHS AND DATASET
# =====================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent

DATASET_PATH = (
    PROJECT_ROOT / "dataset" / "credit_risk_cleaned.xlsx"
)

OUTPUT_DIR = PROJECT_ROOT / "output"
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

JSON_PATH = (
    OUTPUT_DIR / "Decision_Tree_Parameters.json"
)

df = pd.read_excel(DATASET_PATH)


# =====================================================
# TARGET
# =====================================================

TARGET = "loan_status"


# =====================================================
# REMOVE EXCLUDED FEATURES
# =====================================================

EXCLUDED_FEATURES = [
    "loan_grade",
    "loan_int_rate"
]

df = df.drop(columns=EXCLUDED_FEATURES)


# =====================================================
# FEATURE DEFINITIONS
# =====================================================

NUMERIC_FEATURES = [
    "person_age",
    "person_income",
    "person_emp_length",
    "loan_amnt",
    "loan_percent_income",
    "cb_person_cred_hist_length"
]

CATEGORICAL_FEATURES = [
    "person_home_ownership",
    "loan_intent",
    "cb_person_default_on_file"
]

FEATURES = NUMERIC_FEATURES + CATEGORICAL_FEATURES

X = df[FEATURES].copy()

y = df[TARGET].copy()


if set(y.unique()) != {0, 1}:
    raise ValueError(
        "loan_status must contain both classes 0 and 1."
    )


# =====================================================
# TRAIN / TEST SPLIT
# =====================================================

X_train, X_test, y_train, y_test = train_test_split(
    X,
    y,
    test_size=0.20,
    random_state=42,
    stratify=y
)


# =====================================================
# BASE PD
# =====================================================

# Calculate base default probability using training data only

BASE_PD = float(y_train.mean())

if not 0 < BASE_PD < 1:
    raise ValueError(
        "BASE_PD must be between 0 and 1."
    )


# =====================================================
# PREPROCESSING
# =====================================================

numeric_transformer = StandardScaler()

categorical_transformer = Pipeline([
    ("onehot", OneHotEncoder(handle_unknown="ignore"))
])

preprocessor = ColumnTransformer([
    ("numeric", numeric_transformer, NUMERIC_FEATURES),
    ("categorical", categorical_transformer, CATEGORICAL_FEATURES)
])


# =====================================================
# DECISION TREE MODEL
# =====================================================

model = Pipeline([
    ("preprocessor", preprocessor),

    ("classifier", DecisionTreeClassifier(
        criterion="gini",
        max_depth=5,
        min_samples_split=20,
        min_samples_leaf=10,
        random_state=42
    ))
])

model.fit(X_train, y_train)


# =====================================================
# EXTRACT MODEL COMPONENTS
# =====================================================

decision_tree = model.named_steps["classifier"]

fitted_preprocessor = model.named_steps["preprocessor"]

transformed_features = list(
    fitted_preprocessor.get_feature_names_out()
)

tree_structure = decision_tree.tree_


# =====================================================
# EXTRACT DECISION TREE PARAMETERS
# =====================================================

tree_nodes = []

for node_id in range(tree_structure.node_count):

    feature_index = int(
        tree_structure.feature[node_id]
    )

    feature_name = (
        transformed_features[feature_index]
        if feature_index >= 0
        else "LEAF"
    )

    threshold = (
        float(tree_structure.threshold[node_id])
        if feature_index >= 0
        else None
    )

    # Class probabilities at this node

    node_values = (
        tree_structure.value[node_id][0].astype(float)
    )

    total_value = node_values.sum()

    class_probabilities = {
        str(int(cls)): float(value / total_value)
        for cls, value in zip(
            decision_tree.classes_,
            node_values
        )
    }

    # Number of samples at this node

    samples = int(
        tree_structure.n_node_samples[node_id]
    )

    # Reconstruct class counts

    class_counts = {
        str(int(cls)): int(round(
            (value / total_value) * samples
        ))
        for cls, value in zip(
            decision_tree.classes_,
            node_values
        )
    }

    predicted_class = int(
        decision_tree.classes_[
            np.argmax(node_values)
        ]
    )

    tree_nodes.append({

        "node_id": int(node_id),

        "type": (
            "decision" if feature_index >= 0 else "leaf"
        ),

        "feature_name": feature_name,

        "threshold": threshold,

        "left_child": int(
            tree_structure.children_left[node_id]
        ),

        "right_child": int(
            tree_structure.children_right[node_id]
        ),

        "comparison": "<=",

        "samples": samples,

        "class_counts": class_counts,

        "class_probabilities": class_probabilities,

        "predicted_class": predicted_class

    })


# =====================================================
# PDO / CREDIT SCORE PARAMETERS
# =====================================================

PDO = 20

BASE_SCORE = 610

SCORE_MIN = 300

SCORE_MAX = 850


# =====================================================
# BAYESIAN SMOOTHING PARAMETERS
# =====================================================

PRIOR_STRENGTH = 5.0

ALPHA = PRIOR_STRENGTH * BASE_PD

BETA = PRIOR_STRENGTH * (1 - BASE_PD)


# =====================================================
# SCORE SCALING PARAMETERS
# =====================================================

BASE_ODDS = BASE_PD / (1 - BASE_PD)

Factor = PDO / np.log(2)

Offset = (
    BASE_SCORE
    + Factor * np.log(BASE_ODDS)
)


# =====================================================
# BAYESIAN PD AND CREDIT SCORE FOR EACH LEAF
# =====================================================

leaf_pd_mapping = {}

for node in tree_nodes:

    if node["type"] == "leaf":

        # Number of default samples

        n_default = node["class_counts"]["1"]

        # Number of non-default samples

        n_non_default = node["class_counts"]["0"]

        # Total samples

        n_total = n_default + n_non_default

        if n_total == 0:
            raise ValueError(
                f"Leaf {node['node_id']} has no samples."
            )

        # Raw Default Probability

        raw_pd = n_default / n_total

        # Bayesian Smoothed Default Probability

        smoothed_pd = (
            n_default + ALPHA
        ) / (
            n_total + ALPHA + BETA
        )

        # Log-Odds (Bad:Good)

        log_odds = np.log(
            smoothed_pd / (1 - smoothed_pd)
        )

        # Calculate Credit Score 

        credit_score = (
            Offset - Factor * log_odds
            )

        credit_score = int(
            round(credit_score)
            )
           
        # Save leaf parameters

        node["raw_default_probability"] = float(
            raw_pd
        )

        node["smoothed_default_probability"] = float(
            smoothed_pd
        )

        node["log_odds"] = float(
            log_odds
        )

        node["credit_score"] = credit_score

        # Map Leaf ID to Bayesian PD

        leaf_pd_mapping[node["node_id"]] = float(
            smoothed_pd
        )


# =====================================================
# # CUSTOMER LEAF NODE ASSIGNMENT
# =====================================================

# Transform all customers using fitted preprocessor

X_all_transformed = fitted_preprocessor.transform(X)

# Get final leaf node ID for each customer

node_ids = decision_tree.apply(
    X_all_transformed
)


# =====================================================
# CALCULATE BAYESIAN PD FOR EACH CUSTOMER
# =====================================================

# Assign smoothed PD based on the customer's leaf

smoothed_probabilities = np.array([

    leaf_pd_mapping[int(node_id)]

    for node_id in node_ids

])

# =====================================================
# SCORE CATEGORIES
# =====================================================

score_categories = {

"SuperPrime": {
        "min_score": 720,
        "max_score": 850
    },
    "Prime": {
        "min_score": 660,
        "max_score": 719
    },

    "Near_Prime": {
        "min_score": 620,
        "max_score": 659
    },

    "Subprime": {
        "min_score": 580,
        "max_score": 619
    },

    "Deep_Subprime": {
        "min_score": 300,
        "max_score": 579
    }

}


# =====================================================
# FINAL JSON PARAMETERS
# =====================================================

parameters = {

    "tree": {

        "nodes": tree_nodes

    },

    "score_parameters": {

        "PDO": float(PDO),

        "BASE_SCORE": float(BASE_SCORE),

        "BASE_PD": float(BASE_PD),

        "BASE_ODDS_BAD_GOOD": float(BASE_ODDS),

        "Factor": float(Factor),

        "Offset": float(Offset),

        "SCORE_MIN": int(SCORE_MIN),

        "SCORE_MAX": int(SCORE_MAX)

    },

    "score_categories": score_categories

}

# =====================================================
# SAVE JSON
# =====================================================

with open(
    JSON_PATH,
    "w",
    encoding="utf-8"
) as file:

    json.dump(
        parameters,
        file,
        indent=4,
        ensure_ascii=False
    )

# =====================================================
# FINAL OUTPUT
# =====================================================

print("\nDECISION TREE COMPLETED")

print("-------------------------")

print("Number of input features:", len(FEATURES))

print("Number of transformed features:", len(transformed_features))

print("Number of tree nodes:", tree_structure.node_count)

print("Number of leaf nodes:", tree_structure.n_leaves)


print("\nBAYESIAN PARAMETERS")

print("-------------------------")

print("BASE_PD:", BASE_PD)

print("PRIOR_STRENGTH:", PRIOR_STRENGTH)

print("ALPHA:", ALPHA)

print("BETA:", BETA)


print("\nCREDIT SCORE PARAMETERS")

print("-------------------------")

print("PDO:", PDO)

print("BASE_SCORE:", BASE_SCORE)

print("BASE_ODDS (Bad:Good):", BASE_ODDS)

print("Factor:", Factor)

print("Offset:", Offset)


print("\nOUTPUT FILES")

print("-------------------------")

print("JSON:", JSON_PATH)
