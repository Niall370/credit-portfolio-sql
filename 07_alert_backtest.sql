-- Backtest fixed rules (score >= 1, 2 or 3); 2 is the illustrative primary rule.
-- No fitting is performed. Development and holdout are reported separately.
WITH thresholds AS (
    SELECT 1 AS threshold UNION ALL SELECT 2 UNION ALL SELECT 3
), confusion AS (
    SELECT e.evaluation_period, t.threshold,
           COUNT(*) AS observations,
           SUM(CASE WHEN e.risk_score >= t.threshold AND e.next_delinquent = 1 THEN 1 ELSE 0 END) AS tp,
           SUM(CASE WHEN e.risk_score >= t.threshold AND e.next_delinquent = 0 THEN 1 ELSE 0 END) AS fp,
           SUM(CASE WHEN e.risk_score < t.threshold AND e.next_delinquent = 1 THEN 1 ELSE 0 END) AS fn,
           SUM(CASE WHEN e.risk_score < t.threshold AND e.next_delinquent = 0 THEN 1 ELSE 0 END) AS tn
    FROM evaluation_pairs AS e CROSS JOIN thresholds AS t
    GROUP BY e.evaluation_period, t.threshold
)
SELECT evaluation_period, threshold, observations, tp, fp, fn, tn,
       ROUND(100.0 * (tp + fp) / observations, 2) AS alert_rate_pct,
       ROUND(100.0 * tp / NULLIF(tp + fp, 0), 2) AS precision_pct,
       ROUND(100.0 * tp / NULLIF(tp + fn, 0), 2) AS recall_pct,
       ROUND(100.0 * (tp + fn) / observations, 2) AS baseline_event_rate_pct,
       ROUND((1.0 * tp / NULLIF(tp + fp, 0)) / NULLIF(1.0 * (tp + fn) / observations, 0), 2) AS lift
FROM confusion
ORDER BY evaluation_period, threshold;
