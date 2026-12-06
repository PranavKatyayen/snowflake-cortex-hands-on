/* =============================================================================
   SNOWFLAKE AI, HANDS-ON · EPISODE 4
   "The finance team never leaves the spreadsheet"
   Snowflake CoCo for Google Sheets / Excel on governed Snowbrew data.

   Story: the Night Shift (Episode 3) found the problems overnight. In the morning,
   Finance and the APAC store manager open the SAME spreadsheet and ask Snowflake in
   plain English. Each sees only what their role allows: same question, different,
   correct answers. No exports, no copies.

   Standalone: you do NOT need Episodes 1-3. Safe to run on top of them.
   How to run : Snowsight > SQL worksheet > paste > Run All (~1 minute).
   Run as     : a user who can use ACCOUNTADMIN (STEP 0 and STEP 5 only).
   Cleanup    : cleanup.sql
============================================================================= */


/* -----------------------------------------------------------------------------
   STEP 0 · Admin setup                           role: ACCOUNTADMIN · seconds
   Why : the spreadsheet add-ins can't sign in as ACCOUNTADMIN (blocked for OAuth
   by default), so business users need their own roles.
   What happens: creates two business roles and grants them to you:
     SNOWBREW_FINANCE_ROLE       sees every store, costs and margins
     SNOWBREW_APAC_MANAGER_ROLE  sees only APAC stores (Tokyo, Bengaluru, Mumbai,
                                 Singapore, Sydney); unit costs are masked
   Both get CORTEX_USER (needed for CoCo) and the lab warehouse.
----------------------------------------------------------------------------- */
USE ROLE ACCOUNTADMIN;
ALTER ACCOUNT SET CORTEX_ENABLED_CROSS_REGION = 'ANY_REGION';   -- adjust if you have data-residency rules

CREATE ROLE IF NOT EXISTS MCP_LAB_ROLE COMMENT = 'Snowflake AI Hands-On labs';
GRANT ROLE MCP_LAB_ROLE TO ROLE SYSADMIN;
SET my_user = CURRENT_USER();
GRANT ROLE MCP_LAB_ROLE TO USER IDENTIFIER($my_user);
GRANT CREATE DATABASE  ON ACCOUNT TO ROLE MCP_LAB_ROLE;
GRANT CREATE WAREHOUSE ON ACCOUNT TO ROLE MCP_LAB_ROLE;
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE MCP_LAB_ROLE;

CREATE ROLE IF NOT EXISTS SNOWBREW_FINANCE_ROLE      COMMENT = 'Episode 4: Finance, all stores';
CREATE ROLE IF NOT EXISTS SNOWBREW_APAC_MANAGER_ROLE COMMENT = 'Episode 4: APAC store manager';
GRANT ROLE SNOWBREW_FINANCE_ROLE      TO ROLE MCP_LAB_ROLE;
GRANT ROLE SNOWBREW_APAC_MANAGER_ROLE TO ROLE MCP_LAB_ROLE;
GRANT ROLE SNOWBREW_FINANCE_ROLE      TO USER IDENTIFIER($my_user);
GRANT ROLE SNOWBREW_APAC_MANAGER_ROLE TO USER IDENTIFIER($my_user);
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE SNOWBREW_APAC_MANAGER_ROLE;


/* -----------------------------------------------------------------------------
   STEP 1 · Warehouse, database, schema           role: MCP_LAB_ROLE · seconds
   What happens: creates MCP_LAB_WH (X-Small, auto-suspend 60 s) and SNOWBREW_LAB if
   missing, and RESETS the SHEETS schema (this episode's own world).
----------------------------------------------------------------------------- */
USE ROLE MCP_LAB_ROLE;
CREATE WAREHOUSE IF NOT EXISTS MCP_LAB_WH
  WAREHOUSE_SIZE = XSMALL  AUTO_SUSPEND = 60  AUTO_RESUME = TRUE  INITIALLY_SUSPENDED = TRUE
  COMMENT = 'Snowflake AI Hands-On lab warehouse';
GRANT USAGE ON WAREHOUSE MCP_LAB_WH TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT USAGE ON WAREHOUSE MCP_LAB_WH TO ROLE SNOWBREW_APAC_MANAGER_ROLE;

