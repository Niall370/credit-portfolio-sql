-- A more complex score should be compared with a simple, relevant baseline.
WITH rules AS (
    SELECT evaluation_period, next_delinquent, 'Payment shortfall only' AS rule,
           payment_shortfall AS alert
    FROM evaluation_pairs
    UNION ALL
    SELECT evaluation_period, next_delinquent, 'Three-signal score >= 2' AS rule,
           CASE WHEN risk_score >= 2 THEN 1 ELSE 0 END AS alert
    FROM evaluation_pairs
), totals AS (
    SELECT evaluation_period, rule, COUNT(*) AS observations,
           SUM(alert) AS alerts, SUM(alert * next_delinquent) AS tp,
           SUM(next_delinquent) AS future_events
    FROM rules GROUP BY evaluation_period, rule
)
SELECT evaluation_period, rule, observations, alerts, tp, future_events,
       ROUND(100.0 * alerts / observations, 2) AS alert_rate_pct,
       ROUND(100.0 * tp / NULLIF(alerts, 0), 2) AS precision_pct,
       ROUND(100.0 * tp / NULLIF(future_events, 0), 2) AS recall_pct,
       ROUND((1.0 * tp / NULLIF(alerts, 0)) /
             NULLIF(1.0 * future_events / observations, 0), 2) AS lift
FROM totals
ORDER BY evaluation_period, rule;
