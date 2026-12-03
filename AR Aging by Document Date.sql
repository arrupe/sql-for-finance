SELECT 
    CustomerID,
    CustomerName,
    SUM(OpenAmount) AS TotalBalance,
    SUM(CASE WHEN DATEDIFF(DAY, DocDate, GETDATE()) <= 30 THEN OpenAmount ELSE 0 END) AS [0-30 Days],
    SUM(CASE WHEN DATEDIFF(DAY, DocDate, GETDATE()) BETWEEN 31 AND 60 THEN OpenAmount ELSE 0 END) AS [31-60 Days],
    SUM(CASE WHEN DATEDIFF(DAY, DocDate, GETDATE()) BETWEEN 61 AND 90 THEN OpenAmount ELSE 0 END) AS [61-90 Days],
    SUM(CASE WHEN DATEDIFF(DAY, DocDate, GETDATE()) > 90 THEN OpenAmount ELSE 0 END) AS [90+ Days]
FROM 
    Invoices
WHERE 
    OpenAmount > 0 -- Filters out fully paid invoices
GROUP BY 
    CustomerID, 
    CustomerName
ORDER BY 
    CustomerName;
