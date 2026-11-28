/* ==========================================================================
   DP-600 | Session 2 | DEMO: "Masala Mug Café" — a tiny data warehouse
   --------------------------------------------------------------------------
   Story: Masala Mug has 4 cafés (Hyderabad, Bengaluru, Mumbai).
          We build a star schema, load Q1 sales, handle a customer who
          moves city (SCD Type 2), load April sales incrementally,
          query, clone, monitor, and finally secure the data.

   HOW TO RUN (Fabric portal)
     1. Workspace > + New item > Warehouse  > name it  MasalaMugDW
     2. New SQL query > paste this whole file
     3. Highlight ONE block at a time (between the ===== lines) and click Run
        (CREATE SCHEMA / FUNCTION / SECURITY POLICY must run on their own)

   Data is included as INSERT statements, so no file upload is needed.
   (The same data is in the CSV files if you want to show a pipeline/Dataflow.)
   ========================================================================== */


/* =====  BLOCK 1 : Create a staging schema  ================================ */
CREATE SCHEMA stg;


/* =====  BLOCK 2 : EXTRACT — land raw data in staging  ===================== */
CREATE TABLE stg.Customers (CustomerID VARCHAR(10), CustomerName VARCHAR(50),
                            City VARCHAR(30), Email VARCHAR(100), Phone VARCHAR(15));
CREATE TABLE stg.Products  (ProductID VARCHAR(10), ProductName VARCHAR(50),
                            Category VARCHAR(30), ListPrice DECIMAL(10,2));
CREATE TABLE stg.Stores    (StoreID VARCHAR(10), StoreName VARCHAR(50),
                            City VARCHAR(30), Region VARCHAR(10));
CREATE TABLE stg.Sales     (OrderID VARCHAR(10), OrderDate DATE, CustomerID VARCHAR(10),
                            ProductID VARCHAR(10), StoreID VARCHAR(10),
                            Quantity INT, UnitPrice DECIMAL(10,2));

INSERT INTO stg.Customers VALUES
('C001', 'Priya Sharma', 'Hyderabad', 'priya.sharma@example.com', '9876501234'),
('C002', 'Arjun Reddy', 'Hyderabad', 'arjun.reddy@example.com', '9876502345'),
('C003', 'Meera Iyer', 'Bengaluru', 'meera.iyer@example.com', '9876503456'),
('C004', 'Rahul Mehta', 'Mumbai', 'rahul.mehta@example.com', '9876504567'),
('C005', 'Sneha Patil', 'Mumbai', 'sneha.patil@example.com', '9876505678'),
('C006', 'Kiran Rao', 'Hyderabad', 'kiran.rao@example.com', '9876506789');

INSERT INTO stg.Products VALUES
('P01', 'Masala Chai', 'Beverages', 40),
('P02', 'Filter Coffee', 'Beverages', 50),
('P03', 'Cold Coffee', 'Beverages', 120),
('P04', 'Samosa', 'Snacks', 30),
('P05', 'Veg Puff', 'Snacks', 35),
('P06', 'Paneer Sandwich', 'Snacks', 110);

INSERT INTO stg.Stores VALUES
('S01', 'Hitech City', 'Hyderabad', 'South'),
('S02', 'Banjara Hills', 'Hyderabad', 'South'),
('S03', 'Koramangala', 'Bengaluru', 'South'),
('S04', 'Andheri', 'Mumbai', 'West');

