-- REES46 funnel project: all queries in run order (DuckDB dialect)
-- Source: Kaggle "eCommerce behavior data from multi category store", file 2019-Nov.csv
-- Replace the path below with your own. Results quoted in the README come from running these exact queries.

-- 0. LOAD: 5% user-level sample (keeps whole user journeys)
CREATE OR REPLACE TABLE events AS
SELECT * FROM read_csv_auto(
  '/kaggle/input/datasets/mkechinov/ecommerce-behavior-data-from-multi-category-store/2019-Nov.csv')
WHERE hash(user_id) % 20 = 0;

SELECT COUNT(*) AS total_rows FROM events;
DESCRIBE events;
SELECT event_type, COUNT(*) AS n FROM events GROUP BY 1 ORDER BY 2 DESC;

-- 1. DATA CHECKS
SELECT MIN(event_time) AS first_event, MAX(event_time) AS last_event,
  COUNT(DISTINCT user_id) AS users, COUNT(DISTINCT user_session) AS sessions,
  COUNT(DISTINCT product_id) AS products FROM events;

SELECT
  COUNT(*) FILTER (WHERE event_time IS NULL) AS null_time,
  COUNT(*) FILTER (WHERE event_type IS NULL) AS null_type,
  COUNT(*) FILTER (WHERE product_id IS NULL) AS null_product,
  COUNT(*) FILTER (WHERE category_code IS NULL) AS null_category_code,
  COUNT(*) FILTER (WHERE brand IS NULL) AS null_brand,
  COUNT(*) FILTER (WHERE price IS NULL) AS null_price,
  COUNT(*) FILTER (WHERE user_id IS NULL) AS null_user,
  COUNT(*) FILTER (WHERE user_session IS NULL) AS null_session FROM events;

SELECT (SELECT COUNT(*) FROM events)
     - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM events)) AS exact_duplicate_rows;

SELECT MIN(price) AS min_price, MAX(price) AS max_price,
  quantile_cont(price, 0.5) AS p50, quantile_cont(price, 0.95) AS p95,
  quantile_cont(price, 0.99) AS p99,
  COUNT(*) FILTER (WHERE price = 0) AS zero_price,
  COUNT(*) FILTER (WHERE price < 0) AS negative_price FROM events;

SELECT CAST(event_time AS DATE) AS day, COUNT(*) AS events FROM events GROUP BY 1 ORDER BY 1;

SELECT event_type, SUM(c-1) AS extra_rows FROM (
  SELECT event_type, COUNT(*) AS c FROM events
  GROUP BY event_time, event_type, product_id, category_id, category_code,
           brand, price, user_id, user_session
  HAVING COUNT(*) > 1) GROUP BY event_type;

SELECT event_type,
  COUNT(*) FILTER (WHERE price = 0) AS zero_price_rows, COUNT(*) AS total_rows
FROM events GROUP BY event_type;

SELECT CAST(event_time AS DATE) AS day,
  COUNT(*) FILTER (WHERE event_type='view') AS views,
  COUNT(*) FILTER (WHERE event_type='cart') AS carts,
  COUNT(*) FILTER (WHERE event_type='purchase') AS purchases
FROM events GROUP BY 1 ORDER BY 1;

SELECT COUNT(*) AS sessions_with_multiple_users FROM (
  SELECT user_session FROM events GROUP BY 1 HAVING COUNT(DISTINCT user_id) > 1);

SELECT COUNT(*) AS purchase_sessions,
  COUNT(*) FILTER (WHERE views = 0) AS without_view,
  COUNT(*) FILTER (WHERE carts = 0) AS without_cart FROM (
  SELECT user_session,
    COUNT(*) FILTER (WHERE event_type='view') AS views,
    COUNT(*) FILTER (WHERE event_type='cart') AS carts,
    COUNT(*) FILTER (WHERE event_type='purchase') AS purchases
  FROM events GROUP BY 1) WHERE purchases > 0;

