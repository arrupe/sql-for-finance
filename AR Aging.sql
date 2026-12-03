SELECT 
    customer_id,
    customer_name,
    SUM(CASE WHEN CURRENT_DATE - due_date <= 0 THEN open_balance ELSE 0 END) AS current_not_due,
    SUM(CASE WHEN CURRENT_DATE - due_date BETWEEN 1 AND 30 THEN open_balance ELSE 0 END) AS days_1_30,
    SUM(CASE WHEN CURRENT_DATE - due_date BETWEEN 31 AND 60 THEN open_balance ELSE 0 END) AS days_31_60,
    SUM(CASE WHEN CURRENT_DATE - due_date BETWEEN 61 AND 90 THEN open_balance ELSE 0 END) AS days_61_90,
    SUM(CASE WHEN CURRENT_DATE - due_date > 90 THEN open_balance ELSE 0 END) AS days_over_90,
    SUM(open_balance) AS total_ar_balance
FROM ar_invoices
WHERE status = 'OPEN'
GROUP BY 
    customer_id, 
    customer_name
ORDER BY total_ar_balance DESC;
