-- In the latest available month, where is delinquency concentrated?
-- CASE creates interpretable bands, including exactly 75% in the top band.
WITH segments AS (
    SELECT *, CASE WHEN utilization < 0.30 THEN '1: Below 30%'
                   WHEN utilization < 0.50 THEN '2: 30-49.99%'
                   WHEN utilization < 0.75 THEN '3: 50-74.99%'
                   ELSE '4: 75% and above' END AS utilization_band
    FROM account_month_features
    WHERE month = (SELECT MAX(month) FROM monthly_statements)
)
SELECT utilization_band,
       COUNT(*) AS accounts,
       ROUND(SUM(balance_pence) / 100.0, 2) AS outstanding_gbp,
       SUM(delinquent) AS delinquent_accounts,
       ROUND(100.0 * AVG(delinquent), 2) AS delinquency_rate_pct
FROM segments
GROUP BY utilization_band
ORDER BY utilization_band;
