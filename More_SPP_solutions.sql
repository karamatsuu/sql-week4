/*======================================================================
  More SQL Practice Problems (Microsoft SQL Server) — Sylvia Moestl Vasilik
  Database: More_SPP   (AdventureWorks-derived; all tables in dbo)

  NOTE ON SCOPE: the source PDF ("...-1-54.pdf") is 54 PAGES but contains
  40 PROBLEMS (23 Intermediate + 17 Advanced). Answers below are numbered
  -- 1 .. -- 40 to match the book. Problems 18, 21, 29 and 34 are
  "explain / fix / choose" problems, answered as comments (+ corrected SQL).

  SCHEMA ASSUMPTIONS (adjust names here if your More_SPP build differs):
    Product(ProductID, ProductName, ProductNumber, Color,
            StandardCost, ListPrice, SellStartDate, SellEndDate,
            ProductSubCategoryID)
    ProductCostHistory(ProductID, StartDate, EndDate, StandardCost)
    ProductListPriceHistory(ProductID, StartDate, EndDate, ListPrice)
    ProductSubCategory(ProductSubCategoryID, ProductCategoryID,
                       ProductSubCategoryName)
    ProductCategory(ProductCategoryID, ProductCategoryName)
    SalesOrderHeader(SalesOrderID, OrderDate, DueDate, ShipDate,
                     CustomerID, SalesPersonEmployeeID, TerritoryID,
                     OnlineOrderFlag)
    SalesOrderDetail(SalesOrderID, ProductID, OrderQty, UnitPrice, LineTotal)
    Customer(CustomerID, FirstName, LastName)
    SalesTerritory(TerritoryID, TerritoryName, CountryCode)
    Calendar(CalendarDate)
    OrderTracking(SalesOrderID, TrackingEventID, EventDateTime)
    TrackingEvent(TrackingEventID, EventName)
======================================================================*/


/*=====================  INTERMEDIATE PROBLEMS  =====================*/


-- 1  Cost changes for each product
-- Each row in ProductCostHistory is one cost record for the product.
SELECT ProductID,
       COUNT(*) AS TotalPriceChanges
FROM ProductCostHistory
GROUP BY ProductID
ORDER BY ProductID;


-- 2  Customers with total orders placed
SELECT CustomerID,
       COUNT(*) AS TotalOrders
FROM SalesOrderHeader
GROUP BY CustomerID
ORDER BY TotalOrders DESC;


-- 3  Products with first and last order date
-- Order dates live in SalesOrderHeader; the ProductID in SalesOrderDetail.
SELECT SOD.ProductID,
       CONVERT(date, MIN(SOH.OrderDate)) AS FirstOrder,
       CONVERT(date, MAX(SOH.OrderDate)) AS LastOrder
FROM SalesOrderDetail AS SOD
  INNER JOIN SalesOrderHeader AS SOH
    ON SOH.SalesOrderID = SOD.SalesOrderID
GROUP BY SOD.ProductID
ORDER BY SOD.ProductID;


-- 4  Products with first and last order date, including name
SELECT P.ProductID,
       P.ProductName,
       CONVERT(date, MIN(SOH.OrderDate)) AS FirstOrder,
       CONVERT(date, MAX(SOH.OrderDate)) AS LastOrder
FROM Product AS P
  INNER JOIN SalesOrderDetail AS SOD ON SOD.ProductID = P.ProductID
  INNER JOIN SalesOrderHeader AS SOH ON SOH.SalesOrderID = SOD.SalesOrderID
GROUP BY P.ProductID, P.ProductName          -- name must be in GROUP BY
ORDER BY P.ProductID;


-- 5  Product cost on a specific date (2012-04-15)
SELECT ProductID,
       StandardCost
FROM ProductCostHistory
WHERE '2012-04-15' BETWEEN StartDate AND EndDate
ORDER BY ProductID;


-- 6  Product cost on a specific date, part 2 (2014-04-15)
-- A NULL EndDate means the cost is still current, so treat it as "today".
SELECT ProductID,
       StandardCost
FROM ProductCostHistory
WHERE '2014-04-15' BETWEEN StartDate AND ISNULL(EndDate, GETDATE())
ORDER BY ProductID;


-- 7  Product List Price: how many price changes per month?
SELECT FORMAT(StartDate, 'yyyy/MM') AS ProductListPriceMonth,
       COUNT(*)                     AS TotalRows