-- 2. CLEAN: remove exact duplicates
CREATE OR REPLACE TABLE events_clean AS SELECT DISTINCT * FROM events;

-- Share of purchase sessions with no cart event, by day (used to choose the analysis window)
SELECT day, COUNT(*) AS purchase_sessions,
  COUNT(*) FILTER (WHERE carts = 0) AS no_cart_event,
  ROUND(100.0 * COUNT(*) FILTER (WHERE carts = 0) / COUNT(*), 1) AS pct_no_cart
FROM (
  SELECT user_session,
    CAST(MIN(event_time) FILTER (WHERE event_type = 'purchase') AS DATE) AS day,
    COUNT(*) FILTER (WHERE event_type = 'cart') AS carts,
    COUNT(*) FILTER (WHERE event_type = 'purchase') AS purchases
  FROM events_clean GROUP BY user_session
) WHERE purchases > 0
GROUP BY day ORDER BY day;

-- 3. SESSION TABLE AND ANALYSIS WINDOW (8-13 Nov and 18-30 Nov)
CREATE OR REPLACE TABLE sessions AS
SELECT user_session, MIN(user_id) AS user_id,
  CAST(MIN(event_time) AS DATE) AS day,
  COUNT(*) FILTER (WHERE event_type='view') AS views,
  COUNT(DISTINCT product_id) FILTER (WHERE event_type='view') AS products_viewed,
  COUNT(*) FILTER (WHERE event_type='cart') AS carts,
  COUNT(*) FILTER (WHERE event_type='purchase') AS purchases,
  COALESCE(SUM(price) FILTER (WHERE event_type='purchase'), 0) AS revenue
FROM events_clean GROUP BY user_session;

CREATE OR REPLACE TABLE sessions_w AS
SELECT * FROM sessions
WHERE day BETWEEN DATE '2019-11-08' AND DATE '2019-11-13'
   OR day BETWEEN DATE '2019-11-18' AND DATE '2019-11-30';

-- 4. FUNNEL AND METRICS
SELECT s1 AS view_sessions, s2 AS cart_sessions, s3 AS purchase_sessions,
  ROUND(100.0*s2/s1, 2) AS view_to_cart_pct,
  ROUND(100.0*s3/s2, 2) AS cart_to_purchase_pct,
  ROUND(100.0*s3/s1, 2) AS overall_conversion_pct,
  ROUND(100.0*(s1-s2)/s1, 2) AS dropoff_view_cart_pct,
  ROUND(100.0*(s2-s3)/s2, 2) AS dropoff_cart_purchase_pct
FROM (SELECT
  COUNT(*) FILTER (WHERE views>0) AS s1,
  COUNT(*) FILTER (WHERE views>0 AND carts>0) AS s2,
  COUNT(*) FILTER (WHERE views>0 AND carts>0 AND purchases>0) AS s3
  FROM sessions_w);

SELECT COUNT(*) AS all_sessions,
  COUNT(*) FILTER (WHERE purchases>0) AS all_purchase_sessions,
  COUNT(*) FILTER (WHERE purchases>0 AND (views=0 OR carts=0)) AS purchase_sessions_left_out
FROM sessions_w;

WITH u AS (SELECT user_id, SUM(views) v, SUM(carts) c, SUM(purchases) p
           FROM sessions_w GROUP BY user_id)
SELECT COUNT(*) FILTER (WHERE v>0) AS u_view,
  COUNT(*) FILTER (WHERE v>0 AND c>0) AS u_cart,
  COUNT(*) FILTER (WHERE v>0 AND c>0 AND p>0) AS u_purchase FROM u;

SELECT ROUND(AVG(products_viewed) FILTER (WHERE views>0), 2) AS avg_products_viewed_per_session,
  ROUND(AVG(carts) FILTER (WHERE carts>0), 2) AS avg_cart_events_per_cart_session,
  ROUND(AVG(revenue) FILTER (WHERE purchases>0), 2) AS avg_revenue_per_purchasing_session
FROM sessions_w;

