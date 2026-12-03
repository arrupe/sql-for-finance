SELECT 
    account_id,
    account_name,
    account_type,
    SUM(debit_amount) AS total_debits,
    SUM(credit_amount) AS total_credits,
    SUM(debit_amount - credit_amount) AS net_balance
FROM gl_transactions
WHERE posting_date BETWEEN '2026-01-01' AND '2026-12-31'
  AND status = 'POSTED'
GROUP BY 
    account_id, 
    account_name, 
    account_type
HAVING SUM(debit_amount - credit_amount) <> 0
ORDER BY account_id;