FROM ProductListPriceHistory
GROUP BY FORMAT(StartDate, 'yyyy/MM')
ORDER BY ProductListPriceMonth;


-- 8  Product List Price: months with NO price changes?
-- Drive the month list from the Calendar table so empty months show as 0.
-- Range is bounded by the min/max StartDate in the history table.
SELECT FORMAT(C.CalendarDate, 'yyyy/MM - MMM') AS CalendarMonth,
       COUNT(H.ProductID)                      AS TotalRows
FROM Calendar AS C
  LEFT JOIN ProductListPriceHistory AS H
    ON H.StartDate = C.CalendarDate
WHERE C.CalendarDate BETWEEN (SELECT MIN(StartDate) FROM ProductListPriceHistory)
                         AND (SELECT MAX(StartDate) FROM ProductListPriceHistory)
GROUP BY FORMAT(C.CalendarDate, 'yyyy/MM - MMM')
ORDER BY CalendarMonth;


-- 9  Current list price of every product
-- The current record is the one whose EndDate is still open (NULL).
SELECT ProductID,
       ListPrice
FROM ProductListPriceHistory
WHERE EndDate IS NULL
ORDER BY ProductID;


-- 10  Products without a list price history
SELECT P.ProductID,
       P.ProductName
FROM Product AS P
  LEFT JOIN ProductListPriceHistory AS H
    ON H.ProductID = P.ProductID
WHERE H.ProductID IS NULL
ORDER BY P.ProductID;


-- 11  Product cost on a specific date, part 3
-- ProductIDs present in ProductCostHistory that the part-2 query omits.
-- EXCEPT subtracts the part-2 result from the full set of ProductIDs.
SELECT ProductID FROM ProductCostHistory
EXCEPT
SELECT ProductID
FROM ProductCostHistory
WHERE '2014-04-15' BETWEEN StartDate AND ISNULL(EndDate, GETDATE())
ORDER BY ProductID;


-- 12  Products with multiple CURRENT list price records
SELECT ProductID
FROM ProductListPriceHistory
WHERE EndDate IS NULL
GROUP BY ProductID
HAVING COUNT(*) > 1
ORDER BY ProductID;


-- 13  All products with first/last order date, name and subcategory
-- Multiple LEFT JOINs so products never ordered (and products with no
-- subcategory) still appear, with NULLs.
SELECT P.ProductID,
       P.ProductName,
       PSC.ProductSubCategoryName,
       CONVERT(date, MIN(SOH.OrderDate)) AS FirstOrder,
       CONVERT(date, MAX(SOH.OrderDate)) AS LastOrder
FROM Product AS P
  LEFT JOIN ProductSubCategory AS PSC
    ON PSC.ProductSubCategoryID = P.ProductSubCategoryID
  LEFT JOIN SalesOrderDetail AS SOD ON SOD.ProductID = P.ProductID
  LEFT JOIN SalesOrderHeader AS SOH ON SOH.SalesOrderID = SOD.SalesOrderID
GROUP BY P.ProductID, P.ProductName, PSC.ProductSubCategoryName
ORDER BY P.ProductName;


-- 14  Products with list price discrepancies
-- Compare Product.ListPrice to the current (open-ended) history price.
SELECT P.ProductID,
       P.ProductName,
       P.ListPrice               AS Prod_ListPrice,
       H.ListPrice               AS PriceHist_LatestListPrice,
       P.ListPrice - H.ListPrice AS Diff
FROM Product AS P
  INNER JOIN ProductListPriceHistory AS H
    ON H.ProductID = P.ProductID
   AND H.EndDate IS NULL
WHERE P.ListPrice <> H.ListPrice
ORDER BY P.ProductID;


-- 15  Orders for products that were unavailable
-- Ordered before SellStartDate, or after SellEndDate (when one exists).
SELECT P.ProductID,
       CONVERT(date, SOH.OrderDate) AS OrderDate,
       P.ProductName,
       SOD.OrderQty                 AS Qty,
       P.SellStartDate,
       P.SellEndDate
FROM SalesOrderHeader AS SOH
  INNER JOIN SalesOrderDetail AS SOD ON SOD.SalesOrderID = SOH.SalesOrderID
  INNER JOIN Product          AS P   ON P.ProductID      = SOD.ProductID
WHERE SOH.OrderDate < P.SellStartDate
   OR SOH.OrderDate > P.SellEndDate      -- NULL SellEndDate => never "after"
