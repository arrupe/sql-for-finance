WITH Actuals AS (
    SELECT 
        department_id,
        account_id,
        SUM(debit_amount - credit_amount) AS actual_spend
    FROM gl_transactions
    WHERE fiscal_period = '2026-11'
      AND account_type = 'Expense'
    GROUP BY department_id, account_id
),
Budgets AS (
    SELECT 
        department_id,
        account_id,
        SUM(budget_amount) AS budgeted_spend
    FROM gl_budgets
    WHERE fiscal_period = '2026-11'
    GROUP BY department_id, account_id
)
SELECT 
    COALESCE(a.department_id, b.department_id) AS department_id,
    COALESCE(a.account_id, b.account_id) AS account_id,
    COALESCE(b.budgeted_spend, 0) AS budget,
    COALESCE(a.actual_spend, 0) AS actual,
    COALESCE(b.budgeted_spend, 0) - COALESCE(a.actual_spend, 0) AS dollar_variance,
    CASE 
        WHEN COALESCE(b.budgeted_spend, 0) = 0 THEN NULL
        ELSE ROUND(((COALESCE(b.budgeted_spend, 0) - COALESCE(a.actual_spend, 0)) / b.budgeted_spend) * 100, 2)
    END AS variance_pct
FROM Actuals a
FULL OUTER JOIN Budgets b 
    ON a.department_id = b.department_id 
    AND a.account_id = b.account_id
ORDER BY dollar_variance ASC;
