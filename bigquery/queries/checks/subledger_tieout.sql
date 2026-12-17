-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- Control Check: Subledger to GL Tie-out  (BigQuery / GoogleSQL)
-- ---------------------------------------------------------------------
-- Question: Does the AR aging total equal the GL Accounts Receivable
--           balance, and does the AP aging total equal the GL Accounts
--           Payable balance?
--
-- A difference here means something posted to one side but not the
-- other (a manual JE to a control account, a cutoff issue, a deleted
-- invoice). Run this before relying on either aging report.
-- =====================================================================

WITH params AS (
    SELECT DATE '2026-11-30' AS as_of_date
),

ar_invoiced AS (
    SELECT SUM(i.amount) AS amt
    FROM sql_for_finance.ar_invoices AS i CROSS JOIN params
    WHERE i.invoice_date <= params.as_of_date
),

ar_received AS (
    SELECT COALESCE(SUM(p.amount), 0) AS amt
    FROM sql_for_finance.ar_payments AS p CROSS JOIN params
    WHERE p.payment_date <= params.as_of_date
),

ap_billed AS (
    SELECT SUM(b.amount) AS amt
    FROM sql_for_finance.ap_bills AS b CROSS JOIN params
    WHERE b.bill_date <= params.as_of_date
),

ap_paid AS (
    SELECT COALESCE(SUM(p.amount), 0) AS amt
    FROM sql_for_finance.ap_payments AS p CROSS JOIN params
    WHERE p.payment_date <= params.as_of_date
),

gl AS (
    SELECT
        SUM(CASE WHEN g.account_number = 1100 THEN g.debit - g.credit ELSE 0 END) AS ar_balance,
        SUM(CASE WHEN g.account_number = 2000 THEN g.credit - g.debit ELSE 0 END) AS ap_balance
    FROM sql_for_finance.gl_entries AS g CROSS JOIN params
    WHERE g.entry_date <= params.as_of_date
),

compare AS (
    SELECT 'Accounts Receivable (1100)' AS control_account,
           ar_invoiced.amt - ar_received.amt AS subledger_balance,
           gl.ar_balance                     AS gl_balance
    FROM ar_invoiced, ar_received, gl

    UNION ALL

    SELECT 'Accounts Payable (2000)',
           ap_billed.amt - ap_paid.amt,
           gl.ap_balance
    FROM ap_billed, ap_paid, gl
)

SELECT
    control_account,
    subledger_balance,
    gl_balance,
    subledger_balance - gl_balance                                      AS difference,
    CASE WHEN subledger_balance = gl_balance THEN 'PASS' ELSE 'FAIL' END AS result
FROM compare;