CREATE DATABASE IF NOT EXISTS SNOWBREW_LAB;
CREATE OR REPLACE SCHEMA SNOWBREW_LAB.SHEETS;
USE WAREHOUSE MCP_LAB_WH;
USE SCHEMA SNOWBREW_LAB.SHEETS;


/* -----------------------------------------------------------------------------
   STEP 2 · Data: Snowbrew Coffee Co. (fictional)  role: MCP_LAB_ROLE · ~10 s
   What happens: the same 8 stores, 10 products, 9,760 daily sales rows (Jun-Sep 2026)
   and 32 multilingual reviews as Episodes 1-3, plus a REGION per store.
----------------------------------------------------------------------------- */
CREATE OR REPLACE TABLE STORES (
  STORE_ID VARCHAR PRIMARY KEY, STORE_NAME VARCHAR, CITY VARCHAR, COUNTRY VARCHAR,
  REGION VARCHAR, STORE_FORMAT VARCHAR, OPENED_ON DATE, TRAFFIC FLOAT);
INSERT INTO STORES VALUES
  ('S01','Shibuya Crossing','Tokyo','Japan','APAC','Flagship','2021-04-01',1.30),
  ('S02','Shinjuku Station','Tokyo','Japan','APAC','Kiosk','2022-09-15',1.10),
  ('S03','Indiranagar','Bengaluru','India','APAC','Cafe','2023-01-10',1.00),
  ('S04','Bandra West','Mumbai','India','APAC','Cafe','2023-06-20',0.90),
  ('S05','Soho','London','United Kingdom','EMEA','Flagship','2020-11-05',1.00),
  ('S06','SoHo Broadway','New York','United States','AMERICAS','Flagship','2019-08-12',1.20),
  ('S07','Tanjong Pagar','Singapore','Singapore','APAC','Cafe','2024-02-01',0.80),
  ('S08','Surry Hills','Sydney','Australia','APAC','Drive-thru','2024-07-18',0.70);

CREATE OR REPLACE TABLE PRODUCTS (
  PRODUCT_ID VARCHAR PRIMARY KEY, PRODUCT_NAME VARCHAR, CATEGORY VARCHAR,
  BASE_PRICE_USD NUMBER(6,2), UNIT_COST_USD NUMBER(6,2), BASE_DEMAND NUMBER);
INSERT INTO PRODUCTS VALUES
  ('P01','Caffe Latte','Coffee',5.20,1.30,60), ('P02','Flat White','Coffee',5.00,1.25,35),
  ('P03','Espresso','Coffee',3.20,0.60,22),    ('P04','Cold Brew','Coffee',5.50,1.10,30),
  ('P05','Mocha','Coffee',5.80,1.60,18),       ('P06','Matcha Latte','Tea',5.60,1.70,25),
  ('P07','Masala Chai','Tea',4.20,0.90,20),    ('P08','Butter Croissant','Food',3.80,1.20,30),
  ('P09','Banana Bread','Food',3.60,1.00,15),  ('P10','Oat Cookie','Food',2.80,0.70,25);

CREATE OR REPLACE TABLE DAILY_SALES AS
WITH days AS (
  SELECT DATEADD(day, ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1, '2026-06-01'::DATE) AS ORDER_DATE
  FROM TABLE(GENERATOR(ROWCOUNT => 122))),
grid AS (
  SELECT d.ORDER_DATE, s.STORE_ID, s.CITY, s.COUNTRY, s.TRAFFIC,
         p.PRODUCT_ID, p.PRODUCT_NAME, p.CATEGORY, p.BASE_PRICE_USD, p.UNIT_COST_USD, p.BASE_DEMAND
  FROM days d CROSS JOIN STORES s CROSS JOIN PRODUCTS p)
