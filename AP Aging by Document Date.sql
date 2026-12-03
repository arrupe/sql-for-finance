DECLARE @AsOfDate DATE = GETDATE(); -- Set your reporting cutoff date

SELECT 
    v.VendorID,
    v.VendorName,
    -- Total Open Balance
    SUM(i.OpenBalance) AS TotalDue,
    
    -- 0 to 30 Days
    SUM(CASE 
        WHEN DATEDIFF(DAY, i.DocumentDate, @AsOfDate) <= 30 THEN i.OpenBalance 
        ELSE 0 
    END) AS [0_30_Days],
    
    -- 31 to 60 Days
    SUM(CASE 
        WHEN DATEDIFF(DAY, i.DocumentDate, @AsOfDate) BETWEEN 31 AND 60 THEN i.OpenBalance 
        ELSE 0 
    END) AS [31_60_Days],
    
    -- 61 to 90 Days
    SUM(CASE 
        WHEN DATEDIFF(DAY, i.DocumentDate, @AsOfDate) BETWEEN 61 AND 90 THEN i.OpenBalance 
        ELSE 0 
    END) AS [61_90_Days],
    
    -- Over 90 Days
    SUM(CASE 
        WHEN DATEDIFF(DAY, i.DocumentDate, @AsOfDate) > 90 THEN i.OpenBalance 
        ELSE 0 
    END) AS [Over_90_Days]

FROM AP_Invoices i
INNER JOIN Vendors v ON i.VendorID = v.VendorID
WHERE 
    i.OpenBalance <> 0 -- Exclude fully paid invoices (use <> 0 to include open credit memos)
    AND i.DocumentDate <= @AsOfDate -- Exclude future-dated invoices if running historically
GROUP BY 
    v.VendorID, 
    v.VendorName
ORDER BY 
    v.VendorName;