ORDER BY P.ProductID, OrderDate;


-- 16  Orders for products that were unavailable: details
SELECT P.ProductID,
       CONVERT(date, SOH.OrderDate) AS OrderDate,
       SOD.OrderQty                 AS Qty,
       P.SellStartDate,
       P.SellEndDate,
       CASE
         WHEN SOH.OrderDate < P.SellStartDate THEN 'Sold before start date'
         ELSE 'Sold after end date'
       END AS ProblemType
FROM SalesOrderHeader AS SOH
  INNER JOIN SalesOrderDetail AS SOD ON SOD.SalesOrderID = SOH.SalesOrderID
  INNER JOIN Product          AS P   ON P.ProductID      = SOD.ProductID
WHERE SOH.OrderDate < P.SellStartDate
   OR SOH.OrderDate > P.SellEndDate
ORDER BY P.ProductID, OrderDate;


-- 17  OrderDate with time component
-- An OrderDate has a time component when it differs from its date-only cast.
SELECT
    SUM(CASE WHEN OrderDate <> CONVERT(date, OrderDate) THEN 1 ELSE 0 END)       AS TotalOrderWithTime,
    COUNT(*)                                                                     AS TotalOrders,
    SUM(CASE WHEN OrderDate <> CONVERT(date, OrderDate) THEN 1 ELSE 0 END) * 1.0
        / COUNT(*)                                                               AS PercentOrdersWithTime
FROM SalesOrderHeader;


-- 18  Fix this SQL! Number 1
/*
  BUG: the predicate is   Where 'Color' = 'Silver'
  Both sides are string LITERALS, so it evaluates to 'Color' = 'Silver',
  which is always FALSE -> every row is filtered out, returning no rows.
  The intent was to filter on the Color COLUMN. Dropping the quotes (and
  qualifying it) references the column instead of a constant.
*/
SELECT
    Product.ProductID,
    ProductName,
    ProductSubCategoryName,
    FirstOrder = CONVERT(date, MIN(OrderDate)),
    LastOrder  = CONVERT(date, MAX(OrderDate))
FROM Product
  LEFT JOIN SalesOrderDetail Detail
    ON Product.ProductID = Detail.ProductID
  LEFT JOIN SalesOrderHeader Header
    ON Header.SalesOrderID = Detail.SalesOrderID
  LEFT JOIN ProductSubCategory
    ON ProductSubCategory.ProductSubCategoryID = Product.ProductSubCategoryID
WHERE Product.Color = 'Silver'          -- was: 'Color' = 'Silver'
GROUP BY Product.ProductID, ProductName, ProductSubCategoryName
ORDER BY LastOrder DESC;


-- 19  Raw margin quartile for products
-- NTILE(4) over margin DESC => quartile 1 is the top 25% of raw margin.
SELECT ProductID,
       ProductName,
       StandardCost,
       ListPrice,
       ListPrice - StandardCost AS RawMargin,
       NTILE(4) OVER (ORDER BY ListPrice - StandardCost DESC) AS Quartile
FROM Product
ORDER BY ProductName;


-- 20  Customers with purchases from multiple sales people
SELECT C.CustomerID,
       C.FirstName + ' ' + C.LastName             AS CustomerName,
       COUNT(DISTINCT SOH.SalesPersonEmployeeID)  AS TotalDifferentSalesPeople
FROM Customer AS C
  INNER JOIN SalesOrderHeader AS SOH ON SOH.CustomerID = C.CustomerID
GROUP BY C.CustomerID, C.FirstName, C.LastName
HAVING COUNT(DISTINCT SOH.SalesPersonEmployeeID) > 1   -- DISTINCT is the key
ORDER BY CustomerName;


-- 21  Fix this SQL! Number 2
/*
  ERROR: "The multi-part identifier 'SalesOrderDetail.ProductID' could not
  be bound." The first JOIN references SalesOrderDetail in its ON clause,
  but SalesOrderDetail is only introduced by a LATER join. A table must be
  brought into the FROM clause before it can be referenced. The fix is to
  join SalesOrderDetail before Product (which depends on it).
*/
SELECT TOP 100
    Customer.CustomerID,
    CustomerName = FirstName + ' ' + LastName,
    OrderDate,
    SalesOrderHeader.SalesOrderID,
    SalesOrderDetail.ProductID,
    Product.ProductName,
    LineTotal