-- Q1 2026 sales (Jan–Mar)
INSERT INTO stg.Sales VALUES
('O001', '2026-01-06', 'C003', 'P04', 'S03', 4, 30),
('O002', '2026-01-06', 'C005', 'P01', 'S04', 2, 40),
('O003', '2026-01-08', 'C001', 'P01', 'S01', 4, 40),
('O004', '2026-01-10', 'C003', 'P04', 'S03', 1, 30),
('O005', '2026-01-19', 'C002', 'P03', 'S02', 1, 120),
('O006', '2026-01-19', 'C005', 'P03', 'S04', 4, 120),
('O007', '2026-01-22', 'C003', 'P04', 'S03', 3, 30),
('O008', '2026-01-22', 'C005', 'P01', 'S04', 4, 40),
('O009', '2026-01-28', 'C005', 'P04', 'S04', 1, 30),
('O010', '2026-01-30', 'C002', 'P02', 'S01', 2, 50),
('O011', '2026-01-30', 'C003', 'P03', 'S03', 4, 120),
('O012', '2026-02-01', 'C004', 'P03', 'S04', 3, 120),
('O013', '2026-02-06', 'C004', 'P06', 'S04', 4, 110),
('O014', '2026-02-10', 'C002', 'P06', 'S02', 4, 110),
('O015', '2026-02-13', 'C006', 'P05', 'S01', 3, 35),
('O016', '2026-02-17', 'C006', 'P01', 'S01', 2, 40),
('O017', '2026-02-20', 'C003', 'P06', 'S03', 2, 110),
('O018', '2026-02-23', 'C002', 'P01', 'S01', 4, 40),
('O019', '2026-02-27', 'C004', 'P01', 'S04', 2, 40),
('O020', '2026-03-02', 'C004', 'P01', 'S04', 3, 40),
('O021', '2026-03-06', 'C005', 'P03', 'S04', 1, 120),
('O022', '2026-03-09', 'C002', 'P01', 'S01', 3, 40),
('O023', '2026-03-12', 'C004', 'P02', 'S04', 4, 50),
('O024', '2026-03-13', 'C005', 'P05', 'S04', 3, 35),
('O025', '2026-03-15', 'C005', 'P02', 'S04', 1, 50),
('O026', '2026-03-16', 'C006', 'P05', 'S02', 4, 35),
('O027', '2026-03-17', 'C006', 'P01', 'S01', 4, 40),
('O028', '2026-03-21', 'C001', 'P05', 'S01', 1, 35),
('O029', '2026-03-24', 'C006', 'P01', 'S01', 3, 40),
('O030', '2026-03-27', 'C005', 'P03', 'S04', 4, 120);

SELECT COUNT(*) AS StagedSalesRows FROM stg.Sales;   -- expect 30


/* =====  BLOCK 3 : DESIGN — create the star schema  ======================== */
-- Dimensions = who / what / where / when.   Fact = the numbers.
CREATE TABLE dbo.DimDate (
    DateKey INT, FullDate DATE, [Year] INT, [Quarter] INT, [Month] INT, MonthName VARCHAR(10));

CREATE TABLE dbo.DimCustomer (           -- SCD Type 2 (keeps history)
    CustomerKey    INT,                  -- surrogate key  (warehouse id)
    CustomerAltKey VARCHAR(10),          -- alternate key  (business id from source)
    CustomerName   VARCHAR(50),
    City           VARCHAR(30),
    Email          VARCHAR(100),
    Phone          VARCHAR(15),
    StartDate      DATE,
    EndDate        DATE,
    IsCurrent      BIT);

CREATE TABLE dbo.DimProduct (
    ProductKey INT, ProductAltKey VARCHAR(10), ProductName VARCHAR(50),
    Category VARCHAR(30), ListPrice DECIMAL(10,2));

CREATE TABLE dbo.DimStore (
    StoreKey INT, StoreAltKey VARCHAR(10), StoreName VARCHAR(50),
    City VARCHAR(30), Region VARCHAR(10));

CREATE TABLE dbo.FactSales (
    OrderID VARCHAR(10), DateKey INT, CustomerKey INT, ProductKey INT, StoreKey INT,
    Quantity INT, UnitPrice DECIMAL(10,2), SalesAmount DECIMAL(12,2));


/* =====  BLOCK 4 : LOAD DIMENSIONS (always before facts!)  ================= */
-- Date dimension: every day of 2026 (number generator from 3 digit lists)
INSERT INTO dbo.DimDate
SELECT YEAR(d)*10000 + MONTH(d)*100 + DAY(d), d, YEAR(d),
       DATEPART(QUARTER, d), MONTH(d), DATENAME(MONTH, d)
FROM (SELECT DATEADD(DAY, a.v*100 + b.v*10 + c.v, CAST('2026-01-01' AS DATE)) AS d
      FROM       (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) a(v)
      CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) b(v)
      CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) c(v)) x
WHERE d <= '2026-12-31';

-- Surrogate keys = simple running numbers
INSERT INTO dbo.DimCustomer
SELECT ROW_NUMBER() OVER (ORDER BY CustomerID), CustomerID, CustomerName, City, Email, Phone,
       '2026-01-01', '9999-12-31', 1
FROM stg.Customers;

INSERT INTO dbo.DimProduct
SELECT ROW_NUMBER() OVER (ORDER BY ProductID), ProductID, ProductName, Category, ListPrice
FROM stg.Products;

INSERT INTO dbo.DimStore
SELECT ROW_NUMBER() OVER (ORDER BY StoreID), StoreID, StoreName, City, Region
FROM stg.Stores;


