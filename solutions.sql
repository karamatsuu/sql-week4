/*======================================================================
  T-SQL Exercises — Solutions
  Database for Q1–Q9: TSQLV4 (schemas HR, Sales, dbo)
  Q10–Q14: standalone (sample tables created inline)
======================================================================*/


/*----------------------------------------------------------------------
  1-1. Generate 5 copies of each employee row.
       Tables: HR.Employees, dbo.Nums
----------------------------------------------------------------------*/
SELECT E.empid, E.firstname, E.lastname, N.n
FROM HR.Employees AS E
  CROSS JOIN dbo.Nums AS N
WHERE N.n <= 5
ORDER BY N.n, E.empid;


/*----------------------------------------------------------------------
  1-2. One row per employee and day in the range 2016-06-12 .. 2016-06-16.
       Tables: HR.Employees, dbo.Nums
----------------------------------------------------------------------*/
SELECT E.empid,
       DATEADD(day, N.n - 1, CAST('20160612' AS DATE)) AS dt
FROM HR.Employees AS E
  CROSS JOIN dbo.Nums AS N
WHERE N.n <= DATEDIFF(day, '20160612', '20160616') + 1   -- = 5 days
ORDER BY E.empid, dt;


/*----------------------------------------------------------------------
  2. What is wrong with the query, and a correct alternative.

  PROBLEM:
  The tables are given aliases (Customers AS C, Orders AS O). Once a table
  is aliased, the alias becomes its ONLY valid name in that query, so the
  original table names "Customers" and "Orders" can no longer be referenced
  in the SELECT list or the ON clause. The query fails with "multi-part
  identifier could not be bound". The fix is to reference the aliases.
----------------------------------------------------------------------*/
-- Original (invalid):
-- SELECT Customers.custid, Customers.companyname, Orders.orderid, Orders.orderdate
-- FROM Sales.Customers AS C
--   INNER JOIN Sales.Orders AS O
--     ON Customers.custid = Orders.custid;

-- Correct alternative:
SELECT C.custid, C.companyname, O.orderid, O.orderdate
FROM Sales.Customers AS C
  INNER JOIN Sales.Orders AS O
    ON C.custid = O.custid;


/*----------------------------------------------------------------------
  3. US customers: total number of orders and total quantities.
     Tables: Sales.Customers, Sales.Orders, Sales.OrderDetails

     NOTE: joining Orders to OrderDetails multiplies order rows, so the
     order count must use COUNT(DISTINCT O.orderid).
----------------------------------------------------------------------*/
SELECT C.custid,
       COUNT(DISTINCT O.orderid) AS numorders,
       SUM(OD.qty)               AS totalqty
FROM Sales.Customers AS C
  INNER JOIN Sales.Orders       AS O  ON O.custid  = C.custid
  INNER JOIN Sales.OrderDetails AS OD ON OD.orderid = O.orderid
WHERE C.country = N'USA'
GROUP BY C.custid;


/*----------------------------------------------------------------------
  4. Customers and their orders, INCLUDING customers with no orders.
     Tables: Sales.Customers, Sales.Orders
----------------------------------------------------------------------*/
SELECT C.custid, C.companyname, O.orderid, O.orderdate
FROM Sales.Customers AS C
  LEFT OUTER JOIN Sales.Orders AS O
    ON O.custid = C.custid;


/*----------------------------------------------------------------------
  5. Customers who placed no orders.
     Tables: Sales.Customers, Sales.Orders
----------------------------------------------------------------------*/
SELECT C.custid, C.companyname
FROM Sales.Customers AS C
  LEFT OUTER JOIN Sales.Orders AS O
    ON O.custid = C.custid
WHERE O.orderid IS NULL;


/*----------------------------------------------------------------------
  6. Customers WITH orders placed on 2016-02-12, along with those orders.
     Tables: Sales.Customers, Sales.Orders
----------------------------------------------------------------------*/
SELECT C.custid, C.companyname, O.orderid, O.orderdate
FROM Sales.Customers AS C
  INNER JOIN Sales.Orders AS O
    ON O.custid = C.custid
WHERE O.orderdate = '20160212';


/*----------------------------------------------------------------------
  7. ALL customers, matched with their orders only if placed on 2016-02-12.
     The date predicate must live in the ON clause of a LEFT join so that
     non-matching customers are still preserved (with NULLs).
     Tables: Sales.Customers, Sales.Orders
----------------------------------------------------------------------*/
SELECT C.custid, C.companyname, O.orderid, O.orderdate
FROM Sales.Customers AS C
  LEFT OUTER JOIN Sales.Orders AS O
    ON O.custid = C.custid
   AND O.orderdate = '20160212';