FROM SalesOrderHeader
  JOIN SalesOrderDetail
    ON SalesOrderHeader.SalesOrderID = SalesOrderDetail.SalesOrderID
  JOIN Product
    ON Product.ProductID = SalesOrderDetail.ProductID
  JOIN Customer
    ON Customer.CustomerID = SalesOrderHeader.CustomerID
ORDER BY CustomerID, OrderDate;


-- 22  Duplicate product
SELECT ProductName
FROM Product
GROUP BY ProductName
HAVING COUNT(*) > 1;


-- 23  Duplicate product: details
-- Row_Number per name; anything after the first (rn > 1) is the duplicate.
WITH Numbered AS (
    SELECT ProductID,
           ProductName,
           ROW_NUMBER() OVER (PARTITION BY ProductName ORDER BY ProductID) AS rn
    FROM Product
)
SELECT ProductID AS PotentialDuplicateProductID,
       ProductName
FROM Numbered
WHERE rn > 1
ORDER BY ProductName;


/*=======================  ADVANCED PROBLEMS  =======================*/


-- 24  How many cost changes do products generally have?
-- Reuse problem 1, then count how many products share each change-count.
WITH PerProduct AS (
    SELECT ProductID, COUNT(*) AS TotalPriceChanges
    FROM ProductCostHistory
    GROUP BY ProductID
)
SELECT TotalPriceChanges,
       COUNT(*) AS TotalProducts
FROM PerProduct
GROUP BY TotalPriceChanges
ORDER BY TotalPriceChanges;


-- 25  Size and base ProductNumber for products
-- A hyphen in ProductNumber separates the base number from the size.
SELECT ProductID,
       ProductNumber,
       CHARINDEX('-', ProductNumber) AS HyphenLocation,
       CASE WHEN CHARINDEX('-', ProductNumber) > 0
            THEN SUBSTRING(ProductNumber, 1, CHARINDEX('-', ProductNumber) - 1)
            ELSE ProductNumber
       END AS BaseProductNumber,
       CASE WHEN CHARINDEX('-', ProductNumber) > 0
            THEN SUBSTRING(ProductNumber, CHARINDEX('-', ProductNumber) + 1, LEN(ProductNumber))
            ELSE NULL
       END AS Size
FROM Product
WHERE ProductID > 533
ORDER BY ProductID;


-- 26  Number of sizes for each base product number
-- Same parsing as #25, but filtered to clothing (ProductCategory = 3)
-- instead of the ProductID filter; count products per base number.
WITH Parsed AS (
    SELECT CASE WHEN CHARINDEX('-', P.ProductNumber) > 0
                THEN SUBSTRING(P.ProductNumber, 1, CHARINDEX('-', P.ProductNumber) - 1)
                ELSE P.ProductNumber
           END AS BaseProductNumber
    FROM Product AS P
      INNER JOIN ProductSubCategory AS PSC
        ON PSC.ProductSubCategoryID = P.ProductSubCategoryID
    WHERE PSC.ProductCategoryID = 3          -- Clothing
)
SELECT BaseProductNumber,
       COUNT(*) AS TotalSizes
FROM Parsed
GROUP BY BaseProductNumber
ORDER BY BaseProductNumber;


-- 27  How many cost changes has each product REALLY had?
-- Count only rows where the cost actually differs from the previous row,
-- plus the initial row (whose previous cost is NULL).
WITH WithPrev AS (
    SELECT PCH.ProductID,
           PCH.StartDate,
           PCH.StandardCost,
           LAG(PCH.StandardCost) OVER (PARTITION BY PCH.ProductID
                                       ORDER BY PCH.StartDate) AS PreviousStandardCost
    FROM ProductCostHistory AS PCH
)
SELECT W.ProductID,
       P.ProductName,
       COUNT(*) AS TotalCostChanges
FROM WithPrev AS W
  INNER JOIN Product AS P ON P.ProductID = W.ProductID
WHERE W.PreviousStandardCost IS NULL
   OR W.StandardCost <> W.PreviousStandardCost
GROUP BY W.ProductID, P.ProductName
ORDER BY W.ProductID;


