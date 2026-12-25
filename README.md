# Credit Card Portfolio | SQL Risk Analytics

A reproducible SQL case study of a synthetic UK retail banking credit-card portfolio. The objective is to understand how credit exposure and payment behaviour evolve over time, and evaluate whether a transparent set of account-level warning signals can identify emerging delinquency.

**Tools:** SQLite · SQL (joins, CTEs, window functions, views, conditional aggregation) · Python standard library (data generation, exports and tests)

**Data:** 1,600 synthetic customers · 2,000 credit-card accounts · 17,842 monthly account statements · January–December 2025.

No real customer records or bank data are used. This is an independent educational simulation, not affiliated with any bank.

## Business questions

1. How much credit exposure is outstanding, and what proportion of accounts are delinquent?
2. Which credit-utilisation groups have the highest delinquency rates?
3. How do accounts move between delinquency states from month to month?
4. How do opening cohorts compare at the same age?
5. How accurately can observable warning signals identify accounts becoming 30+ days past due the following month?

## Database design

```mermaid
erDiagram
    CUSTOMERS ||--o{ ACCOUNTS : owns
    ACCOUNTS ||--o{ MONTHLY_STATEMENTS : has
    CUSTOMERS {
        integer customer_id PK
        text region
    }
    ACCOUNTS {
        integer account_id PK
        integer customer_id FK
        text opened_month
        integer credit_limit_pence
    }
    MONTHLY_STATEMENTS {
        integer account_id PK, FK
        text month PK
        integer balance_pence
        integer minimum_due_pence
        integer paid_pence
        integer days_past_due
    }
```

The account table has one row per card account. The statements table has one row per account per month, identified by the composite primary key `(account_id, month)`. Keeping customer and account details separate avoids repeated customer information.

All monetary values are stored as integer pence to avoid floating-point rounding in currency storage. Month labels use the first day of the month (e.g. `2025-12-01`) to represent a month-end observation; they are not transaction timestamps.

| Table / view | Purpose |
|---|---|
| `customers` | Synthetic customer IDs and regions |
| `accounts` | Account IDs, owner, opening month and credit limit |
| `monthly_statements` | Snapshot balance, scheduled minimum payment, amount paid toward that minimum and days past due (DPD) |
| `account_month_features` | Joined snapshots with utilisation, payment ratio, delinquency status and prior-month features |
| `early_warning_scores` | Three interpretable warning indicators, using only current and past snapshots |
| `evaluation_pairs` | Current features joined to the exact next-month outcome for historical evaluation |

## Analytical results

### 1. Portfolio overview — December 2025

| Measure | Result |
|---|---:|
| Active card accounts | 2,000 |
| Active customers | 1,600 |
| Outstanding balances | £4,147,208.77 |
| Weighted credit utilisation | 47.96% |
| Accounts 30+ DPD | 261 |
| Account delinquency rate | 13.05% |
| Balances on delinquent accounts | £821,266.23 |

Weighted utilisation is total outstanding balance divided by total credit limit, not the unweighted average of account percentages. Delinquent balances represent exposure on delinquent accounts, not realised loss or expected credit loss.

Source: [portfolio overview results](results/02_portfolio_overview.csv).

### 2. Utilisation segmentation — December 2025

| Credit utilised | Accounts | 30+ DPD rate |
|---|---:|---:|
| Below 30% | 524 | 4.39% |
| 30–49.99% | 565 | 5.84% |
| 50–74.99% | 627 | 12.28% |
| 75% and above | 284 | 45.07% |

The high-utilisation group has a much higher observed delinquency rate in the simulation. This is a descriptive association, not proof that utilisation causes delinquency.

Source: [utilisation segments](results/03_utilization_segments.csv).

### 3. Delinquency transition matrix

Observed transitions from August–November snapshots to the following calendar month. Rows give the starting state; columns give the next state. Each row is a conditional probability distribution.

| From / to | Current | 1–29 DPD | 30–59 DPD | 60+ DPD |
|---|---:|---:|---:|---:|
| Current | 87.44% | 10.99% | 1.57% | 0.00% |
| 1–29 DPD | 53.15% | 0.00% | 46.85% | 0.00% |
| 30–59 DPD | 39.47% | 0.00% | 0.00% | 60.53% |
| 60+ DPD | 37.57% | 0.00% | 0.00% | 62.43% |

Using `LEAD()` provides the next snapshot for each account; an explicit calendar-month check prevents a data gap from being mistaken for a one-month transition. This resembles an empirical Markov transition matrix, but no assumption of time homogeneity or Markovian dynamics is required to calculate it.

The simulated payment mechanism makes several transitions zero. That structure should not be assumed for real credit-card accounts.

Source: [roll rate results](results/04_delinquency_roll_rates.csv).

### 4. Vintage analysis

Account cohorts are grouped by their opening month and compared during their first four months on book (0–3). For example, the January cohort's rate was 1.05% in month 0 and 10.06% in month 3. This separates portfolio age from calendar-time growth.

Source: [vintage analysis](results/05_vintage_analysis.csv).

### 5. Emerging delinquency: a rule-based early-warning score

For an account not already 30+ DPD and with an observed prior month, assign one point for each:

- Credit utilisation at least 75%.
- Payment towards the minimum due is less than 100% of that minimum.
- Credit utilisation rose by at least 10 percentage points from the previous month.