SELECT ORDER_DATE, STORE_ID, PRODUCT_ID,
  GREATEST(0, ROUND(
      BASE_DEMAND * TRAFFIC
      * CASE WHEN PRODUCT_NAME = 'Masala Chai'  AND COUNTRY = 'India' THEN 3.0
             WHEN PRODUCT_NAME = 'Matcha Latte' AND CITY    = 'Tokyo' THEN 2.0
             WHEN PRODUCT_NAME = 'Cold Brew'    AND CITY IN ('New York','Sydney') THEN 1.5
             ELSE 1.0 END
      * IFF(DAYOFWEEKISO(ORDER_DATE) IN (6,7), 1.25, 1.0)
      * CASE WHEN STORE_ID = 'S01' AND ORDER_DATE >= '2026-09-01' AND CATEGORY = 'Coffee' THEN 0.55
             WHEN STORE_ID = 'S01' AND ORDER_DATE >= '2026-09-01'                         THEN 0.80
             WHEN STORE_ID = 'S02' AND ORDER_DATE >= '2026-09-01'                         THEN 1.12
             WHEN STORE_ID = 'S05' AND ORDER_DATE >= '2026-09-01' AND PRODUCT_NAME = 'Cold Brew' THEN 0.50
             WHEN COUNTRY  = 'India' AND ORDER_DATE >= '2026-08-01' AND PRODUCT_NAME = 'Masala Chai' THEN 1.40
             ELSE 1.0 END
      * (0.85 + MOD(ABS(HASH(ORDER_DATE, STORE_ID, PRODUCT_ID)), 31) / 100)
  ))::NUMBER AS UNITS,
  ROUND(BASE_PRICE_USD * CASE COUNTRY WHEN 'India' THEN 0.60 WHEN 'United Kingdom' THEN 1.15
          WHEN 'United States' THEN 1.20 WHEN 'Australia' THEN 1.05 ELSE 1.00 END, 2)::NUMBER(6,2) AS UNIT_PRICE_USD,
  UNIT_COST_USD
FROM grid;

CREATE OR REPLACE TABLE CUSTOMER_FEEDBACK (
  FEEDBACK_ID NUMBER, FEEDBACK_DATE DATE, STORE_ID VARCHAR, STORE_NAME VARCHAR, CITY VARCHAR,
  CHANNEL VARCHAR, RATING NUMBER, FEEDBACK_TEXT VARCHAR);
