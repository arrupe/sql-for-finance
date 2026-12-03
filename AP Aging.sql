WITH open_invoices AS (
    SELECT
        i.invoice_id,
        i.vendor_id,
        v.vendor_name,
        i.invoice_number,
        i.invoice_date,
        i.due_date,
        -- Remaining balance as of the report date
        i.invoice_amount - COALESCE(p.paid_amount, 0) AS open_balance,
        -- Positive = overdue, 0 or negative = not yet due
        DATEDIFF(day, i.due_date, @as_of_date) AS days_past_due
    FROM ap_invoices i
    JOIN vendors v
        ON i.vendor_id = v.vendor_id
    LEFT JOIN (
        SELECT
            invoice_id,
            SUM(amount_paid) AS paid_amount
        FROM ap_payments
        WHERE payment_date <= @as_of_date
        GROUP BY invoice_id
    ) p
        ON i.invoice_id = p.invoice_id
    WHERE i.invoice_date <= @as_of_date
      AND (i.invoice_amount - COALESCE(p.paid_amount, 0)) <> 0
)
SELECT
    vendor_id,
    vendor_name,
    invoice_number,
    invoice_date,
    due_date,
    days_past_due,
    open_balance,
    CASE WHEN days_past_due <= 0 THEN open_balance ELSE 0 END AS current_not_due,
    CASE WHEN days_past_due BETWEEN 1 AND 30 THEN open_balance ELSE 0 END AS days_1_30,
    CASE WHEN days_past_due BETWEEN 31 AND 60 THEN open_balance ELSE 0 END AS days_31_60,
    CASE WHEN days_past_due BETWEEN 61 AND 90 THEN open_balance ELSE 0 END AS days_61_90,
    CASE WHEN days_past_due > 90 THEN open_balance ELSE 0 END AS days_90_plus
FROM open_invoices
ORDER BY vendor_name, due_date;
