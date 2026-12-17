-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- AP Aging Summary by Vendor  (BigQuery / GoogleSQL)
-- ---------------------------------------------------------------------
-- Question: As of a given date, what do we owe each vendor, and how
--           much of it is past due or coming due soon?
--
-- How it works:
--   Same logic as AR aging, run against vendor bills and payments.
--   Open balance = bill amount minus payments made on or before the
--   as-of date. Buckets are based on days past the due date.
--
--   Two extra columns help with cash planning:
--     due_next_7_days   not yet due, but due within a week
--                       (what the next check run needs to cover)
--     avg_days_late     average days past due on past-due bills only
--
-- Change the as-of date in the params CTE.
-- =====================================================================

WITH params AS (
    SELECT DATE '2026-11-30' AS as_of_date
),

payments_to_date AS (
    SELECT
        p.bill_id,
        SUM(p.amount) AS paid_amount
    FROM sql_for_finance.ap_payments AS p
    CROSS JOIN params
    WHERE p.payment_date <= params.as_of_date
    GROUP BY p.bill_id
),

open_bills AS (
    SELECT
        v.vendor_name,
        b.bill_id,
        b.amount - COALESCE(pt.paid_amount, 0)          AS open_amount,
        DATE_DIFF(params.as_of_date, b.due_date, DAY)   AS days_past_due
    FROM sql_for_finance.ap_bills AS b
    CROSS JOIN params
    JOIN sql_for_finance.vendors AS v   ON v.vendor_id = b.vendor_id
    LEFT JOIN payments_to_date AS pt     ON pt.bill_id = b.bill_id
    WHERE b.bill_date <= params.as_of_date
      AND b.amount - COALESCE(pt.paid_amount, 0) <> 0
)

SELECT
    COALESCE(vendor_name, 'TOTAL')                                           AS vendor,
    COUNT(*)                                                                 AS open_bills,
    SUM(CASE WHEN days_past_due <= 0              THEN open_amount ELSE 0 END) AS current_amt,
    SUM(CASE WHEN days_past_due BETWEEN 1  AND 30 THEN open_amount ELSE 0 END) AS days_1_30,
    SUM(CASE WHEN days_past_due BETWEEN 31 AND 60 THEN open_amount ELSE 0 END) AS days_31_60,
    SUM(CASE WHEN days_past_due BETWEEN 61 AND 90 THEN open_amount ELSE 0 END) AS days_61_90,
    SUM(CASE WHEN days_past_due > 90              THEN open_amount ELSE 0 END) AS days_over_90,
    SUM(open_amount)                                                         AS total_open,
    SUM(CASE WHEN days_past_due BETWEEN -7 AND 0  THEN open_amount ELSE 0 END) AS due_next_7_days,
    ROUND(AVG(CASE WHEN days_past_due > 0 THEN days_past_due END), 1)        AS avg_days_late
FROM open_bills
GROUP BY ROLLUP (vendor_name)
ORDER BY vendor_name IS NULL, total_open DESC;