-- 28  Which products had the largest increase in cost?
-- PriceDifference = PreviousStandardCost - StandardCost (per expected output);
-- exclude rows with no previous record and no change.
WITH WithPrev AS (
    SELECT ProductID,
           StartDate AS CostChangeDate,
           StandardCost,
           LAG(StandardCost) OVER (PARTITION BY ProductID
                                   ORDER BY StartDate) AS PreviousStandardCost
    FROM ProductCostHistory
)
SELECT ProductID,
       CostChangeDate,
       StandardCost,
       PreviousStandardCost,
       PreviousStandardCost - StandardCost AS PriceDifference
FROM WithPrev
WHERE PreviousStandardCost IS NOT NULL
  AND StandardCost <> PreviousStandardCost
ORDER BY PriceDifference DESC;


-- 29  Fix this SQL! Number 3
/*
  The fraud-suspect CustomerID list was hard-coded TWICE (once to include
  them, once to exclude them), risking the two copies drifting apart.
  Define the list ONCE in its own CTE and reference it in both places.
*/
WITH FraudSuspectIDs AS (
    SELECT CustomerID
    FROM (VALUES (29401),(11194),(16490),(22698),(26583),(12166),
                 (16036),(25110),(18172),(11997),(26731)) AS F(CustomerID)
),
FraudSuspects AS (
    SELECT *
    FROM Customer
    WHERE CustomerID IN (SELECT CustomerID FROM FraudSuspectIDs)
),
SampleCustomers AS (
    SELECT TOP 100 *
    FROM Customer
    WHERE CustomerID NOT IN (SELECT CustomerID FROM FraudSuspectIDs)
    ORDER BY NEWID()
)
SELECT * FROM FraudSuspects
UNION ALL
SELECT * FROM SampleCustomers;


-- 30  History table with start/end date overlap
-- Explode each history row to its covered days via the Calendar table,
-- then any (ProductID, date) covered more than once is an overlap.
-- (Uses EndDate directly -> only finds overlaps among closed ranges.)
SELECT C.CalendarDate,
       H.ProductID,
       COUNT(*) AS TotalRows
FROM ProductListPriceHistory AS H
  INNER JOIN Calendar AS C
    ON C.CalendarDate BETWEEN H.StartDate AND H.EndDate
GROUP BY C.CalendarDate, H.ProductID
HAVING COUNT(*) > 1
ORDER BY H.ProductID, C.CalendarDate;


-- 31  History table with start/end date overlap, part 2
-- #30 misses overlaps involving the CURRENT (NULL EndDate) record, because
-- BETWEEN ... AND NULL is never true. Replace NULL with a concrete date so
-- the open-ended range participates.
SELECT C.CalendarDate,
       H.ProductID,
       COUNT(*) AS TotalRows
FROM ProductListPriceHistory AS H
  INNER JOIN Calendar AS C
    ON C.CalendarDate BETWEEN H.StartDate AND ISNULL(H.EndDate, GETDATE())
GROUP BY C.CalendarDate, H.ProductID
HAVING COUNT(*) > 1
ORDER BY H.ProductID, C.CalendarDate;


-- 32  Running total of orders in last year
-- Last year = within one year of the most recent OrderDate.
WITH Monthly AS (
    SELECT FORMAT(OrderDate, 'yyyy/MM - MMM') AS CalendarMonth,
           FORMAT(OrderDate, 'yyyy/MM')       AS SortKey,
           COUNT(*)                           AS TotalOrders
    FROM SalesOrderHeader
    WHERE OrderDate >= DATEADD(year, -1, (SELECT MAX(OrderDate) FROM SalesOrderHeader))
    GROUP BY FORMAT(OrderDate, 'yyyy/MM - MMM'), FORMAT(OrderDate, 'yyyy/MM')
)
SELECT CalendarMonth,
       TotalOrders,
       SUM(TotalOrders) OVER (ORDER BY SortKey
                              ROWS UNBOUNDED PRECEDING) AS RunningTotal
FROM Monthly
ORDER BY SortKey;


-- 33  Total late orders by territory
-- An order is late when its ShipDate is after its DueDate.
SELECT T.TerritoryID,
       T.TerritoryName,
       T.CountryCode,
       COUNT(*)                                                 AS TotalOrders,
       SUM(CASE WHEN SOH.ShipDate > SOH.DueDate THEN 1 ELSE 0 END) AS TotalLateOrders
FROM SalesOrderHeader AS SOH
  INNER JOIN SalesTerritory AS T ON T.TerritoryID = SOH.TerritoryID
