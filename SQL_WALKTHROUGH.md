# Learn the project

The project is about conditional probability and changing credit exposure, not advanced machine learning. Start by running each example against the included SQLite database. These are deliberately short queries you can understand before opening the full analysis files.

## 1. Inspect the data

```sql
SELECT * FROM accounts LIMIT 5;
SELECT * FROM monthly_statements LIMIT 10;
```

One account can have many monthly statements. The combination of account ID and month identifies a row. A customer can have multiple accounts.

## 2. Join tables

```sql
SELECT a.account_id, a.credit_limit_pence / 100.0 AS limit_gbp,
       s.month, s.balance_pence / 100.0 AS balance_gbp
FROM accounts a
JOIN monthly_statements s ON a.account_id = s.account_id
LIMIT 10;
```

The monthly statement doesn't store the limit. Joining it to the account table lets you calculate utilisation.

## 3. Compute a feature with CASE and a ratio

```sql
SELECT account_id, month,
       ROUND(100.0 * balance_pence / credit_limit_pence, 2) AS utilisation_pct,
       CASE WHEN days_past_due >= 30 THEN 1 ELSE 0 END AS delinquent
FROM account_month_features
LIMIT 10;
```

For a £750 outstanding balance on a £1,000 limit, utilisation is 75%. The binary variable I(DPD >= 30) is 1 when an account is delinquent and 0 otherwise.

## 4. Calculate delinquency as a sample proportion

```sql
SELECT month,
       COUNT(*) AS accounts,
       SUM(delinquent) AS delinquent_accounts,
       ROUND(100.0 * AVG(delinquent), 2) AS delinquency_pct
FROM account_month_features
GROUP BY month
ORDER BY month;
```

The mean of a 0/1 indicator equals the fraction of observations equal to 1. For December, 261 / 2,000 = 13.05%. This is the sample estimate of the probability a randomly chosen active account is delinquent at that snapshot.

## 5. Measure change with LAG

```sql
SELECT account_id, month, ROUND(utilization * 100, 2) AS utilisation_pct,
       ROUND(LAG(utilization) OVER (
           PARTITION BY account_id ORDER BY month
       ) * 100, 2) AS previous_pct
FROM account_month_features
WHERE account_id = 1
ORDER BY month;
```

`PARTITION BY` keeps each account's history separate. `ORDER BY` sorts months. `LAG` reads the previous row. The first observation has no previous month, so the result is NULL. The project also checks that the previous row is the previous calendar month before calculating change.

For a move from 60% to 75%, the difference is 15 percentage points (not a 15% relative increase).

## 6. Conditional probability through roll rates

Open `04_delinquency_roll_rates.sql`. This query uses `LEAD` to look at the next observation. It uses a window sum to count all transitions from a given starting state, giving an empirical conditional probability.

For accounts starting in the 1–29 DPD group, 327 of 698 transitions ended in 30–59 DPD:

```text
P(next = 30–59 DPD | current = 1–29 DPD) = 327 / 698 = 46.85%
```

This is not a forecast calibrated to reality, but demonstrates the probability calculation.

## 7. Build a score from indicator functions

Open `01_features.sql` to see the three signals.

```sql
SELECT account_id, month, high_utilization, payment_shortfall,
       rising_utilization, risk_score
FROM early_warning_scores
WHERE month = '2025-12-01'
ORDER BY risk_score DESC
LIMIT 10;
```

Each signal is 0 or 1. Adding the three signals creates an integer between 0 and 3. The next-month label is deliberately kept separate so the score cannot use information from the future.

## 8. Evaluate using a confusion matrix

For the primary score >= 2 rule during the October–November holdout:

|  | Future delinquency | No future delinquency |
|---|---:|---:|
| Alert | 91 (TP) | 141 (FP) |
| No alert | 116 (FN) | 3,144 (TN) |

- Precision = 91 / (91 + 141) = 39.22%.
- Recall = 91 / (91 + 116) = 43.96%.
- Baseline = 207 / 3,492 = 5.93%.
- Lift = (91 / 232) / (207 / 3,492) = 6.62.

Why not use accuracy alone? Always predicting no delinquency would achieve 94.07% accuracy in this holdout, despite identifying zero of the events.

## Things to try yourself

1. Change a utilisation-band threshold in `03_utilization_segments.sql`. How do the group sizes and rates change?
2. Write a query calculating total credit limits by month from `account_month_features`.
3. Compare vintage rates at months-on-book 1 vs 3.
4. Calculate the holdout precision and recall using only the payment-shortfall signal:

```sql
-- Try it without looking at the backtest query first.
SELECT payment_shortfall,
       COUNT(*) AS observations,
       SUM(next_delinquent) AS future_events,
       ROUND(100.0 * AVG(next_delinquent), 2) AS event_rate_pct
FROM evaluation_pairs
WHERE evaluation_period = 'Holdout (Oct-Nov)'
GROUP BY payment_shortfall;
```

   Precision is the rate in the payment_shortfall = 1 group; recall is that group's future events divided by future events across both groups. Does the three-signal score justify its added complexity? Compare at similar alert volumes before making a decision.

5. Change the alert threshold in the latest monitoring query from 2 to 3. Explain why the number of alerts falls.

## Interview questions

**Why SQL rather than Python for this project?** SQL can perform the joins, aggregation and time-based feature engineering directly in a relational database. Python is just the lightweight wrapper here.

**Why store balances in pence?** Integers preserve exact stored currency amounts; ratios convert to floating point only where appropriate.

**Why use a temporal holdout instead of randomly splitting statement rows?** A random row split can mix later and earlier records, hiding changes over time. Holding out later months more closely resembles evaluating a rule on future observations. It does not ensure independent customers or prove generalisation to real data.

**What is data leakage?** Using future information when constructing a feature for a prediction made earlier. Here, the score uses only the feature month and its prior month, while the outcome is joined separately from the next month.

**What would you change before using this in real banking?** Use appropriately authorised, representative real data; define the target and data availability carefully; validate across time and relevant populations; compare simple baselines; and evaluate operational costs, fairness and model governance. The simulated results are not evidence of real-world performance.
