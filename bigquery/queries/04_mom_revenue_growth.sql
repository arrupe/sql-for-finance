-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- Month-over-Month Revenue Growth  (BigQuery / GoogleSQL)
-- ---------------------------------------------------------------------
-- Question: How is revenue trending month to month, and how does each
--           month compare to the same month last year?
--
-- How it works:
--   1. Monthly revenue is summed from GL accounts mapped to the
--      'Revenue' line (credits minus debits), excluding the year-end
--      closing entry.
--   2. Window functions do the comparisons:
--        LAG(revenue, 1)   prior month, for MoM change
--        LAG(revenue, 12)  same month last year, for YoY change
--        AVG over 3 rows   3-month rolling average to smooth noise
--        SUM over year     running year-to-date total
--   3. SAFE_DIVIDE returns NULL instead of erroring on the first
--      month, when there is no prior period.
-- =====================================================================

WITH monthly_revenue AS (
    SELECT
        DATE_TRUNC(g.entry_date, MONTH) AS revenue_month,
        SUM(g.credit - g.debit)         AS revenue
    FROM sql_for_finance.gl_entries AS g
    JOIN sql_for_finance.chart_of_accounts AS coa
      ON coa.account_number = g.account_number
    WHERE coa.fs_line = 'Revenue'
      AND g.source <> 'CLOSE'
    GROUP BY revenue_month
),

with_windows AS (
    SELECT
        revenue_month,
        revenue,
        LAG(revenue, 1)  OVER (ORDER BY revenue_month) AS prior_month_revenue,
        LAG(revenue, 12) OVER (ORDER BY revenue_month) AS prior_year_revenue,
        AVG(revenue) OVER (ORDER BY revenue_month
                           ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS rolling_3mo_avg,
        SUM(revenue) OVER (PARTITION BY EXTRACT(YEAR FROM revenue_month)
                           ORDER BY revenue_month)                   AS ytd_revenue
    FROM monthly_revenue
)

SELECT
    FORMAT_DATE('%Y-%m', revenue_month)                                       AS month,
    revenue,
    prior_month_revenue,
    revenue - prior_month_revenue                                             AS mom_change,
    ROUND(100 * SAFE_DIVIDE(revenue - prior_month_revenue, prior_month_revenue), 1) AS mom_growth_pct,
    prior_year_revenue,
    ROUND(100 * SAFE_DIVIDE(revenue - prior_year_revenue, prior_year_revenue), 1)   AS yoy_growth_pct,
    ROUND(rolling_3mo_avg, 2)                                                 AS rolling_3mo_avg,
    ytd_revenue
FROM with_windows
ORDER BY revenue_month;