/* =====  BLOCK 5 : LOAD FACT (incremental — safe to re-run)  =============== */
-- Swap business keys for surrogate keys. Customer is matched on the version
-- that was valid ON THE ORDER DATE (this is what makes SCD2 work).
INSERT INTO dbo.FactSales
SELECT s.OrderID, d.DateKey, c.CustomerKey, p.ProductKey, st.StoreKey,
       s.Quantity, s.UnitPrice, s.Quantity * s.UnitPrice
FROM stg.Sales s
JOIN dbo.DimDate     d  ON d.FullDate       = s.OrderDate
JOIN dbo.DimCustomer c  ON c.CustomerAltKey = s.CustomerID
                       AND s.OrderDate BETWEEN c.StartDate AND c.EndDate
JOIN dbo.DimProduct  p  ON p.ProductAltKey  = s.ProductID
JOIN dbo.DimStore    st ON st.StoreAltKey   = s.StoreID
WHERE NOT EXISTS (SELECT 1 FROM dbo.FactSales f WHERE f.OrderID = s.OrderID);  -- only new rows

SELECT COUNT(*) AS FactRows, SUM(SalesAmount) AS TotalSales FROM dbo.FactSales;


/* =====  BLOCK 6 : QUERY — answer business questions  ====================== */
-- Q1. Monthly sales (fact JOIN dimension + GROUP BY)
SELECT d.[Month], d.MonthName, SUM(f.SalesAmount) AS TotalSales
FROM dbo.FactSales f
JOIN dbo.DimDate d ON f.DateKey = d.DateKey
GROUP BY d.[Month], d.MonthName
ORDER BY d.[Month];

-- Q2. Sales by city and store
SELECT st.City, st.StoreName, SUM(f.SalesAmount) AS TotalSales
FROM dbo.FactSales f
JOIN dbo.DimStore st ON f.StoreKey = st.StoreKey
GROUP BY st.City, st.StoreName
ORDER BY TotalSales DESC;

-- Q3. Best sellers inside each category (ranking functions)
SELECT p.Category, p.ProductName, SUM(f.Quantity) AS ItemsSold,
       ROW_NUMBER() OVER (PARTITION BY p.Category ORDER BY SUM(f.Quantity) DESC) AS RowNum,
       RANK()       OVER (PARTITION BY p.Category ORDER BY SUM(f.Quantity) DESC) AS RankNo,
       DENSE_RANK() OVER (PARTITION BY p.Category ORDER BY SUM(f.Quantity) DESC) AS DenseRankNo
FROM dbo.FactSales f
JOIN dbo.DimProduct p ON f.ProductKey = p.ProductKey
GROUP BY p.Category, p.ProductName
ORDER BY p.Category, RankNo;


/* =====  BLOCK 7 : SCD TYPE 2 — Priya moves Hyderabad -> Bengaluru  ======== */
-- 7a. The source system changes
UPDATE stg.Customers SET City = 'Bengaluru' WHERE CustomerID = 'C001';

-- 7b. Expire the old version, then add a new current version
DECLARE @ChangeDate DATE = '2026-04-01';

UPDATE dbo.DimCustomer
SET    EndDate = DATEADD(DAY, -1, @ChangeDate), IsCurrent = 0
WHERE  IsCurrent = 1
  AND  CustomerAltKey IN (SELECT s.CustomerID
                          FROM stg.Customers s
                          JOIN dbo.DimCustomer c ON c.CustomerAltKey = s.CustomerID
                          WHERE c.IsCurrent = 1 AND c.City <> s.City);

INSERT INTO dbo.DimCustomer
SELECT (SELECT MAX(CustomerKey) FROM dbo.DimCustomer)
         + ROW_NUMBER() OVER (ORDER BY s.CustomerID),
       s.CustomerID, s.CustomerName, s.City, s.Email, s.Phone,
       @ChangeDate, '9999-12-31', 1
FROM stg.Customers s
WHERE NOT EXISTS (SELECT 1 FROM dbo.DimCustomer c
                  WHERE c.CustomerAltKey = s.CustomerID AND c.IsCurrent = 1);

-- Same customer (C001), two rows, two surrogate keys:
SELECT * FROM dbo.DimCustomer WHERE CustomerAltKey = 'C001';


/* =====  BLOCK 8 : INCREMENTAL LOAD — April arrives  ======================= */
INSERT INTO stg.Sales VALUES
('A001', '2026-04-03', 'C001', 'P05', 'S03', 1, 35),
('A002', '2026-04-05', 'C004', 'P05', 'S04', 3, 35),
('A003', '2026-04-07', 'C004', 'P02', 'S04', 1, 50),
('A004', '2026-04-12', 'C002', 'P02', 'S02', 3, 50),
('A005', '2026-04-13', 'C006', 'P04', 'S01', 4, 30),
('A006', '2026-04-18', 'C001', 'P01', 'S03', 2, 40),
('A007', '2026-04-20', 'C004', 'P01', 'S04', 3, 40),
('A008', '2026-04-21', 'C004', 'P01', 'S04', 4, 40);