/*----------------------------------------------------------------------
  8. Why the following query is NOT a correct solution to exercise 7:

     SELECT C.custid, C.companyname, O.orderid, O.orderdate
     FROM Sales.Customers AS C
       LEFT OUTER JOIN Sales.Orders AS O
         ON O.custid = C.custid
     WHERE O.orderdate = '20160212'
        OR O.orderid IS NULL;

  EXPLANATION:
  Here the filter is in the WHERE clause, which is applied AFTER the outer
  join. Consider a customer who placed orders, but none on 2016-02-12.
  After the join that customer has real (non-NULL) order rows, every one of
  them with orderdate <> '20160212'. None of those rows satisfies
  "orderdate = '20160212'", and none satisfies "orderid IS NULL" either
  (the orderid is populated), so the customer is dropped entirely.

  The result therefore keeps only (a) customers who ordered on 2016-02-12
  and (b) customers who never ordered at all — it LOSES customers who
  ordered on other dates. Exercise 7 requires all 91 customers to appear;
  this query returns fewer. Keeping the predicate in the ON clause (as in
  exercise 7) is what preserves every customer.
----------------------------------------------------------------------*/


/*----------------------------------------------------------------------
  9. All customers with a Yes/No flag: did they order on 2016-02-12?
     Tables: Sales.Customers, Sales.Orders
     (EXISTS keeps exactly one row per customer — no risk of duplicates.)
----------------------------------------------------------------------*/
SELECT C.custid, C.companyname,
       CASE
         WHEN EXISTS (SELECT *
                      FROM Sales.Orders AS O
                      WHERE O.custid = C.custid
                        AND O.orderdate = '20160212')
         THEN 'Yes' ELSE 'No'
       END AS HasOrderOn20160212
FROM Sales.Customers AS C;


/*----------------------------------------------------------------------
  10. UNION ALL vs UNION — written explanation.

  - UNION combines the two result sets and then REMOVES duplicate rows,
    returning only distinct rows. To do this it must compare rows (via a
    sort or hash), which adds overhead.
  - UNION ALL simply concatenates both result sets and returns EVERY row,
    including duplicates. It does no duplicate-elimination work, so it is
    cheaper and faster.

  WHEN ARE THEY EQUIVALENT?
  They produce the same result when the inputs are guaranteed to be
  disjoint and duplicate-free — i.e. no row can appear more than once
  within or across the two sets (for example, partitions split on
  mutually exclusive conditions). With no duplicates to remove, both
  return identical rows.

  WHICH TO USE WHEN EQUIVALENT?
  Use UNION ALL. Since there are no duplicates, UNION's extra
  distinct/sort step is pure wasted work; UNION ALL gives the same output
  with better performance.
----------------------------------------------------------------------*/


/*======================================================================
  NOTE: TSQLV4 is NOT needed for questions 11–14 below.
======================================================================*/


/*----------------------------------------------------------------------
  11. Movies where Tom AND Bob both acted together with role = 'Actor'.
----------------------------------------------------------------------*/
-- Sample table + data
IF OBJECT_ID('dbo.Movie', 'U') IS NOT NULL DROP TABLE dbo.Movie;
GO
CREATE TABLE dbo.Movie
(
  MName varchar(10) NULL,
  AName varchar(10) NULL,
  Roles varchar(10) NULL
);
GO
INSERT INTO dbo.Movie (MName, AName, Roles)
            SELECT 'A','Tom','Actor'
  UNION ALL SELECT 'A','Bob','Villan'
  UNION ALL SELECT 'B','Tom','Actor'
  UNION ALL SELECT 'B','Bob','Actor'
  UNION ALL SELECT 'D','Tom','Actor'
  UNION ALL SELECT 'E','Bob','Actor';
GO

-- Solution: keep Tom's and Bob's rows only for movies where BOTH appear
-- as 'Actor'. INTERSECT finds the movie names common to both actors.
SELECT M.MName, M.AName, M.Roles
FROM dbo.Movie AS M
WHERE M.AName IN ('Tom', 'Bob')
  AND M.Roles = 'Actor'
  AND M.MName IN (
        SELECT T.MName FROM dbo.Movie AS T
        WHERE T.AName = 'Tom' AND T.Roles = 'Actor'
        INTERSECT
        SELECT B.MName FROM dbo.Movie AS B
        WHERE B.AName = 'Bob' AND B.Roles = 'Actor'
      )
ORDER BY M.MName, M.AName DESC;   -- B Tom Actor / B Bob Actor
GO


/*----------------------------------------------------------------------
  12. Maximum value across multiple COLUMNS (not rows). No joins.
----------------------------------------------------------------------*/
-- Sample table + data
IF OBJECT_ID('dbo.TestMax', 'U') IS NOT NULL DROP TABLE dbo.TestMax;
GO
CREATE TABLE dbo.TestMax
(
  Year1 INT, Max1 INT, Max2 INT, Max3 INT
);
GO
INSERT INTO dbo.TestMax VALUES
  (2001,  10, 101, 87),
  (2002, 103,  19, 88),
  (2003,  21,  23, 89),
  (2004,  27,  28, 91);
GO

-- Solution: a derived VALUES table unpivots the three columns per row,
-- and MAX picks the largest. No joins involved.
SELECT Year1,
       (SELECT MAX(v)
        FROM (VALUES (Max1), (Max2), (Max3)) AS cols(v)) AS MaxValue
FROM dbo.TestMax
ORDER BY Year1;
GO