-- 5. SEGMENT ATTRIBUTES (from the FIRST product viewed in each session)
CREATE OR REPLACE TABLE sess_attr AS
WITH s AS (
  SELECT user_session, MIN(user_id) AS user_id, MIN(event_time) AS start_ts,
    COALESCE(NULLIF(split_part(arg_min(category_code, event_time) FILTER (WHERE event_type='view'), '.', 1), ''), 'unknown') AS category,
    COALESCE(arg_min(brand, event_time) FILTER (WHERE event_type='view'), 'unknown') AS brand,
    arg_min(price, event_time) FILTER (WHERE event_type='view') AS first_price
  FROM events_clean GROUP BY user_session)
SELECT *, CASE WHEN row_number() OVER (PARTITION BY user_id ORDER BY start_ts)=1
               THEN 'new' ELSE 'returning' END AS user_type
FROM s;

CREATE OR REPLACE TABLE seg AS
SELECT w.user_session, w.views, w.carts, w.purchases, a.category, a.brand, a.user_type,
  CASE WHEN a.first_price IS NULL THEN 'unknown'
       WHEN a.first_price = 0 THEN 'zero_price'
       WHEN a.first_price < 50 THEN '1_under_50'
       WHEN a.first_price < 150 THEN '2_50_to_150'
       WHEN a.first_price < 400 THEN '3_150_to_400'
       ELSE '4_400_plus' END AS price_band,
  dayname(w.day) AS weekday
FROM sessions_w w JOIN sess_attr a USING (user_session)
WHERE w.views > 0;

-- Segment report: repeat with category, price_band, weekday, user_type, brand
SELECT category AS segment, COUNT(*) AS sessions,
  COUNT(*) FILTER (WHERE carts>0) AS cart_sessions,
  COUNT(*) FILTER (WHERE carts>0 AND purchases>0) AS purchase_sessions,
  ROUND(100.0*COUNT(*) FILTER (WHERE carts>0)/COUNT(*), 2) AS view_to_cart_pct,
  ROUND(100.0*COUNT(*) FILTER (WHERE carts>0 AND purchases>0)
        / NULLIF(COUNT(*) FILTER (WHERE carts>0), 0), 2) AS cart_to_purchase_pct
FROM seg GROUP BY 1 ORDER BY sessions DESC;

-- 6. BROWSING DEPTH AND NEW-vs-RETURNING CHECKS (hypothesis evidence)
CREATE OR REPLACE TABLE seg2 AS
SELECT s.*, w.products_viewed FROM seg s JOIN sessions_w w USING (user_session);

SELECT CASE WHEN products_viewed=1 THEN '1' WHEN products_viewed=2 THEN '2'
            WHEN products_viewed<=4 THEN '3-4' ELSE '5+' END AS segment,
  COUNT(*) AS sessions, COUNT(*) FILTER (WHERE carts>0) AS cart_sessions,
  ROUND(100.0*COUNT(*) FILTER (WHERE carts>0)/COUNT(*), 2) AS view_to_cart_pct
FROM seg2 GROUP BY 1 ORDER BY 1;

SELECT category || ' | ' || user_type AS segment, COUNT(*) AS sessions,
  COUNT(*) FILTER (WHERE carts>0) AS cart_sessions,
  ROUND(100.0*COUNT(*) FILTER (WHERE carts>0)/COUNT(*), 2) AS view_to_cart_pct
FROM seg2 WHERE category IN ('electronics','computers','apparel','furniture','unknown')
GROUP BY 1 ORDER BY 1;

SELECT price_band || ' | ' || user_type AS segment, COUNT(*) AS sessions,
  COUNT(*) FILTER (WHERE carts>0) AS cart_sessions,
  ROUND(100.0*COUNT(*) FILTER (WHERE carts>0)/COUNT(*), 2) AS view_to_cart_pct
FROM seg2 WHERE price_band NOT IN ('zero_price','unknown')
GROUP BY 1 ORDER BY 1;
