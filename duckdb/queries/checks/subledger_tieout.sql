-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- Control Check: Subledger to GL Tie-out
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

ar_sub AS (
    SELECT
        SUM(i.amount) - COALESCE((
            SELECT SUM(p.amount) FROM ar_payments p, params
            WHERE p.payment_date <= params.as_of_date
        ), 0) AS balance
    FROM ar_invoices i, params
    WHERE i.invoice_date <= params.as_of_date
),

ap_sub AS (
    SELECT
        SUM(b.amount) - COALESCE((
            SELECT SUM(p.amount) FROM ap_payments p, params
            WHERE p.payment_date <= params.as_of_date
        ), 0) AS balance
    FROM ap_bills b, params
    WHERE b.bill_date <= params.as_of_date
),

gl AS (
    SELECT
        SUM(CASE WHEN g.account_number = 1100 THEN g.debit - g.credit ELSE 0 END) AS ar_balance,
        SUM(CASE WHEN g.account_number = 2000 THEN g.credit - g.debit ELSE 0 END) AS ap_balance
    FROM gl_entries g, params
    WHERE g.entry_date <= params.as_of_date
)

SELECT 'Accounts Receivable (1100)' AS control_account,
       ar_sub.balance               AS subledger_balance,
       gl.ar_balance                AS gl_balance,
       ar_sub.balance - gl.ar_balance AS difference,
       CASE WHEN ar_sub.balance = gl.ar_balance THEN 'PASS' ELSE 'FAIL' END AS result
FROM ar_sub, gl

UNION ALL

SELECT 'Accounts Payable (2000)',
       ap_sub.balance,
       gl.ap_balance,
       ap_sub.balance - gl.ap_balance,
       CASE WHEN ap_sub.balance = gl.ap_balance THEN 'PASS' ELSE 'FAIL' END
FROM ap_sub, gl;
