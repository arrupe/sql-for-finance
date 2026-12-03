WITH raw_ledger AS (
    -- Stage 1: Pull posted entries only
    SELECT 
        je.entry_id,
        je.posting_date,
        DATE_TRUNC('month', je.posting_date) AS fiscal_month,
        jel.account_id,
        jel.department_id,
        COALESCE(jel.debit_amount, 0) AS debit,
        COALESCE(jel.credit_amount, 0) AS credit
    FROM journal_entries je
    JOIN journal_entry_lines jel 
        ON je.entry_id = jel.entry_id
    WHERE je.status = 'POSTED'
      AND je.posting_date >= '2026-01-01'
),

mapped_accounts AS (
    -- Stage 2: Apply Chart of Accounts logic and normal balances
    SELECT 
        rl.fiscal_month,
        coa.account_number,
        coa.account_name,
        coa.account_type, -- e.g., 'Revenue', 'COGS', 'OpEx', 'Asset'
        -- Net activity based on normal accounting balance
        CASE 
            WHEN coa.account_type IN ('Revenue', 'Liability', 'Equity') 
                THEN (rl.credit - rl.debit)
            ELSE (rl.debit - rl.credit)
        END AS net_amount
    FROM raw_ledger rl
    JOIN chart_of_accounts coa 
        ON rl.account_id = coa.account_id
),

monthly_summary AS (
    -- Stage 3: Aggregate by period and category
    SELECT 
        fiscal_month,
        account_type,
        account_number,
        account_name,
        SUM(net_amount) AS current_period_amount
    FROM mapped_accounts
    WHERE account_type IN ('Revenue', 'COGS', 'OpEx')
    GROUP BY 1, 2, 3, 4
)

-- Stage 4: Calculate Month-over-Month (MoM) variance
SELECT 
    fiscal_month,
    account_type,
    account_number,
    account_name,
    current_period_amount,
    LAG(current_period_amount) OVER (
        PARTITION BY account_number 
        ORDER BY fiscal_month
    ) AS prior_month_amount,
    current_period_amount - COALESCE(
        LAG(current_period_amount) OVER (
            PARTITION BY account_number 
            ORDER BY fiscal_month
        ), 0
    ) AS mom_variance
FROM monthly_summary
ORDER BY fiscal_month DESC, account_number ASC;
