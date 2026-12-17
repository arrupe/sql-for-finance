-- Author:  Matt Burke  (linkedin.com/in/matt-j-burke)
-- Project: SQL for Finance  (github.com/arrupe/sql-for-finance)
-- Copyright (c) 2026 Matt Burke. Licensed under the MIT License.

-- =====================================================================
-- Trial Balance
-- ---------------------------------------------------------------------
-- Question: As of a given date, what is the balance of every GL
--           account, and do total debits equal total credits?
--
-- How it works:
--   1. Sum all GL activity on or before the as-of date by account.
--      This includes the FY2025 closing entry, so income statement
--      accounts show only current-year activity and prior-year profit
--      sits in Retained Earnings, the way a real post-close TB does.
--   2. Net balance = debits - credits. A positive balance goes in the
--      Debit column, a negative one in the Credit column.
--   3. A TOTAL row is added with UNION ALL. If the ledger is in
--      balance, total debits equal total credits and the
--      out_of_balance column on that row is 0.00.
--   4. abnormal_balance flags any account sitting opposite its normal
--      side (for example, a credit balance in AR). Worth a look at
--      month end.
--
-- Change the as-of date in the params CTE.
-- =====================================================================

WITH params AS (
    SELECT DATE '2026-11-30' AS as_of_date
),

balances AS (
    SELECT
        coa.account_number,
        coa.account_name,
        coa.account_type,
        coa.normal_balance,
        SUM(g.debit)            AS total_debits,
        SUM(g.credit)           AS total_credits,
        SUM(g.debit - g.credit) AS net_balance
    FROM chart_of_accounts coa
    CROSS JOIN params
    LEFT JOIN gl_entries g
           ON g.account_number = coa.account_number
          AND g.entry_date <= params.as_of_date
    GROUP BY ALL
),

tb AS (
    SELECT
        1                                                       AS sort_group,
        account_number,
        account_name,
        account_type,
        CASE WHEN net_balance > 0 THEN net_balance ELSE 0 END   AS debit_balance,
        CASE WHEN net_balance < 0 THEN -net_balance ELSE 0 END  AS credit_balance,
        CASE
            WHEN normal_balance = 'Debit'  AND net_balance < 0 THEN 'CHECK'
            WHEN normal_balance = 'Credit' AND net_balance > 0 THEN 'CHECK'
            ELSE ''
        END                                                     AS abnormal_balance
    FROM balances
    WHERE COALESCE(net_balance, 0) <> 0
),

report AS (
    SELECT
        sort_group,
        CAST(account_number AS VARCHAR) AS account_number,
        account_name,
        account_type,
        debit_balance,
        credit_balance,
        abnormal_balance,
        CAST(NULL AS DECIMAL(18, 2))    AS out_of_balance
    FROM tb

    UNION ALL

    SELECT
        2,
        '',
        'TOTAL',
        '',
        SUM(debit_balance),
        SUM(credit_balance),
        '',
        SUM(debit_balance) - SUM(credit_balance)
    FROM tb
)

SELECT
    account_number,
    account_name,
    account_type,
    debit_balance,
    credit_balance,
    abnormal_balance,
    out_of_balance
FROM report
ORDER BY sort_group, account_number;