GROUP BY T.TerritoryID, T.TerritoryName, T.CountryCode
ORDER BY T.TerritoryID;


-- 34  OrderDate with time component — performance aspects
/*
  ANSWER: Solution #4 is the most efficient (fewest logical reads).

  Reasoning: all four return the same answer, but differ in how many times
  they scan SalesOrderHeader:
    #1 and #2  -> 2 scans  (one derived table/CTE for the filtered count,
                            one for the total count)
    #3         -> 3 scans  (three independent scalar subqueries)
    #4         -> 1 scan   (a single pass computes BOTH the time-component
                            count, via SUM(CASE...), and the total, via
                            COUNT(*))
  Fewer scans => fewer logical reads, so Solution #4 wins.
*/


-- 35  Customer's last purchase — what was the product subcategory?
-- Rank each customer's order lines by OrderDate (latest first), breaking
-- ties by LineTotal (most expensive first); keep the top line per customer.
WITH Purchases AS (
    SELECT C.CustomerID,
           C.FirstName + ' ' + C.LastName AS CustomerName,
           PSC.ProductSubCategoryName,
           ROW_NUMBER() OVER (PARTITION BY C.CustomerID
                              ORDER BY SOH.OrderDate DESC, SOD.LineTotal DESC) AS rn
    FROM Customer AS C
      INNER JOIN SalesOrderHeader AS SOH ON SOH.CustomerID    = C.CustomerID
      INNER JOIN SalesOrderDetail AS SOD ON SOD.SalesOrderID  = SOH.SalesOrderID
      INNER JOIN Product          AS P   ON P.ProductID       = SOD.ProductID
      INNER JOIN ProductSubCategory AS PSC
        ON PSC.ProductSubCategoryID = P.ProductSubCategoryID
    WHERE C.CustomerID IN (19500, 19792, 24409, 26785)
)
SELECT CustomerID,
       CustomerName,
       ProductSubCategoryName
FROM Purchases
WHERE rn = 1
ORDER BY CustomerID;


-- 36  Order processing: time in each stage
-- LEAD gets the next event's time; the gap in hours is the time in stage.
WITH Events AS (
    SELECT OT.SalesOrderID,
           TE.EventName,
           OT.EventDateTime,
           LEAD(OT.EventDateTime) OVER (PARTITION BY OT.SalesOrderID
                                        ORDER BY OT.EventDateTime) AS NextEventDateTime
    FROM OrderTracking AS OT
      INNER JOIN TrackingEvent AS TE ON TE.TrackingEventID = OT.TrackingEventID
    WHERE OT.SalesOrderID IN (68857, 70531, 70421)
)
SELECT SalesOrderID,
       EventName,
       FORMAT(EventDateTime,     'yyyy-MM-dd HH:mm') AS TrackingEventDate,
       FORMAT(NextEventDateTime, 'yyyy-MM-dd HH:mm') AS NextTrackingEventDate,
       DATEDIFF(hour, EventDateTime, NextEventDateTime) AS HoursInStage
FROM Events
ORDER BY SalesOrderID, EventDateTime;


-- 37  Order processing: time in each stage, part 2 (online vs offline)
WITH Events AS (
    SELECT OT.TrackingEventID,
           TE.EventName,
           CASE WHEN SOH.OnlineOrderFlag = 1 THEN 'Online' ELSE 'Offline' END AS OnlineOfflineStatus,
           DATEDIFF(hour,
                    OT.EventDateTime,
                    LEAD(OT.EventDateTime) OVER (PARTITION BY OT.SalesOrderID
                                                 ORDER BY OT.EventDateTime)) AS HoursInStage
    FROM OrderTracking AS OT
      INNER JOIN TrackingEvent  AS TE  ON TE.TrackingEventID = OT.TrackingEventID
      INNER JOIN SalesOrderHeader AS SOH ON SOH.SalesOrderID = OT.SalesOrderID
)
SELECT OnlineOfflineStatus,
       EventName,
       AVG(HoursInStage) AS AverageHoursSpentInStage
FROM Events
GROUP BY OnlineOfflineStatus, EventName, TrackingEventID
ORDER BY OnlineOfflineStatus, TrackingEventID;