INSERT INTO CUSTOMER_FEEDBACK VALUES
 (1,'2026-06-04','S01','Shibuya Crossing','Tokyo','App',5,'Best flat white in Shibuya. Fast service even at 8am rush hour.'),
 (2,'2026-06-18','S01','Shibuya Crossing','Tokyo','Google',5,'Matcha latte is perfect, not too sweet. Staff were super friendly.'),
 (3,'2026-07-09','S01','Shibuya Crossing','Tokyo','App',4,'Great coffee, a bit crowded on weekends but worth it.'),
 (4,'2026-09-03','S01','Shibuya Crossing','Tokyo','App',2,'Waited 25 minutes for a latte. Staff said the espresso machine keeps breaking down.'),
 (5,'2026-09-06','S01','Shibuya Crossing','Tokyo','Google',1,'No espresso drinks at all today - machine under repair. Only matcha and tea available. Very disappointing.'),
 (6,'2026-09-10','S01','Shibuya Crossing','Tokyo','Email',2,'エスプレッソマシンが故障していて、ラテが注文できませんでした。待ち時間も長すぎます。'),
 (7,'2026-09-14','S01','Shibuya Crossing','Tokyo','App',2,'The queue was out the door and the coffee tasted burnt. The machine seems to be struggling.'),
 (8,'2026-09-19','S01','Shibuya Crossing','Tokyo','Google',1,'Third time this month the espresso machine is down. I switched to the Shinjuku store.'),
 (9,'2026-09-25','S01','Shibuya Crossing','Tokyo','App',3,'Coffee is back but the wait is still 20+ minutes. They need a second machine.'),
 (10,'2026-07-12','S02','Shinjuku Station','Tokyo','App',5,'Perfect kiosk for a quick espresso before the train.'),
 (11,'2026-09-12','S02','Shinjuku Station','Tokyo','Google',4,'Busier than usual lately, many people coming from Shibuya, but service is still quick.'),
 (12,'2026-09-21','S02','Shinjuku Station','Tokyo','Email',5,'抹茶ラテが最高です。毎朝来ています。'),
 (13,'2026-06-22','S03','Indiranagar','Bengaluru','App',5,'The masala chai here tastes like home. Love the cozy seating.'),
 (14,'2026-08-05','S03','Indiranagar','Bengaluru','Google',5,'Monsoon special chai is amazing on a rainy evening. Please keep it on the menu.'),
 (15,'2026-08-21','S03','Indiranagar','Bengaluru','App',4,'Chai is great but seating is always full now. Need more tables.'),
 (16,'2026-09-15','S03','Indiranagar','Bengaluru','App',4,'Bahut acchi chai hai, but the wifi keeps dropping when I work here.'),
 (17,'2026-07-02','S04','Bandra West','Mumbai','Google',4,'Good cold coffee, a little pricey for Bandra.'),
 (18,'2026-08-28','S04','Bandra West','Mumbai','App',5,'Masala chai and banana bread combo is the best breakfast.'),
 (19,'2026-09-17','S04','Bandra West','Mumbai','Email',3,'Delivery orders arrive late and the chai is cold by then.'),
 (20,'2026-06-10','S05','Soho','London','Google',5,'Proper flat white, finally a place in Soho that gets it right.'),
 (21,'2026-07-25','S05','Soho','London','App',5,'Cold brew is smooth and chocolatey. My summer favourite.'),
 (22,'2026-09-04','S05','Soho','London','App',2,'What happened to the cold brew? The new recipe tastes sour and watery.'),
 (23,'2026-09-11','S05','Soho','London','Google',2,'Cold brew used to be great, now it is acidic. Please bring back the old recipe.'),
 (24,'2026-09-20','S05','Soho','London','Email',3,'Lattes are still good but I stopped ordering cold brew after the recipe change.'),
 (25,'2026-06-15','S06','SoHo Broadway','New York','Google',5,'Cold brew on a hot NYC day is unbeatable. Fast line too.'),
 (26,'2026-08-09','S06','SoHo Broadway','New York','App',4,'Mocha is rich and the croissants are fresh. Prices went up a bit.'),
 (27,'2026-09-23','S06','SoHo Broadway','New York','App',5,'Ordered ahead on the app and it was ready in 3 minutes. Love it.'),
 (28,'2026-07-19','S07','Tanjong Pagar','Singapore','Google',4,'Nice place to work, good matcha. Air-con is very cold.'),
 (29,'2026-09-08','S07','Tanjong Pagar','Singapore','App',4,'Oat cookies sold out by noon every day. Make more please.'),
 (30,'2026-06-28','S08','Surry Hills','Sydney','Google',5,'Drive-thru is quick and the flat white is spot on.'),
 (31,'2026-08-14','S08','Surry Hills','Sydney','App',3,'Drive-thru queue is long on weekend mornings, 15 minutes wait.'),
 (32,'2026-09-27','S08','Surry Hills','Sydney','App',5,'Cold brew is my go-to. Staff remember my order.');


/* -----------------------------------------------------------------------------
   STEP 3 · Governance: who sees what               role: MCP_LAB_ROLE · seconds
   Why : the spreadsheet runs every query as the signed-in user's role, so these
   policies follow the data into Sheets and Excel automatically.
   What happens:
   - Row access policy: SNOWBREW_APAC_MANAGER_ROLE sees only APAC stores' rows.
   - Masking policy: unit costs are NULL for everyone except Finance (and you, the
     owner), so margin metrics come back empty for the store manager.
   It checks CURRENT_ROLE() (the role picked at sign-in), not secondary roles.
----------------------------------------------------------------------------- */
CREATE OR REPLACE TABLE STORE_REGIONS AS SELECT STORE_ID, REGION FROM STORES;   -- lookup for the policy

CREATE OR REPLACE ROW ACCESS POLICY REGION_POLICY AS (P_STORE_ID VARCHAR) RETURNS BOOLEAN ->
  CURRENT_ROLE() IN ('MCP_LAB_ROLE', 'SNOWBREW_FINANCE_ROLE', 'ACCOUNTADMIN')
  OR (CURRENT_ROLE() = 'SNOWBREW_APAC_MANAGER_ROLE'
      AND EXISTS (SELECT 1 FROM SNOWBREW_LAB.SHEETS.STORE_REGIONS r
                  WHERE r.STORE_ID = P_STORE_ID AND r.REGION = 'APAC'));

