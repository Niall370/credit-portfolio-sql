-- Each check should return zero failures. Accounts are assumed open through Dec 2025.
SELECT 'foreign_key_violations' AS check_name, COUNT(*) AS failures FROM pragma_foreign_key_check
UNION ALL
SELECT 'snapshots_before_opening', COUNT(*)
FROM monthly_statements s JOIN accounts a USING (account_id) WHERE s.month < a.opened_month
UNION ALL
SELECT 'missing_monthly_snapshots', COUNT(*) FROM (
    SELECT a.account_id
    FROM accounts a LEFT JOIN monthly_statements s USING (account_id)
    GROUP BY a.account_id
    HAVING COUNT(s.month) != 13 - CAST(strftime('%m', a.opened_month) AS INTEGER)
        OR MIN(s.month) != a.opened_month OR MAX(s.month) != '2025-12-01'
)
UNION ALL
SELECT 'balance_over_credit_limit', COUNT(*)
FROM monthly_statements s JOIN accounts a USING (account_id) WHERE s.balance_pence > a.credit_limit_pence
UNION ALL
SELECT 'invalid_payment_dpd_combination', COUNT(*)
FROM monthly_statements WHERE (paid_pence = minimum_due_pence AND days_past_due != 0)
                          OR (paid_pence < minimum_due_pence AND days_past_due = 0)
UNION ALL
SELECT 'invalid_evaluation_row', COUNT(*) FROM evaluation_pairs
WHERE month >= '2025-12-01' OR days_past_due >= 30
   OR risk_score NOT BETWEEN 0 AND 3 OR outcome_month != date(month, '+1 month');
