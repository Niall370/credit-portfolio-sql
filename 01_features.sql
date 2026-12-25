-- Views are reusable named queries; nothing here trains a predictive model.
CREATE VIEW IF NOT EXISTS account_month_features AS
WITH base AS (
    SELECT s.account_id, a.customer_id, c.region, a.opened_month, s.month,
           a.credit_limit_pence, s.balance_pence, s.minimum_due_pence,
           s.paid_pence, s.days_past_due,
           1.0 * s.balance_pence / a.credit_limit_pence AS utilization,
           CASE WHEN s.minimum_due_pence > 0
                THEN 1.0 * s.paid_pence / s.minimum_due_pence
                ELSE 1.0 END AS payment_ratio,
           CASE WHEN s.days_past_due >= 30 THEN 1 ELSE 0 END AS delinquent,
           12 * (CAST(strftime('%Y', s.month) AS INTEGER) - CAST(strftime('%Y', a.opened_month) AS INTEGER))
              + CAST(strftime('%m', s.month) AS INTEGER) - CAST(strftime('%m', a.opened_month) AS INTEGER) AS months_on_book
    FROM monthly_statements AS s
    JOIN accounts AS a ON s.account_id = a.account_id
    JOIN customers AS c ON a.customer_id = c.customer_id
), history AS (
    SELECT base.*,
           LAG(month) OVER (PARTITION BY account_id ORDER BY month) AS previous_month,
           LAG(utilization) OVER (PARTITION BY account_id ORDER BY month) AS previous_utilization
    FROM base
)
SELECT history.*,
       CASE WHEN previous_month = date(month, '-1 month')
            THEN utilization - previous_utilization END AS utilization_change
FROM history;

-- Score uses ONLY information available at the snapshot date.
-- Require one exact prior month and exclude already 30+ DPD accounts.
CREATE VIEW IF NOT EXISTS early_warning_scores AS
WITH signals AS (
    SELECT account_id, customer_id, month, utilization, payment_ratio,
           utilization_change, days_past_due,
           CASE WHEN utilization >= 0.75 THEN 1 ELSE 0 END AS high_utilization,
           CASE WHEN payment_ratio < 1.0 THEN 1 ELSE 0 END AS payment_shortfall,
           CASE WHEN ROUND(utilization_change, 8) >= 0.10 THEN 1 ELSE 0 END AS rising_utilization
    FROM account_month_features
    WHERE delinquent = 0 AND utilization_change IS NOT NULL
)
SELECT signals.*,
       high_utilization + payment_shortfall + rising_utilization AS risk_score
FROM signals;

-- Outcome is joined explicitly from EXACTLY the next calendar month.
-- December observations have no January label and are not evaluated.
CREATE VIEW IF NOT EXISTS evaluation_pairs AS
SELECT e.*, next_snapshot.month AS outcome_month,
       next_snapshot.days_past_due AS next_days_past_due,
       CASE WHEN next_snapshot.days_past_due >= 30 THEN 1 ELSE 0 END AS next_delinquent,
       CASE WHEN e.month < '2025-10-01' THEN 'Development (Feb-Sep)'
            ELSE 'Holdout (Oct-Nov)' END AS evaluation_period
FROM early_warning_scores AS e
JOIN monthly_statements AS next_snapshot
  ON next_snapshot.account_id = e.account_id
 AND next_snapshot.month = date(e.month, '+1 month');
