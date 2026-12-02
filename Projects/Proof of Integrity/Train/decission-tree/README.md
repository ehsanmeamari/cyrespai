# Decision Tree for Credit Scoring

## Overview

This project implements a Decision Tree-based credit scoring model using Python and Scikit-learn.

The main objectives are:

- Train a Decision Tree classifier for credit default prediction.
- Calculate Bayesian-smoothed Default Probabilities (PD) for each leaf node.
- Calculate credit scores based on Bayesian-smoothed default probabilities.
- Extract the complete decision tree structure and relevant model parameters.
- Export the extracted parameters into a JSON file for further use in a Circom/Groth16 implementation.

The Python implementation serves as the model development and parameter extraction stage. The extracted parameters are intended to support the implementation of the same fixed credit scoring model using zero-knowledge proofs.

## Dataset

The project uses a cleaned version of the Credit Risk dataset in Excel format.

**Dataset file:** `credit_risk_cleaned.xlsx`

**Target variable:** `loan_status`

- `0`: Non-default
- `1`: Default

### Data Source

The original dataset was obtained from OpenML (Dataset ID: 43454).

The dataset was downloaded in its original format and converted into Excel (`.xlsx`) format for use in this project. It was subsequently cleaned and prepared for the credit scoring model.

**Original source:** [OpenML – Dataset 43454](https://www.openml.org/search?id=43454&type=data)

**Local dataset file:** `credit_risk_cleaned.xlsx`


### Input Features

The model uses 9 input features.

**Numerical features:**

- `person_age`
- `person_income`
- `person_emp_length`
- `loan_amnt`
- `loan_percent_income`
- `cb_person_cred_hist_length`

**Categorical features:**

- `person_home_ownership`
- `loan_intent`
- `cb_person_default_on_file`

The following features are excluded:

- `loan_grade`
- `loan_int_rate`

## Methodology

### 1. Data Splitting

The dataset is divided into training and testing sets using:

| Parameter | Value |
|---|---|
| Test size | 20% |
| Random state | 42 |
| Stratification | Enabled |

The training data is used to fit the model and calculate the base default probability (`BASE_PD`).

### 2. Data Preprocessing

The following preprocessing techniques are applied:

- `StandardScaler` for numerical features.
- `OneHotEncoder` for categorical features.
- `handle_unknown="ignore"` to handle unseen categorical values.

### 3. Decision Tree Model

The model uses Scikit-learn's `DecisionTreeClassifier` with the following configuration:

| Parameter | Value |
|---|---|
| Criterion | Gini |
| Maximum depth | 5 |
| Minimum samples split | 20 |
| Minimum samples leaf | 10 |
| Random state | 42 |

### 4. Bayesian Smoothing

Bayesian smoothing is applied to the default probability of each leaf node using a Beta-Binomial approach.

The prior parameters are defined as:

- Prior strength: `5.0`
- Alpha: `PRIOR_STRENGTH × BASE_PD`
- Beta: `PRIOR_STRENGTH × (1 − BASE_PD)`

The Bayesian-smoothed default probability is calculated as:

$$
PD_{\text{Bayesian}} =
\frac{N_{\text{default}}+\alpha}
{N_{\text{total}}+\alpha+\beta}
$$

Where:

- $N_{\text{default}}$ is the number of default cases in a leaf.
- $N_{\text{total}}$ is the total number of training samples in that leaf.
- $\alpha$ and $\beta$ are the prior parameters.

### 5. Credit Score Calculation

Credit scores are calculated using the Bayesian-smoothed default probability and a predefined score scaling system.

The main parameters are:

| Parameter   | Value                         |
| ----------- | ----------------------------: |
| PDO         | 20                            |
| Base Score  | 610                           |
| Base PD     | Calculated from training data |
| Factor      | Calculated from PDO           |
| Offset      | Calculated from Base PD       |
| Score Min   | 300                           |
| Score Max   | 850                           |

The log-odds are calculated as:

$$
\text{LogOdds} =
\ln\left(
\frac{PD_{\text{Bayesian}}}
{1-PD_{\text{Bayesian}}}
\right)
$$

The score scaling factor is:

$$
Factor = \frac{PDO}{\ln(2)}
$$

The offset is:

$$
Offset = BASE\_SCORE +
Factor \times \ln(BASE\_ODDS)
$$

The final credit score is:

$$
CreditScore = Offset -
Factor \times LogOdds
$$

The resulting score is rounded to the nearest integer.

### 6. Credit Score Categories

The credit scores are classified into five categories:

| Category      | Minimum Score | Maximum Score |
| ------------- | ------------: | ------------: |
| SuperPrime    | 720           | 850           |
| Prime         | 660           | 719           |
| Near_Prime    | 620           | 659           |
| Subprime      | 580           | 619           |
| Deep_Subprime | 300           | 579           |

## Project Structure

```text
Bayesian-Decision-Tree-Credit-Scoring/
│
├── dataset/
│   └── credit_risk_cleaned.xlsx
│
├── src/
│   └── bayesian_decision_tree.py
│
├── output/
│   └── Decision_Tree_Parameters.json
│
├── README.md
├── requirements.txt
└── .gitignore
```

## Installation

Clone the repository:

```bash
git clone YOUR_GITHUB_REPOSITORY_URL
```

Navigate to the project directory:

```bash
cd Bayesian-Decision-Tree-Credit-Scoring
```

Install the required dependencies:

```bash
pip install -r requirements.txt
```

## Running the Project

Run the Python script from the root directory:

```bash
python src/bayesian_decision_tree.py
```

The script reads the dataset, trains the Decision Tree, estimates Bayesian-smoothed default probabilities, calculates leaf-level credit scores, and exports the extracted model parameters.

The `output` directory is automatically created if it does not already exist.

## Output

The main output file is:

`output/Decision_Tree_Parameters.json`

The JSON file contains:

- Decision Tree node structure.
- Node IDs and child-node relationships.
- Split feature names and thresholds.
- Class counts and class probabilities.
- Raw default probabilities for leaf nodes.
- Bayesian-smoothed default probabilities.
- Leaf-level log-odds.
- Leaf-level credit scores.
- Credit score scaling parameters.
- Credit score boundaries (defined minimum: 300, maximum: 850).
- Credit score categories.

## Intended Application: Circom and Groth16

The extracted model parameters are intended to support a future implementation of the fixed credit scoring model in Circom.

The broader objective is to enable verifiable credit scoring, where a fixed model can be evaluated and its computation verified using zero-knowledge proofs.

The Python implementation performs model training, Bayesian probability estimation, credit score calculation, and parameter extraction. The extracted parameters are intended to serve as fixed model parameters for a separate Circom/Groth16 implementation.

The Circom implementation and Groth16 proof generation are separate development stages.

## Dependencies

The project requires the following Python libraries:

- NumPy
- Pandas
- Scikit-learn
- OpenPyXL