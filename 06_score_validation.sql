-- Does next-month delinquency increase with the number of warning signals?
-- Denominators are account-month observations, not unique customers.
WITH score_groups AS (
    SELECT evaluation_period, risk_score, COUNT(*) AS observations,
           SUM(next_delinquent) AS future_delinquencies,
           AVG(next_delinquent) AS event_rate
    FROM evaluation_pairs
    GROUP BY evaluation_period, risk_score
), baseline AS (
    SELECT evaluation_period, AVG(next_delinquent) AS portfolio_event_rate
    FROM evaluation_pairs
    GROUP BY evaluation_period
)
SELECT g.evaluation_period, g.risk_score, g.observations, g.future_delinquencies,
       ROUND(100.0 * g.event_rate, 2) AS next_month_delinquency_pct,
       ROUND(g.event_rate / NULLIF(b.portfolio_event_rate, 0), 2) AS lift_vs_baseline
FROM score_groups AS g
JOIN baseline AS b ON g.evaluation_period = b.evaluation_period
ORDER BY g.evaluation_period, g.risk_score;
