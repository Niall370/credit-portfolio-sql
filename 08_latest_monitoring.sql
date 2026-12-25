-- Example monitoring list at the latest snapshot: no future information.
-- Synthetic IDs only. An alert is not a lending or account decision.
SELECT account_id, customer_id, month, ROUND(utilization * 100, 2) AS utilization_pct,
       ROUND(payment_ratio * 100, 2) AS minimum_paid_pct,
       ROUND(utilization_change * 100, 2) AS utilization_change_pp,
       days_past_due, high_utilization, payment_shortfall, rising_utilization, risk_score
FROM early_warning_scores
WHERE month = (SELECT MAX(month) FROM monthly_statements)
  AND risk_score >= 2
ORDER BY risk_score DESC, utilization DESC, account_id;