```text
Risk score = high utilisation + payment shortfall + rising utilisation
Range: 0 to 3
Primary illustrative alert: score >= 2
Outcome: becoming 30+ DPD at the next monthly snapshot
```

Example: a £2,000 balance on a £2,500 credit limit is 80% utilised. If the previous month's utilisation was 65% and the account paid £40 of its £60 minimum payment, all three signals are present and the score is 3.

The SQL score does not access future information. A separate view joins it to the next-month outcome only for evaluation. February–September feature months form the development period. October–November feature months are a later, temporal holdout. December is available for current monitoring, but has no January outcome; it is excluded from evaluation.

The rule is fixed for illustration, not fitted to training data. The same accounts can appear in both periods, and repeated account-month observations are not statistically independent.

#### Holdout backtest

The holdout contains 3,492 eligible account-month observations, of which 207 become delinquent next month (baseline **5.93%**).

| Alert threshold | Alerts | Precision | Recall | Lift over baseline |
|---|---:|---:|---:|---:|
| Score ≥ 1 | 1,116 | 15.68% | 84.54% | 2.65× |
| **Score ≥ 2** | **232** | **39.22%** | **43.96%** | **6.62×** |
| Score ≥ 3 | 42 | 66.67% | 13.53% | 11.25× |

The primary threshold of 2 flags 6.64% of eligible observations. Of 232 alerts, 91 become delinquent and 141 do not. It misses 116 of the 207 future events. Higher thresholds concentrate the alerts but miss more events; the choice of threshold would depend on the costs of reviewing alerts and missing events.

Precision = true positives / all alerts. Recall = true positives / all future delinquency events. Lift = precision / baseline event rate.

#### Comparison with a simple baseline

An alert based solely on a payment shortfall flags 356 holdout observations, with 160 true positives: 44.94% precision and 77.29% recall (10.19% alert rate). It outperforms the three-signal threshold of 2 on both precision and recall, although it requires more reviews. This is a useful negative finding: the extra signals do not demonstrate an improvement over the simpler payment-based rule. Equal alert budgets should be compared before choosing a rule.

Source: [baseline comparison](results/10_baseline_comparison.csv).

Source: [score group performance](results/06_score_validation.csv), [backtest results](results/07_alert_backtest.csv).

The latest December snapshot has 121 illustrative alerts. No claims are made about these alerts' accuracy because future outcomes are unavailable.

## Run the project

### Option A — Python (no extra packages required)

Extract the project, open its folder in VS Code, and open the terminal. The pre-built SQLite database is included.

On Windows:

```powershell
py run_analysis.py
py test_analysis.py
```

If `py` is unavailable but Python is installed, use `python` instead. On systems with `python3`, use that command.

The scripts run the SQL files, export CSVs to `results/`, check data integrity, reconcile the portfolio totals and verify key calculation arithmetic. To rebuild the synthetic database with the fixed random seed:

```powershell
py build_database.py
py run_analysis.py
py test_analysis.py
```

Python is used only for the synthetic data, file export and tests. The analysis is written in SQL.

### Option B — Run SQL directly

Open `credit_portfolio.sqlite` with a SQLite-compatible SQL editor such as DB Browser for SQLite. Open its Execute SQL workspace, paste a query from the numbered files in `sql/`, and execute it. The database already contains the tables and views. Start with `02_portfolio_overview.sql`.

Do not run `00_schema.sql` against the pre-built database; it creates the tables and indexes for a new database. `01_features.sql` defines the views that the other query files use.

## Repository structure

```text
credit-portfolio-sql/
├── README.md
├── SQL_WALKTHROUGH.md          # Learning guide and interview questions
├── credit_portfolio.sqlite    # Ready-to-query database
├── build_database.py          # Reproducible synthetic data generator
├── run_analysis.py            # Executes SQL and exports results
├── test_analysis.py           # Independent calculation and integrity checks
├── sql/
│   ├── 00_schema.sql
│   ├── 01_features.sql
│   ├── 02_portfolio_overview.sql
│   ├── 03_utilization_segments.sql
│   ├── 04_delinquency_roll_rates.sql
│   ├── 05_vintage_analysis.sql
│   ├── 06_score_validation.sql
│   ├── 07_alert_backtest.sql
│   ├── 08_latest_monitoring.sql
│   ├── 09_data_quality.sql
│   └── 10_baseline_comparison.sql
└── results/                  # CSV output from each analytical query
```

## Limitations and future work

- All data are synthetic. The generator intentionally relates utilisation, stress, payment shortfalls and delinquency. The observed performance is partly a consequence of those assumptions; it cannot establish predictive effectiveness on real banking data.
- The data represent account-month snapshots, not a fully reconciled transaction ledger. DPD advances in approximate monthly increments; the simulation simplifies arrears and curing when the minimum is paid. There are no closures, charge-offs, changing credit limits or actual loss outcomes.
- The 30+ DPD definition is a chosen monitoring threshold, not a regulatory definition of default.
- In real data, check missing values and accounts leaving the portfolio, assess leakage and stability, validate on independent periods, quantify uncertainty at customer level and review outcomes across relevant groups.
- Extend the analysis by comparing rules at equal alert budgets, investigating alternative thresholds or evaluating another out-of-time period. A real decision system would need much more validation and governance.

## Reproducibility

The database was generated with seed 42. The included CSVs were generated from that database; schema checks, foreign-key checks, integrity checks, segment reconciliation, roll-rate row sums and independent backtest arithmetic checks passed.

