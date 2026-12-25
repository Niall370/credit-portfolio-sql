-- How is the credit portfolio changing over time?
SELECT month,
       COUNT(*) AS active_accounts,
       COUNT(DISTINCT customer_id) AS active_customers,
       ROUND(SUM(balance_pence) / 100.0, 2) AS outstanding_gbp,
       ROUND(100.0 * SUM(balance_pence) / SUM(credit_limit_pence), 2) AS weighted_utilization_pct,
       SUM(delinquent) AS delinquent_accounts,
       ROUND(100.0 * AVG(delinquent), 2) AS delinquency_rate_pct,
       ROUND(SUM(CASE WHEN delinquent = 1 THEN balance_pence ELSE 0 END) / 100.0, 2) AS delinquent_balance_gbp
FROM account_month_features
GROUP BY month
ORDER BY month;
