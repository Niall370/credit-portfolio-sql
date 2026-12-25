# Credit Card Portfolio Analysis

## Overview
This project explores how SQL can be used to analyse credit
risk in retail banking. It uses a synthetic dataset of
1,600 customers, 2,000 credit card accounts and 17,842
monthly account records.

## Method
- Created a relational database using SQLite.
- Used SQL joins, aggregations and window functions to
  analyse credit utilisation, outstanding balances and
  missed payments.
- Calculated transition probabilities between delinquency
  states.
- Developed a simple risk score based on credit utilisation
  and payment behaviour.
- Evaluated the score using precision and recall.

## Results
Accounts using at least 75% of their credit limit had a
delinquency rate of 45.07%, compared to 4.39% for accounts
using less than 30%.

A simple rule based on payment shortfalls achieved 44.94%
precision and 77.29% recall, outperforming the three-factor
risk score on both measures.

As the data is synthetic, these results do not represent
actual banking performance.

## Technologies
- SQL
- SQLite
- Python

## How to Run
python run_analysis.py
python test_analysis.py

Results are saved in the results folder.
No additional Python packages are required.