CREATE OR REPLACE MASKING POLICY COST_MASK AS (VAL NUMBER(6,2)) RETURNS NUMBER(6,2) ->
  CASE WHEN CURRENT_ROLE() IN ('MCP_LAB_ROLE', 'SNOWBREW_FINANCE_ROLE', 'ACCOUNTADMIN') THEN VAL ELSE NULL END;

ALTER TABLE STORES            ADD ROW ACCESS POLICY REGION_POLICY ON (STORE_ID);
ALTER TABLE DAILY_SALES       ADD ROW ACCESS POLICY REGION_POLICY ON (STORE_ID);
ALTER TABLE CUSTOMER_FEEDBACK ADD ROW ACCESS POLICY REGION_POLICY ON (STORE_ID);
ALTER TABLE PRODUCTS    MODIFY COLUMN UNIT_COST_USD SET MASKING POLICY COST_MASK;
ALTER TABLE DAILY_SALES MODIFY COLUMN UNIT_COST_USD SET MASKING POLICY COST_MASK;


/* -----------------------------------------------------------------------------
   STEP 4 · One semantic view for everyone           role: MCP_LAB_ROLE · seconds
   Why : CoCo in Sheets/Excel uses semantic views for metrics, so "revenue" and
   "gross margin" mean the same thing in every workbook.
----------------------------------------------------------------------------- */
CREATE OR REPLACE SEMANTIC VIEW SNOWBREW_LAB.SHEETS.SNOWBREW_FINANCE
  TABLES (
    sales AS SNOWBREW_LAB.SHEETS.DAILY_SALES
      PRIMARY KEY (ORDER_DATE, STORE_ID, PRODUCT_ID)
      WITH SYNONYMS ('orders', 'transactions', 'daily sales')
      COMMENT = 'Units sold per store, product and day',
    stores AS SNOWBREW_LAB.SHEETS.STORES
      PRIMARY KEY (STORE_ID)
      WITH SYNONYMS ('shops', 'cafes', 'locations')
      COMMENT = 'Snowbrew store master data',
    products AS SNOWBREW_LAB.SHEETS.PRODUCTS
      PRIMARY KEY (PRODUCT_ID)
      WITH SYNONYMS ('menu items', 'drinks')
      COMMENT = 'Menu items with price and unit cost'
  )
  RELATIONSHIPS (
    sales_to_stores   AS sales (STORE_ID)   REFERENCES stores,
    sales_to_products AS sales (PRODUCT_ID) REFERENCES products
  )
  FACTS (
    sales.units_sold AS sales.UNITS COMMENT = 'Number of items sold',
    sales.revenue AS sales.UNITS * sales.UNIT_PRICE_USD COMMENT = 'Revenue in USD',
    sales.cogs AS sales.UNITS * sales.UNIT_COST_USD COMMENT = 'Cost of goods sold in USD'
  )
  DIMENSIONS (
    sales.order_date AS sales.ORDER_DATE WITH SYNONYMS ('date', 'day') COMMENT = 'Date of sale',
    sales.order_month AS DATE_TRUNC('MONTH', sales.ORDER_DATE) WITH SYNONYMS ('month') COMMENT = 'Month of sale (first day of month)',
    stores.store_name AS stores.STORE_NAME WITH SYNONYMS ('store', 'shop', 'location') COMMENT = 'Store name, e.g. Shibuya Crossing',
    stores.city AS stores.CITY COMMENT = 'City of the store',
    stores.country AS stores.COUNTRY COMMENT = 'Country of the store',
    stores.region AS stores.REGION COMMENT = 'APAC, EMEA or AMERICAS',
    stores.store_format AS stores.STORE_FORMAT COMMENT = 'Flagship, Kiosk, Cafe or Drive-thru',
    products.product_name AS products.PRODUCT_NAME WITH SYNONYMS ('product', 'item', 'drink') COMMENT = 'Menu item name',
    products.category AS products.CATEGORY COMMENT = 'Coffee, Tea or Food'
  )
  METRICS (
    sales.total_revenue AS SUM(sales.revenue) WITH SYNONYMS ('sales', 'turnover', 'revenue') COMMENT = 'Total revenue in USD',
    sales.total_units AS SUM(sales.units_sold) WITH SYNONYMS ('volume', 'units', 'cups sold') COMMENT = 'Total units sold',
    sales.gross_margin AS SUM(sales.revenue) - SUM(sales.cogs) COMMENT = 'Revenue minus cost of goods sold, USD',
    sales.gross_margin_pct AS (SUM(sales.revenue) - SUM(sales.cogs)) / NULLIF(SUM(sales.revenue), 0) COMMENT = 'Gross margin as a fraction of revenue'
  )
  COMMENT = 'Snowbrew Coffee Co. finance metrics, Jun-Sep 2026'
  AI_SQL_GENERATION 'Revenue and margin are in USD. Data covers 2026-06-01 to 2026-09-30. "Last month" means September 2026. Round money to 2 decimals.';