/*----------------------------------------------------------------------
  13. Using joins: employees whose salary is greater than their manager's.
----------------------------------------------------------------------*/
-- Sample table + data
IF OBJECT_ID('dbo.Person', 'U') IS NOT NULL DROP TABLE dbo.Person;
GO
CREATE TABLE dbo.Person
(
  EmpID INT NULL,
  EmpName varchar(50) NULL,
  EmpSalary bigint NULL,
  MgrID INT NULL
);
GO
INSERT INTO dbo.Person (EmpID, EmpName, EmpSalary, MgrID) VALUES
  (1, 'Pawan',   80000,  4),
  (2, 'Dheeraj', 70000,  4),
  (3, 'Isha',    100000, 4),
  (4, 'Joteep',  90000,  NULL),
  (5, 'Suchita', 110000, 4);
GO

-- Solution: self-join each employee (E) to their manager (M) on MgrID.
SELECT E.EmpID, E.EmpName, E.EmpSalary, E.MgrID
FROM dbo.Person AS E
  INNER JOIN dbo.Person AS M
    ON E.MgrID = M.EmpID
WHERE E.EmpSalary > M.EmpSalary
ORDER BY E.EmpID;
GO


/*----------------------------------------------------------------------
  14. Count each fruit per person — THREE ways: PIVOT, GROUP BY, JOINS.
      All three return the same result.
----------------------------------------------------------------------*/
-- Sample table + data
IF OBJECT_ID('dbo.tblFruit', 'U') IS NOT NULL DROP TABLE dbo.tblFruit;
GO
CREATE TABLE dbo.tblFruit
(
  Name varchar(20),
  Fruit varchar(25)
);
GO
INSERT INTO dbo.tblFruit (Name, Fruit) VALUES
  ('Neeraj','MANGO'),('Neeraj','MANGO'),('Neeraj','MANGO'),
  ('Neeraj','APPLE'),('Neeraj','ORANGE'),
  ('Neeraj','LICHI'),('Neeraj','LICHI'),('Neeraj','LICHI'),
  ('Isha','MANGO'),('Isha','MANGO'),('Isha','APPLE'),
  ('Isha','ORANGE'),('Isha','LICHI'),
  ('Gopal','MANGO'),('Gopal','MANGO'),
  ('Gopal','APPLE'),('Gopal','APPLE'),('Gopal','APPLE'),
  ('Gopal','ORANGE'),('Gopal','LICHI'),
  ('Mayank','MANGO'),('Mayank','MANGO'),
  ('Mayank','APPLE'),('Mayank','APPLE'),
  ('Mayank','ORANGE'),('Mayank','LICHI');
GO

-- 14a. PIVOT OPERATOR
SELECT Name,
       [MANGO]  AS MangoCount,
       [APPLE]  AS APPLECount,
       [LICHI]  AS LICHICount,
       [ORANGE] AS ORANGECount
FROM (SELECT Name, Fruit FROM dbo.tblFruit) AS src
PIVOT (COUNT(Fruit) FOR Fruit IN ([MANGO], [APPLE], [LICHI], [ORANGE])) AS pvt
ORDER BY Name;
GO

-- 14b. WITHOUT PIVOT, using GROUP BY with conditional aggregation
SELECT Name,
       SUM(CASE WHEN Fruit = 'MANGO'  THEN 1 ELSE 0 END) AS MangoCount,
       SUM(CASE WHEN Fruit = 'APPLE'  THEN 1 ELSE 0 END) AS APPLECount,
       SUM(CASE WHEN Fruit = 'LICHI'  THEN 1 ELSE 0 END) AS LICHICount,
       SUM(CASE WHEN Fruit = 'ORANGE' THEN 1 ELSE 0 END) AS ORANGECount
FROM dbo.tblFruit
GROUP BY Name
ORDER BY Name;
GO

-- 14c. WITHOUT PIVOT, using JOINS
-- Each fruit is pre-aggregated to one row per name BEFORE joining, which
-- avoids the many-to-many fan-out that would otherwise inflate the counts.
SELECT N.Name,
       ISNULL(M.Cnt, 0) AS MangoCount,
       ISNULL(A.Cnt, 0) AS APPLECount,
       ISNULL(L.Cnt, 0) AS LICHICount,
       ISNULL(O.Cnt, 0) AS ORANGECount
FROM (SELECT DISTINCT Name FROM dbo.tblFruit) AS N
  LEFT JOIN (SELECT Name, COUNT(*) AS Cnt FROM dbo.tblFruit
             WHERE Fruit = 'MANGO'  GROUP BY Name) AS M ON M.Name = N.Name
  LEFT JOIN (SELECT Name, COUNT(*) AS Cnt FROM dbo.tblFruit
             WHERE Fruit = 'APPLE'  GROUP BY Name) AS A ON A.Name = N.Name
  LEFT JOIN (SELECT Name, COUNT(*) AS Cnt FROM dbo.tblFruit
             WHERE Fruit = 'LICHI'  GROUP BY Name) AS L ON L.Name = N.Name
  LEFT JOIN (SELECT Name, COUNT(*) AS Cnt FROM dbo.tblFruit
             WHERE Fruit = 'ORANGE' GROUP BY Name) AS O ON O.Name = N.Name
ORDER BY N.Name;
GO