-- Now re-run BLOCK 5 (it only inserts the 8 new orders), then:

-- Priya's sales land in the RIGHT city for the RIGHT time
SELECT c.CustomerName, c.City, c.CustomerKey, COUNT(*) AS Orders, SUM(f.SalesAmount) AS Sales
FROM dbo.FactSales f
JOIN dbo.DimCustomer c ON f.CustomerKey = c.CustomerKey
WHERE c.CustomerAltKey = 'C001'
GROUP BY c.CustomerName, c.City, c.CustomerKey;


/* =====  BLOCK 9 : ZERO-COPY CLONE (instant backup, no data copied)  ======= */
CREATE TABLE dbo.FactSales_Backup AS CLONE OF dbo.FactSales;
SELECT COUNT(*) AS BackupRows FROM dbo.FactSales_Backup;


/* =====  BLOCK 10 : MONITOR  ============================================== */
-- What is running right now?
SELECT request_id, session_id, status, start_time, total_elapsed_time, command
FROM sys.dm_exec_requests
WHERE status = 'running'
ORDER BY total_elapsed_time DESC;

-- What ran recently? (Query insights can take a few minutes to show new queries)
SELECT TOP 10 start_time, login_name, total_elapsed_time_ms, command
FROM queryinsights.exec_requests_history
ORDER BY start_time DESC;


/* =====  BLOCK 11 : SECURE — Dynamic Data Masking  ========================= */
ALTER TABLE dbo.DimCustomer ALTER COLUMN Email ADD MASKED WITH (FUNCTION = 'email()');
ALTER TABLE dbo.DimCustomer ALTER COLUMN Phone ADD MASKED WITH (FUNCTION = 'partial(0,"XXXXXX",4)');
-- Viewers now see  pXXX@XXXX.com  and  XXXXXX1234
-- Admin/Member/Contributor still see real values.
-- GRANT UNMASK ON dbo.DimCustomer TO [manager@yourcompany.com];   -- optional


/* =====  BLOCK 12 : SECURE — Column-level security  ======================== */
-- Replace with a real Viewer in your tenant before running
-- GRANT SELECT ON dbo.DimCustomer TO [analyst@yourcompany.com];
-- DENY  SELECT ON dbo.DimCustomer (Phone) TO [analyst@yourcompany.com];
-- analyst: SELECT * FROM dbo.DimCustomer  -> error on column 'Phone'


/* =====  BLOCK 13 : SECURE — Row-level security (by Region)  =============== */
-- 13a. Who may see which region
CREATE TABLE dbo.RegionAccess (UserEmail VARCHAR(100), Region VARCHAR(10));
INSERT INTO dbo.RegionAccess VALUES ('west.manager@yourcompany.com', 'West');

-- 13b. Run ALONE
CREATE SCHEMA rls;

-- 13c. Run ALONE: the predicate function (returns 1 = "you may see this row")
CREATE FUNCTION rls.fn_RegionFilter(@StoreKey INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN SELECT 1 AS Allowed
       FROM dbo.DimStore s
       JOIN dbo.RegionAccess a ON a.Region = s.Region
       WHERE s.StoreKey = @StoreKey
         AND a.UserEmail = USER_NAME();

-- 13d. Run ALONE: the security policy binds the function to the fact table
CREATE SECURITY POLICY rls.SalesByRegion
ADD FILTER PREDICATE rls.fn_RegionFilter(StoreKey) ON dbo.FactSales
WITH (STATE = ON);

-- 13e. Try it! RLS applies to EVERYONE, even admins -> you now see 0 rows
SELECT COUNT(*) AS RowsICanSee FROM dbo.FactSales;

-- 13f. Give yourself the South region, query again -> only South stores
INSERT INTO dbo.RegionAccess SELECT USER_NAME(), 'South';

SELECT st.Region, st.StoreName, SUM(f.SalesAmount) AS Sales
FROM dbo.FactSales f JOIN dbo.DimStore st ON f.StoreKey = st.StoreKey
GROUP BY st.Region, st.StoreName;


/* =====  CLEAN-UP (optional)  ============================================== */
-- ALTER SECURITY POLICY rls.SalesByRegion WITH (STATE = OFF);
-- DROP SECURITY POLICY rls.SalesByRegion;
-- DROP FUNCTION rls.fn_RegionFilter;
