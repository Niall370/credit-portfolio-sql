-- Compare cohorts at the same age, rather than in the same calendar month.
-- All Q1-Q3 2025 cohorts have reached months-on-book 0 to 3 by December.
SELECT opened_month, months_on_book,
       COUNT(*) AS accounts,
       SUM(delinquent) AS delinquent_accounts,
       ROUND(100.0 * AVG(delinquent), 2) AS delinquency_rate_pct
FROM account_month_features
WHERE months_on_book BETWEEN 0 AND 3
GROUP BY opened_month, months_on_book
ORDER BY opened_month, months_on_book;
