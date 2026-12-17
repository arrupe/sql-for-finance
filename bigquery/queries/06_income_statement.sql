-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- Income Statement, single period with subtotals  (BigQuery / GoogleSQL)
-- ---------------------------------------------------------------------
-- Question: For a chosen period, what were revenue, gross profit,
--           operating income, and net income?
--
-- Setup that makes this work:
--   The chart_of_accounts table maps every P&L account to an fs_line
--   (Revenue, Cost of Revenue, Operating Expenses, Other Income
--   (Expense)) and an fs_sort order. Adding a new GL account only
--   needs a new row in that table; this query does not change.
--
-- How it works:
--   1. signed_amount = credits - debits, so income is positive and
--      expense is negative. Net income is just the sum of everything.
--   2. Account detail rows show natural (positive) amounts so the
--      statement reads like a normal P&L. Other Income (Expense)
--      shows signed amounts since it mixes income and expense.
--   3. Subtotal rows are built from one totals CTE and stacked with
--      UNION ALL, then ordered with a sort key.
--   4. The closing entry (source = 'CLOSE') is excluded so a full
--      fiscal year still shows its activity.
--
-- Change the period in the params CTE.
-- =====================================================================

WITH params AS (
    SELECT
        DATE '2026-01-01' AS period_start,
        DATE '2026-11-30' AS period_end
),

activity AS (
    SELECT
        coa.fs_line,
        coa.fs_sort,
        coa.account_number,
        coa.account_name,
        SUM(g.credit - g.debit) AS signed_amount
    FROM sql_for_finance.gl_entries AS g
    CROSS JOIN params AS p
    JOIN sql_for_finance.chart_of_accounts AS coa
      ON coa.account_number = g.account_number
    WHERE coa.statement = 'Income Statement'
      AND g.source <> 'CLOSE'
      AND g.entry_date BETWEEN p.period_start AND p.period_end
    GROUP BY coa.fs_line, coa.fs_sort, coa.account_number, coa.account_name
),

totals AS (
    SELECT
        SUM(CASE WHEN fs_line = 'Revenue'                THEN  signed_amount ELSE 0 END) AS revenue,
        SUM(CASE WHEN fs_line = 'Cost of Revenue'        THEN -signed_amount ELSE 0 END) AS cost_of_revenue,
        SUM(CASE WHEN fs_line = 'Operating Expenses'     THEN -signed_amount ELSE 0 END) AS operating_expenses,
        SUM(CASE WHEN fs_line = 'Other Income (Expense)' THEN  signed_amount ELSE 0 END) AS other_income
    FROM activity
),

detail_lines AS (
    SELECT
        fs_sort + ROW_NUMBER() OVER (PARTITION BY fs_line ORDER BY account_number) AS sort_key,
        CONCAT('    ', account_name)                                            AS line_item,
        CASE WHEN fs_line IN ('Revenue', 'Other Income (Expense)') THEN signed_amount
             ELSE -signed_amount END                                            AS amount
    FROM activity
),

header_lines AS (
    SELECT DISTINCT
        fs_sort                AS sort_key,
        fs_line                AS line_item,
        CAST(NULL AS NUMERIC)  AS amount
    FROM activity
),

subtotal_lines AS (
              SELECT 199 AS sort_key, 'Total Revenue' AS line_item, revenue AS amount FROM totals
    UNION ALL SELECT 299, 'Total Cost of Revenue',        cost_of_revenue FROM totals
    UNION ALL SELECT 300, 'GROSS PROFIT',                 revenue - cost_of_revenue FROM totals
    UNION ALL SELECT 499, 'Total Operating Expenses',     operating_expenses FROM totals
    UNION ALL SELECT 500, 'OPERATING INCOME',             revenue - cost_of_revenue - operating_expenses FROM totals
    UNION ALL SELECT 699, 'Total Other Income (Expense)', other_income FROM totals
    UNION ALL SELECT 900, 'NET INCOME',                   revenue - cost_of_revenue - operating_expenses + other_income FROM totals
),

statement AS (
              SELECT sort_key, line_item, amount FROM header_lines
    UNION ALL SELECT sort_key, line_item, amount FROM detail_lines
    UNION ALL SELECT sort_key, line_item, amount FROM subtotal_lines
)

SELECT
    s.line_item,
    s.amount,
    ROUND(100 * SAFE_DIVIDE(s.amount, t.revenue), 1) AS pct_of_revenue
FROM statement AS s
CROSS JOIN totals AS t
ORDER BY s.sort_key;
