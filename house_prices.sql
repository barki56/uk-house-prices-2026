-- =====================================================================
-- England & Wales House Prices Analysis (Jan–Aug 2026)
-- Data: HM Land Registry Price Paid Data, 2026 file (pp-2026.csv)
-- Tools: MySQL 8.0
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Create database and table
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS house_prices;
USE house_prices;

CREATE TABLE IF NOT EXISTS sales (
  transaction_id VARCHAR(40),
  price          INT,
  sale_date      DATE,
  postcode       VARCHAR(10),
  property_type  CHAR(1),   -- D=Detached, S=Semi, T=Terraced, F=Flat, O=Other
  new_build      CHAR(1),   -- Y/N
  tenure         CHAR(1),   -- F=Freehold, L=Leasehold
  paon           VARCHAR(100),
  saon           VARCHAR(100),
  street         VARCHAR(100),
  locality       VARCHAR(100),
  town_city      VARCHAR(100),
  district       VARCHAR(100),
  county         VARCHAR(100),
  ppd_category   CHAR(1),   -- A=Standard sale, B=Additional (repossessions, buy-to-let, etc.)
  record_status  CHAR(1)
);


-- ---------------------------------------------------------------------
-- 2. Load the CSV (run from the MySQL command-line client with
--    --local-infile=1, as Workbench blocks local file loading)
--    Result: 386,238 rows loaded, 0 skipped, 0 warnings
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE '/Users/barki/Desktop/pp-2026.csv'
INTO TABLE sales
FIELDS TERMINATED BY ',' ENCLOSED BY '"'
LINES TERMINATED BY '\n'
(transaction_id, price, @sale_date, postcode, property_type, new_build, tenure,
 paon, saon, street, locality, town_city, district, county, ppd_category, @status)
SET sale_date     = STR_TO_DATE(@sale_date, '%Y-%m-%d %H:%i'),
    record_status = TRIM(@status);


-- ---------------------------------------------------------------------
-- 3. Data checks
-- ---------------------------------------------------------------------
SELECT COUNT(*) FROM sales;                                   -- 386,238

SELECT * FROM sales LIMIT 10;

SELECT MIN(price), MAX(price), MIN(sale_date), MAX(sale_date)
FROM sales;                                                   -- £100 to £217m, 1 Jan to 28 Aug 2026

SELECT ppd_category, COUNT(*) FROM sales GROUP BY ppd_category;   -- A: 331,125 | B: 55,113
SELECT property_type, COUNT(*) FROM sales GROUP BY property_type; -- all 11,823 'O' rows are also category B


-- ---------------------------------------------------------------------
-- 4. Cleaning
--    - Remove category B (non-standard) transactions
--    - Remove 'Other' property types
--    - Remove clear price errors (under £10k: 1 row)
--    - Keep genuine high-value sales (114 sales over £5m kept)
-- ---------------------------------------------------------------------
SELECT COUNT(*) FROM sales
WHERE ppd_category = 'A' AND property_type <> 'O' AND price < 10000;    -- 1

SELECT COUNT(*) FROM sales
WHERE ppd_category = 'A' AND property_type <> 'O' AND price > 5000000;  -- 114

CREATE OR REPLACE VIEW clean_sales AS
SELECT * FROM sales
WHERE ppd_category = 'A'
  AND property_type <> 'O'
  AND price >= 10000;

SELECT COUNT(*) FROM clean_sales;                             -- 331,124


-- ---------------------------------------------------------------------
-- 5. Lookup table for property type names (used in JOIN)
-- ---------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS property_types (
  code      CHAR(1) PRIMARY KEY,
  type_name VARCHAR(20)
);

INSERT INTO property_types VALUES
('D','Detached'), ('S','Semi-detached'), ('T','Terraced'), ('F','Flat/Maisonette');


-- ---------------------------------------------------------------------
-- 6. Analysis
-- ---------------------------------------------------------------------

-- 6a. JOIN + aggregation: average price by property type
--     Detached £498,947 | Semi £325,725 | Terraced £299,844 | Flat £289,412
SELECT p.type_name,
       COUNT(*)            AS sales,
       ROUND(AVG(s.price)) AS avg_price
FROM clean_sales s
JOIN property_types p ON s.property_type = p.code
GROUP BY p.type_name
ORDER BY avg_price DESC;

-- 6b. Monthly trend
--     Avg fell from £368,865 (Jan) to £344,683 (May), recovered to £363,353 (Aug)
SELECT DATE_FORMAT(sale_date, '%Y-%m') AS month,
       COUNT(*)                        AS sales,
       ROUND(AVG(price))               AS avg_price
FROM clean_sales
GROUP BY month
ORDER BY month;

-- 6c. Subquery: counties with an average price above the national average
--     34 counties; Greater London highest at £649,037
SELECT county,
       COUNT(*)          AS sales,
       ROUND(AVG(price)) AS avg_price
FROM clean_sales
GROUP BY county
HAVING AVG(price) > (SELECT AVG(price) FROM clean_sales)
ORDER BY avg_price DESC;

-- 6d. Window function: month-on-month change in average price
WITH monthly AS (
  SELECT DATE_FORMAT(sale_date, '%Y-%m') AS month,
         ROUND(AVG(price))               AS avg_price
  FROM clean_sales
  GROUP BY month
)
SELECT month,
       avg_price,
       avg_price - LAG(avg_price) OVER (ORDER BY month) AS change_vs_last_month
FROM monthly
ORDER BY month;

-- 6e. New builds vs existing homes
--     Note: new builds appear under-recorded in this extract (557 sales)
SELECT new_build,
       COUNT(*)          AS sales,
       ROUND(AVG(price)) AS avg_price
FROM clean_sales
GROUP BY new_build;


-- ---------------------------------------------------------------------
-- 7. Export cleaned data for the Power BI dashboard
--    (run via the mysql client, output saved as clean_sales.tsv)
-- ---------------------------------------------------------------------
SELECT s.sale_date,
       s.price,
       s.postcode,
       p.type_name AS property_type,
       s.new_build,
       s.tenure,
       s.town_city,
       s.district,
       s.county
FROM clean_sales s
JOIN property_types p ON s.property_type = p.code;
