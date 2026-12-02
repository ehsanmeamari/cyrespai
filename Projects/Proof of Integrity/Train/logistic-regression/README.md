# Logistic Regression for Credit Scoring

## Overview

This project implements a Logistic Regression-based credit scoring model using Python and Scikit-learn.

The main objectives are:

- Train a Logistic Regression classifier for credit default prediction.
- Estimate default probabilities based on customer features.
- Calculate and extract the parameters required for credit score calculation based on a predefined score scaling system.
- Extract the trained model parameters, including weights and bias.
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

**Original source:** [OpenML – Dataset 43454](https://www.openml.org/search?id=43454\&type=data)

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

| Parameter      | Value   |
| -------------- | ------- |
| Test size      | 20%     |
| Random state   | 42      |
| Stratification | Enabled |

The training data is used to fit the model and calculate the base default probability (`BASE_PD`).

### 2. Data Preprocessing

The following preprocessing techniques are applied:

- `StandardScaler` for numerical features.
- `OneHotEncoder` for categorical features.
- `handle_unknown="ignore"` to handle unseen categorical values.

### 3. Logistic Regression Model

The model uses Scikit-learn's `LogisticRegression` with the following configuration:

| Parameter          | Value |
| ------------------ | ----- |
| Maximum iterations | 1000  |
| Random state       | 42    |


### 4. Credit Score Calculation

The project calculates and extracts the parameters required for credit score calculation based on a predefined score scaling system.

The main parameters are:

| Parameter   | Value                        |
| ----------- | ---------------------------: |
| PDO         | 20                           |
| Base Score  | 640                          |
| Base PD     | Calculated from training data|

The Base Bad\:Good Odds are calculated as:

$$
BASE\\\_ODDS =
\frac{BASE\\\_PD}{1-BASE\\\_PD}
$$

The score scaling factor is:

$$
Factor = \frac{PDO}{\ln(2)}
$$

The offset is:

$$
Offset = BASE\\\_SCORE +
Factor \times \ln(BASE\\\_ODDS)
$$

The predicted default probability for each customer is obtained from the Logistic Regression model.

The corresponding log-odds are:

$$
LogOdds = \ln\left(
\frac{PD}{1-PD}
\right)
$$

The final credit score is calculated as:

$$
CreditScore = Offset - Factor \times LogOdds
$$

### 5. Credit Score Categories

The credit scores are classified into five  categories:

| Category      | Minimum Score | Maximum Score |
| ------------- | ------------: | ------------: |
| SuperPrime    | 720           | 850           |
| Prime         | 660           | 719           |
| Near_Prime    | 620           | 659           |
| Subprime      | 580           | 619           |
| Deep_Subprime | 300           | 579           |

## Project Structure

```text
Logistic-Regression-Credit-Scoring/
│
├── dataset/
│   └── credit_risk_cleaned.xlsx
│
├── src/
│   └── logistic_regression.py
│
├── output/
│   └── Logistic_Regression_Parameters.json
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
cd Logistic-Regression-Credit-Scoring
```

Install the required dependencies:

```bash
pip install -r requirements.txt
```

## Running the Project

Run the Python script from the root directory:

```bash
python src/logistic_regression.py
```

The script reads the dataset, preprocesses the input features, trains the Logistic Regression model, calculates the parameters required for credit score calculation, extracts the trained model parameters, and exports them into a JSON file.

The `output` directory is automatically created if it does not already exist.

## Output

The main output file is:

`output/Logistic_Regression_Parameters.json`

The JSON file contains:

- Logistic Regression weights (coefficients).
- Bias (intercept).
- PDO.
- Base Score.
- Base PD.
- Base Bad\:Good Odds.
- Factor.
- Offset.
- Credit score boundaries (minimum: 300, maximum: 850).
- Credit score categories.

## Intended Application: Circom and Groth16

The extracted model parameters are intended to support a future implementation of the fixed credit scoring model in Circom.

The broader objective is to enable verifiable credit scoring, where a fixed model can be evaluated and its computation verified using zero-knowledge proofs.

The Python implementation performs model training and parameter extraction. The Circom implementation and Groth16 proof generation are separate development stages.

## Dependencies

The project requires the following Python libraries:

- NumPy
- Pandas
- Scikit-learn
- OpenPyXL