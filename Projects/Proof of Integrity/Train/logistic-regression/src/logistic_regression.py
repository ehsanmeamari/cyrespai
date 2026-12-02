
import json
import numpy as np
import pandas as pd

from pathlib import Path

from sklearn.model_selection import train_test_split
from sklearn.compose import ColumnTransformer
from sklearn.preprocessing import OneHotEncoder, StandardScaler
from sklearn.pipeline import Pipeline
from sklearn.linear_model import LogisticRegression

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
    OUTPUT_DIR / "Logistic_Regression_Parameters.json"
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
y = df[TARGET]

if set(y.unique()) != {0, 1}:
    raise ValueError("loan_status must contain both classes 0 and 1.")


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
# BASE DEFAULT PROBABILITY
# =====================================================

BASE_PD = float(y_train.mean())

if not 0 < BASE_PD < 1:
    raise ValueError("BASE_PD must be between 0 and 1.")


# =====================================================
# PREPROCESSING
# =====================================================

numeric_transformer = Pipeline([
    ("scaler", StandardScaler())
])

categorical_transformer = Pipeline([
    ("onehot", OneHotEncoder(handle_unknown="ignore"))
])

preprocessor = ColumnTransformer([
    ("numeric", numeric_transformer, NUMERIC_FEATURES),
    ("categorical", categorical_transformer, CATEGORICAL_FEATURES)
])


# =====================================================
# LOGISTIC REGRESSION
# =====================================================

model = Pipeline([
    ("preprocessor", preprocessor),
    ("classifier", LogisticRegression(
        max_iter=1000,
        random_state=42
    ))
])

model.fit(X_train, y_train)


# =====================================================
# EXTRACT WEIGHTS AND BIAS
# =====================================================

logistic_model = model.named_steps["classifier"]

fitted_preprocessor = model.named_steps["preprocessor"]

transformed_features = list(
    fitted_preprocessor.get_feature_names_out()
)

weights = logistic_model.coef_[0]

bias = float(logistic_model.intercept_[0])

weights_parameters = {
    feature: float(weight)
    for feature, weight in zip(
        transformed_features,
        weights
    )
}


# =====================================================
# PDO / CREDIT SCORE PARAMETERS
# =====================================================

PDO = 20

BASE_SCORE = 640

SCORE_MIN = 300

SCORE_MAX = 850

# Bad:Good Odds
BASE_ODDS = BASE_PD / (1 - BASE_PD)

# Factor
Factor = PDO / np.log(2)

# Offset
Offset = BASE_SCORE + Factor * np.log(BASE_ODDS)


# =====================================================
# FINAL JSON
# =====================================================

parameters = {

    "weights": weights_parameters,

    "bias": bias,

    "score_parameters": {

        "PDO": float(PDO),

        "BASE_SCORE": float(BASE_SCORE),

        "BASE_PD": float(BASE_PD),

        "BASE_ODDS": float(BASE_ODDS),

        "Factor": float(Factor),

        "Offset": float(Offset),
        
        "SCORE_MIN": int(SCORE_MIN),
        
        "SCORE_MAX": int(SCORE_MAX)

    },

    "score_categories": {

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

}


# =====================================================
# SAVE JSON
# =====================================================

with open(JSON_PATH, "w", encoding="utf-8") as file:

    json.dump(
        parameters,
        file,
        indent=4,
        ensure_ascii=False
    )


# =====================================================
# FINAL OUTPUT
# =====================================================

print("Bias:", bias)

print("--------------------")

print("PDO:", PDO)

print("Base Score:", BASE_SCORE)

print("Base PD:", BASE_PD)

print("Base Bad:Good Odds:", BASE_ODDS)

print("Factor:", Factor)

print("Offset:", Offset)

print("---------------------")

print("JSON:", JSON_PATH)