-- Both business roles may read the data, the reviews and the semantic view
GRANT USAGE ON DATABASE SNOWBREW_LAB TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT USAGE ON DATABASE SNOWBREW_LAB TO ROLE SNOWBREW_APAC_MANAGER_ROLE;
GRANT USAGE ON SCHEMA SNOWBREW_LAB.SHEETS TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT USAGE ON SCHEMA SNOWBREW_LAB.SHEETS TO ROLE SNOWBREW_APAC_MANAGER_ROLE;
GRANT SELECT ON TABLE STORES TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT SELECT ON TABLE PRODUCTS TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT SELECT ON TABLE DAILY_SALES TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT SELECT ON TABLE CUSTOMER_FEEDBACK TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT SELECT ON TABLE STORES TO ROLE SNOWBREW_APAC_MANAGER_ROLE;
GRANT SELECT ON TABLE PRODUCTS TO ROLE SNOWBREW_APAC_MANAGER_ROLE;
GRANT SELECT ON TABLE DAILY_SALES TO ROLE SNOWBREW_APAC_MANAGER_ROLE;
GRANT SELECT ON TABLE CUSTOMER_FEEDBACK TO ROLE SNOWBREW_APAC_MANAGER_ROLE;
GRANT SELECT ON SEMANTIC VIEW SNOWBREW_FINANCE TO ROLE SNOWBREW_FINANCE_ROLE;
GRANT SELECT ON SEMANTIC VIEW SNOWBREW_FINANCE TO ROLE SNOWBREW_APAC_MANAGER_ROLE;


/* -----------------------------------------------------------------------------
   STEP 5 · Sign-in for the spreadsheet add-ins       role: ACCOUNTADMIN · seconds
   What happens: creates ONE public OAuth client (PKCE, no secret) that both the
   Google Sheets and the Excel add-in use (same redirect URL, per Snowflake's docs).
   IF NOT EXISTS on purpose: re-creating it would sign everyone out.
   Copy OAUTH_CLIENT_ID from the result; you paste it into the add-in once.
----------------------------------------------------------------------------- */
USE ROLE ACCOUNTADMIN;
CREATE SECURITY INTEGRATION IF NOT EXISTS SNOWBREW_COCO_SHEETS_OAUTH
  TYPE = OAUTH
  OAUTH_CLIENT = CUSTOM
  OAUTH_CLIENT_TYPE = 'PUBLIC'
  OAUTH_REDIRECT_URI = 'https://ai.snowflake.com/static/excel/oauth/callback.html'
  OAUTH_ENFORCE_PKCE = TRUE
  OAUTH_ISSUE_REFRESH_TOKENS = TRUE
  OAUTH_REFRESH_TOKEN_VALIDITY = 86400
  ENABLED = TRUE
  COMMENT = 'Episode 4: Snowflake CoCo for Google Sheets / Excel';

SELECT PARSE_JSON(SYSTEM$SHOW_OAUTH_CLIENT_SECRETS('SNOWBREW_COCO_SHEETS_OAUTH')):OAUTH_CLIENT_ID::STRING AS OAUTH_CLIENT_ID,
       CURRENT_ORGANIZATION_NAME() || '-' || CURRENT_ACCOUNT_NAME()                                       AS ACCOUNT_IDENTIFIER;
