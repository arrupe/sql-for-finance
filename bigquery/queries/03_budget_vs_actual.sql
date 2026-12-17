-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- Budget vs Actual Variance, month and YTD  (BigQuery / GoogleSQL)
-- ---------------------------------------------------------------------
-- Question: For the report month and for the year to date, how did
--           each income statement account do against budget, and is
--           the variance favorable or unfavorable?
--
-- How it works:
--   1. Actuals come from the GL. Each account is shown in its natural
--      direction (revenue = credits minus debits, expenses = debits
--      minus credits) so actual and budget are both positive numbers.
--   2. The year-end closing entry (source = 'CLOSE') is excluded,
--      otherwise December would net every account to zero.
--   3. Variance = actual - budget.
--      Revenue over budget is Favorable; expense over budget is
--      Unfavorable. The rule keys off normal_balance.
--   4. A full outer join keeps accounts that have a budget but no
--      activity (or activity but no budget).
--
-- Change the report month in the params CTE.
-- =====================================================================

WITH params AS (
    SELECT
        DATE '2026-11-01'                              AS report_month,
        DATE_TRUNC(DATE '2026-11-01', YEAR)            AS year_start
),

actual_by_month AS (
    SELECT
        DATE_TRUNC(g.entry_date, MONTH)                AS fiscal_month,
        g.account_number,
        SUM(CASE WHEN coa.normal_balance = 'Credit'
                 THEN g.credit - g.debit
                 ELSE g.debit - g.credit END)          AS actual_amount
    FROM sql_for_finance.gl_entries AS g
    JOIN sql_for_finance.chart_of_accounts AS coa
      ON coa.account_number = g.account_number
    WHERE coa.statement = 'Income Statement'
      AND g.source <> 'CLOSE'
    GROUP BY fiscal_month, g.account_number
),

combined AS (
    SELECT
        COALESCE(a.fiscal_month, b.budget_month)      AS fiscal_month,
        COALESCE(a.account_number, b.account_number)  AS account_number,
        COALESCE(a.actual_amount, 0)                  AS actual_amount,
        COALESCE(b.budget_amount, 0)                  AS budget_amount
    FROM actual_by_month AS a
    FULL OUTER JOIN sql_for_finance.budget AS b
      ON  b.budget_month   = a.fiscal_month
      AND b.account_number = a.account_number
),

summarized AS (
    SELECT
        coa.fs_sort,
        coa.fs_line,
        coa.account_number,
        coa.account_name,
        coa.normal_balance,
        SUM(CASE WHEN c.fiscal_month = p.report_month THEN c.actual_amount ELSE 0 END) AS mtd_actual,
        SUM(CASE WHEN c.fiscal_month = p.report_month THEN c.budget_amount ELSE 0 END) AS mtd_budget,
        SUM(c.actual_amount)                                                           AS ytd_actual,
        SUM(c.budget_amount)                                                           AS ytd_budget
    FROM combined AS c
    CROSS JOIN params AS p
    JOIN sql_for_finance.chart_of_accounts AS coa
      ON coa.account_number = c.account_number
    WHERE c.fiscal_month BETWEEN p.year_start AND p.report_month
    GROUP BY coa.fs_sort, coa.fs_line, coa.account_number, coa.account_name, coa.normal_balance
)

SELECT
    fs_line,
    account_number,
    account_name,
    mtd_actual,
    mtd_budget,
    mtd_actual - mtd_budget                                          AS mtd_variance,
    ROUND(100 * SAFE_DIVIDE(mtd_actual - mtd_budget, mtd_budget), 1) AS mtd_variance_pct,
    CASE
        WHEN mtd_actual = mtd_budget THEN 'On budget'
        WHEN (normal_balance = 'Credit') = (mtd_actual > mtd_budget) THEN 'Favorable'
        ELSE 'Unfavorable'
    END                                                              AS mtd_flag,
    ytd_actual,
    ytd_budget,
    ytd_actual - ytd_budget                                          AS ytd_variance,
    ROUND(100 * SAFE_DIVIDE(ytd_actual - ytd_budget, ytd_budget), 1) AS ytd_variance_pct,
    CASE
        WHEN ytd_actual = ytd_budget THEN 'On budget'
        WHEN (normal_balance = 'Credit') = (ytd_actual > ytd_budget) THEN 'Favorable'
        ELSE 'Unfavorable'
    END                                                              AS ytd_flag
FROM summarized
ORDER BY fs_sort, account_number;
