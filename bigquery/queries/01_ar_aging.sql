-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- AR Aging Summary by Customer  (BigQuery / GoogleSQL)
-- ---------------------------------------------------------------------
-- Question: As of a given date, how much does each customer owe us,
--           and how far past due is it?
--
-- How it works:
--   1. Only invoices dated on or before the as-of date count.
--   2. Open balance = invoice amount minus payments received on or
--      before the as-of date, so aging can be rerun for any past
--      month end.
--   3. Days past due is measured from the due date and bucketed into
--      Current / 1-30 / 31-60 / 61-90 / 90+.
--   4. ROLLUP adds a grand total row that should tie to the GL
--      Accounts Receivable balance (see checks/subledger_tieout.sql).
--
-- Change the as-of date in the params CTE.
-- =====================================================================

WITH params AS (
    SELECT DATE '2026-11-30' AS as_of_date
),

payments_to_date AS (
    SELECT
        p.invoice_id,
        SUM(p.amount) AS paid_amount
    FROM sql_for_finance.ar_payments AS p
    CROSS JOIN params
    WHERE p.payment_date <= params.as_of_date
    GROUP BY p.invoice_id
),

open_invoices AS (
    SELECT
        c.customer_name,
        i.invoice_id,
        i.due_date,
        i.amount - COALESCE(pt.paid_amount, 0)          AS open_amount,
        DATE_DIFF(params.as_of_date, i.due_date, DAY)   AS days_past_due
    FROM sql_for_finance.ar_invoices AS i
    CROSS JOIN params
    JOIN sql_for_finance.customers AS c   ON c.customer_id = i.customer_id
    LEFT JOIN payments_to_date AS pt       ON pt.invoice_id = i.invoice_id
    WHERE i.invoice_date <= params.as_of_date
      AND i.amount - COALESCE(pt.paid_amount, 0) <> 0
)

SELECT
    COALESCE(customer_name, 'TOTAL')                                         AS customer,
    COUNT(*)                                                                 AS open_invoices,
    SUM(CASE WHEN days_past_due <= 0              THEN open_amount ELSE 0 END) AS current_amt,
    SUM(CASE WHEN days_past_due BETWEEN 1  AND 30 THEN open_amount ELSE 0 END) AS days_1_30,
    SUM(CASE WHEN days_past_due BETWEEN 31 AND 60 THEN open_amount ELSE 0 END) AS days_31_60,
    SUM(CASE WHEN days_past_due BETWEEN 61 AND 90 THEN open_amount ELSE 0 END) AS days_61_90,
    SUM(CASE WHEN days_past_due > 90              THEN open_amount ELSE 0 END) AS days_over_90,
    SUM(open_amount)                                                         AS total_open,
    ROUND(100 * SAFE_DIVIDE(SUM(CASE WHEN days_past_due > 0 THEN open_amount ELSE 0 END),
                            SUM(open_amount)), 1)                            AS pct_past_due,
    MAX(days_past_due)                                                       AS oldest_days_past_due
FROM open_invoices
GROUP BY ROLLUP (customer_name)
ORDER BY customer_name IS NULL, total_open DESC;
