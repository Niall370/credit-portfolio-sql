-- Transition matrix: Aug-Nov starting states -> next month's state.
-- LEAD accesses the next row; check its month so gaps are never treated as monthly transitions.
WITH buckets AS (
    SELECT '0: Current' AS state UNION ALL SELECT '1: 1-29 DPD'
    UNION ALL SELECT '2: 30-59 DPD' UNION ALL SELECT '3: 60+ DPD'
), states AS (
    SELECT account_id, month,
           CASE WHEN days_past_due = 0 THEN '0: Current'
                WHEN days_past_due < 30 THEN '1: 1-29 DPD'
                WHEN days_past_due < 60 THEN '2: 30-59 DPD'
                ELSE '3: 60+ DPD' END AS starting_state
    FROM monthly_statements
), transitions AS (
    SELECT *, LEAD(month) OVER w AS next_month,
              LEAD(starting_state) OVER w AS ending_state
    FROM states
    WINDOW w AS (PARTITION BY account_id ORDER BY month)
), counts AS (
    SELECT starting_state, ending_state, COUNT(*) AS transitions
    FROM transitions
    WHERE month BETWEEN '2025-08-01' AND '2025-11-01'
      AND next_month = date(month, '+1 month')
    GROUP BY starting_state, ending_state
), complete_matrix AS (
    SELECT b1.state AS starting_state, b2.state AS ending_state,
           COALESCE(c.transitions, 0) AS transitions
    FROM buckets b1 CROSS JOIN buckets b2
    LEFT JOIN counts c ON c.starting_state = b1.state AND c.ending_state = b2.state
)
SELECT starting_state, ending_state, transitions,
       ROUND(100.0 * transitions / NULLIF(SUM(transitions) OVER (PARTITION BY starting_state), 0), 2) AS roll_rate_pct
FROM complete_matrix
ORDER BY starting_state, ending_state;