-- 38  Order processing: time in each stage, part 3 (side by side)
-- Build the per-status averages once, then self-join on EventName to put
-- offline and online on one row.
WITH Events AS (
    SELECT OT.TrackingEventID,
           TE.EventName,
           CASE WHEN SOH.OnlineOrderFlag = 1 THEN 'Online' ELSE 'Offline' END AS OnlineOfflineStatus,
           DATEDIFF(hour,
                    OT.EventDateTime,
                    LEAD(OT.EventDateTime) OVER (PARTITION BY OT.SalesOrderID
                                                 ORDER BY OT.EventDateTime)) AS HoursInStage
    FROM OrderTracking AS OT
      INNER JOIN TrackingEvent  AS TE  ON TE.TrackingEventID = OT.TrackingEventID
      INNER JOIN SalesOrderHeader AS SOH ON SOH.SalesOrderID = OT.SalesOrderID
),
Agg AS (
    SELECT TrackingEventID,
           EventName,
           OnlineOfflineStatus,
           AVG(HoursInStage) AS AvgHours
    FROM Events
    GROUP BY TrackingEventID, EventName, OnlineOfflineStatus
)
SELECT Off.EventName,
       Off.AvgHours AS OfflineAvgHoursInStage,
       Onl.AvgHours AS OnlineAvgHoursInStage
FROM      (SELECT * FROM Agg WHERE OnlineOfflineStatus = 'Offline') AS Off
  INNER JOIN (SELECT * FROM Agg WHERE OnlineOfflineStatus = 'Online')  AS Onl
    ON Onl.EventName = Off.EventName
ORDER BY Off.TrackingEventID;


-- 39  Top three product subcategories per customer
-- Total LineTotal per customer+subcategory, rank within customer, then
-- pivot the top 3 ranks into three columns.
WITH CustSubCat AS (
    SELECT C.CustomerID,
           C.FirstName + ' ' + C.LastName AS CustomerName,
           PSC.ProductSubCategoryName     AS ProductSubCat,
           SUM(SOD.LineTotal)             AS LineTotal
    FROM Customer AS C
      INNER JOIN SalesOrderHeader AS SOH ON SOH.CustomerID   = C.CustomerID
      INNER JOIN SalesOrderDetail AS SOD ON SOD.SalesOrderID = SOH.SalesOrderID
      INNER JOIN Product          AS P   ON P.ProductID      = SOD.ProductID
      INNER JOIN ProductSubCategory AS PSC
        ON PSC.ProductSubCategoryID = P.ProductSubCategoryID
    WHERE C.CustomerID IN (13763, 13836, 20331, 21113, 26313)
    GROUP BY C.CustomerID, C.FirstName, C.LastName, PSC.ProductSubCategoryName
),
Ranked AS (
    SELECT CustomerID, CustomerName, ProductSubCat, LineTotal,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY LineTotal DESC) AS rn
    FROM CustSubCat
)
SELECT CustomerID,
       CustomerName,
       MAX(CASE WHEN rn = 1 THEN ProductSubCat END) AS TopProdSubCat1,
       MAX(CASE WHEN rn = 2 THEN ProductSubCat END) AS TopProdSubCat2,
       MAX(CASE WHEN rn = 3 THEN ProductSubCat END) AS TopProdSubCat3
FROM Ranked
WHERE rn <= 3
GROUP BY CustomerID, CustomerName
ORDER BY CustomerID;


-- 40  History table with date gaps
-- For each product, build the day-by-day range it SHOULD be priced over
-- (first StartDate .. last EndDate, NULL end capped at '2014-05-29'), then
-- LEFT JOIN back to the history; days with no matching record are the gaps.
WITH Ranges AS (
    SELECT ProductID,
           MIN(StartDate)                        AS FirstStartDate,
           MAX(ISNULL(EndDate, '2014-05-29'))    AS LastEndDate
    FROM ProductListPriceHistory
    GROUP BY ProductID
),
AllProductDates AS (
    SELECT R.ProductID, C.CalendarDate
    FROM Ranges AS R
      INNER JOIN Calendar AS C
        ON C.CalendarDate BETWEEN R.FirstStartDate AND R.LastEndDate
)
SELECT APD.ProductID,
       APD.CalendarDate AS DateWithMissingPrice
FROM AllProductDates AS APD
  LEFT JOIN ProductListPriceHistory AS H
    ON H.ProductID = APD.ProductID
   AND APD.CalendarDate BETWEEN H.StartDate AND ISNULL(H.EndDate, '2014-05-29')
WHERE H.ProductID IS NULL
ORDER BY APD.ProductID, APD.CalendarDate;
