WITH MonthlyRevenue AS (
    SELECT 
        DATE_TRUNC('month', posting_date) AS revenue_month,
        SUM(credit_amount - debit_amount) AS net_revenue
    FROM gl_transactions
    WHERE account_type = 'Revenue'
      AND status = 'POSTED'
    GROUP BY DATE_TRUNC('month', posting_date)
)
SELECT 
    revenue_month,
    net_revenue,
    LAG(net_revenue) OVER (ORDER BY revenue_month) AS prior_month_revenue,
    ROUND(
        ((net_revenue - LAG(net_revenue) OVER (ORDER BY revenue_month)) / 
        NULLIF(LAG(net_revenue) OVER (ORDER BY revenue_month), 0)) * 100, 
    2) AS mom_growth_pct
FROM MonthlyRevenue
ORDER BY revenue_month DESC;
