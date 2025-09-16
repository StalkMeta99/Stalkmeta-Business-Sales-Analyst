-- 1 Top 10 products by total sales revenue (all stores)

WITH line AS (
SELECT s.product_id,SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue
FROM sales s
JOIN products p USING (product_id)
GROUP BY s.product_id
)
SELECT p.product_id, p.name, p.category, l.revenue
FROM line l
JOIN products p USING (product_id)
ORDER BY l.revenue DESC
LIMIT 10;

--  2 Top 5 stores by revenue + their customer demographics
-- Top 5 stores by revenue

WITH store_rev AS (
SELECT s.store_id,SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue
FROM sales s
JOIN products p USING (product_id)
GROUP BY s.store_id
),
top5 AS (SELECT store_id 
FROM store_rev 
ORDER BY revenue DESC 
LIMIT 5
)
-- Demographics of customers who shopped at those stores

SELECT st.store_id, st.name AS store_name, st.location,
	COUNT(DISTINCT sa.customer_id) AS unique_customers,
	AVG(c.age) AS avg_age,
	SUM(sa.customer_id IS NOT NULL) AS visits, -- row count
	SUM(sa.quantity * p.selling_price * (1 - COALESCE(sa.discount,0)/100)) AS revenue,
	SUM(c.gender='Male')/COUNT(*) AS pct_male,
	SUM(c.gender='Female')/COUNT(*) AS pct_female
FROM sales sa
JOIN top5 t ON sa.store_id = t.store_id
JOIN stores st ON st.store_id = sa.store_id
JOIN customers c ON c.customer_id = sa.customer_id
JOIN products p USING (product_id)
GROUP BY st.store_id, st.name, st.location
ORDER BY revenue DESC;

-- 3 Average purchase quantity per customer; identify heavy buyers (top 10%)

WITH cust_qty AS (
SELECT customer_id,
	AVG(quantity) AS avg_qty_per_txn,
	SUM(quantity) AS total_qty,
	COUNT(*) AS txn_count
  FROM sales
  GROUP BY customer_id
),
ranked AS (
SELECT *,NTILE(10) OVER (ORDER BY total_qty DESC) AS qty_decile
FROM cust_qty
)
SELECT * 
FROM ranked
ORDER BY total_qty DESC;

-- 4 Sales trends by month & category (seasonality)
SELECT DATE_FORMAT(s.date, '%Y-%m') AS ym,
	p.category,
	SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue,
	SUM(s.quantity) AS units
FROM sales s
JOIN products p
USING (product_id)
GROUP BY ym, p.category
ORDER BY ym, p.category;

-- 5 Promotion effectiveness (during vs outside promotion windows)

WITH sales_enriched AS (
SELECT s.*,p.selling_price,
CASE WHEN pr.product_id IS NOT NULL THEN TRUE 
ELSE FALSE 
END AS during_promo
FROM sales s
JOIN products p USING (product_id)
LEFT JOIN promotions pr
ON pr.product_id = s.product_id
AND s.date BETWEEN pr.start_date AND pr.end_date
)
SELECT during_promo,
COUNT(*) AS lines_num,
SUM(quantity) AS units,
SUM(quantity * selling_price * (1 - COALESCE(discount,0)/100)) AS revenue,
AVG(discount) AS avg_discount
FROM sales_enriched
GROUP BY during_promo;

-- 6 Products with high stock but low sales

WITH sales30 AS (SELECT store_id, product_id,SUM(CASE WHEN date >= DATE_SUB((SELECT MAX(date) 
FROM sales), INTERVAL 30 DAY)
THEN quantity ELSE 0 END) AS units_30d
FROM sales
GROUP BY store_id, product_id)
SELECT i.store_id, st.name AS store_name, i.product_id, p.name AS product_name,
       i.stock_quantity, s.units_30d
FROM inventory i
LEFT JOIN sales30 s USING (store_id, product_id)
JOIN products p USING (product_id)
JOIN stores st USING (store_id)
WHERE i.stock_quantity >= 100  
AND COALESCE(s.units_30d,0) <= 5 
ORDER BY i.stock_quantity DESC, s.units_30d ASC;

-- 7 Top 5 cities by total revenue

SELECT c.city,SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue
FROM sales s
JOIN customers c USING (customer_id)
JOIN products p USING (product_id)
GROUP BY c.city
ORDER BY revenue DESC
LIMIT 5;

-- 8 Average discount per category & impact on revenue

SELECT p.category,
	AVG(COALESCE(s.discount,0)/100) AS avg_discount,
	SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue,
	SUM(s.quantity) AS units
FROM sales s
JOIN products p USING (product_id)
GROUP BY p.category
ORDER BY avg_discount DESC;

-- 9 Customer age distribution by category purchased

SELECT p.category,
CASE
	WHEN c.age < 18 THEN '<18'
	WHEN c.age BETWEEN 18 AND 24 THEN '18-24'
	WHEN c.age BETWEEN 25 AND 34 THEN '25-34'
	WHEN c.age BETWEEN 35 AND 44 THEN '35-44'
	WHEN c.age BETWEEN 45 AND 54 THEN '45-54'
	WHEN c.age BETWEEN 55 AND 64 THEN '55-64'
ELSE '65+'
	END AS age_band,
	COUNT(DISTINCT s.customer_id) AS customers,
	COUNT(*) AS lines_num,
	SUM(s.quantity) AS units
FROM sales s
JOIN customers c USING (customer_id)
JOIN products p USING (product_id)
GROUP BY p.category, age_band
ORDER BY p.category, age_band;

-- 10 Frequently purchased together (market basket: same customer & date)

WITH baskets AS (
SELECT customer_id, DATE(date) AS d, product_id
FROM sales
GROUP BY customer_id, DATE(date), product_id
),
pairs AS (
SELECT b1.product_id AS product_a,
	b2.product_id AS product_b,
	COUNT(*) AS pair_cnt
FROM baskets b1
JOIN baskets b2
ON b1.customer_id = b2.customer_id
AND b1.d = b2.d
AND b1.product_id < b2.product_id
GROUP BY b1.product_id, b2.product_id
)
SELECT pa.product_a, p1.name AS product_a_name,
	pa.product_b, p2.name AS product_b_name,
	pa.pair_cnt
FROM pairs pa
JOIN products p1 
ON p1.product_id = pa.product_a
JOIN products p2 
ON p2.product_id = pa.product_b
ORDER BY pa.pair_cnt DESC
LIMIT 20;

-- 11 Loyalty points vs purchase frequency (correlation)

WITH cust_stats AS (
SELECT c.customer_id,
	c.loyalty_points,
	COUNT(*) AS txn_count
FROM customers c
LEFT JOIN sales s ON s.customer_id = c.customer_id
GROUP BY c.customer_id, c.loyalty_points
)
SELECT AVG(loyalty_points) AS avg_lp,
  AVG(txn_count) AS avg_txn,
  (AVG(loyalty_points * txn_count) - AVG(loyalty_points)*AVG(txn_count))/ (STDDEV_SAMP(loyalty_points) * STDDEV_SAMP(txn_count)) AS pearson_corr
FROM cust_stats;

-- 12 Highest-margin products

SELECT product_id, name, category,(selling_price - cost_price) AS unit_margin
FROM products
ORDER BY unit_margin DESC
LIMIT 20;

-- 13 Sales performance: new vs old stores

WITH maxd AS (
SELECT MAX(date) AS max_date 
FROM sales),
labeled AS (SELECT st.store_id, st.name,
CASE 
	WHEN st.open_date >= DATE_SUB((SELECT max_date FROM maxd), INTERVAL 365 DAY)
	THEN 'New' 
	ELSE 'Old' 
END AS store_age_band
FROM stores st
),
rev AS (
SELECT s.store_id,SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue
FROM sales s
JOIN products p USING (product_id)
GROUP BY s.store_id
)
SELECT l.store_age_band,
COUNT(*) AS store_count,
SUM(r.revenue) AS total_revenue,
AVG(r.revenue) AS avg_revenue_per_store
FROM labeled l
JOIN rev r ON r.store_id = l.store_id
GROUP BY l.store_age_band;

-- 14 Repeat customer behavior & churn (90-day rule)
WITH per_cust AS (
SELECT customer_id,
	COUNT(*) AS txn_count,
	MIN(date) AS first_purchase,
	MAX(date) AS last_purchase
FROM sales
GROUP BY customer_id
),
maxd AS (SELECT MAX(date) AS max_date FROM sales)
SELECT SUM(txn_count >= 2) AS repeat_customers,
  SUM(txn_count = 1) AS one_time_customers,
  SUM(last_purchase < DATE_SUB((SELECT max_date FROM maxd), INTERVAL 90 DAY)) AS churned_customers,
  COUNT(*) AS total_customers
FROM per_cust;

-- 15 Peak sales day of week by category

WITH dow_rev AS (
SELECT p.category, DAYNAME(s.date) AS dow,
	SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue,
	RANK() OVER (PARTITION BY p.category ORDER BY SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) DESC) AS rnk
FROM sales s
JOIN products p USING (product_id)
GROUP BY p.category, dow
)
SELECT * 
FROM dow_rev 
WHERE rnk = 1;

-- 16 Store location vs sales performance

SELECT st.location,
	SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue,
	SUM(s.quantity) AS units,
	COUNT(DISTINCT s.store_id) AS stores
FROM sales s
JOIN products p USING (product_id)
JOIN stores st USING (store_id)
GROUP BY st.location
ORDER BY revenue DESC;

-- 17 Top 20 highest sell amount product and mention it name

WITH sold AS (
SELECT product_id, SUM(quantity) AS units_sold
FROM sales 
GROUP BY product_id
)
SELECT *
FROM products p
JOIN sold s USING (product_id)
order by units_sold DESC
Limit 20;

-- 18 Inventory vs sales velocity (stock optimization)

WITH horizon AS (SELECT DATE_SUB((SELECT MAX(date) FROM sales), INTERVAL 30 DAY) AS start_dt),
vel AS (
SELECT s.store_id, s.product_id,
SUM(CASE WHEN s.date >= (SELECT start_dt FROM horizon) THEN s.quantity ELSE 0 END) / 30.0 AS daily_units_30d
FROM sales s
GROUP BY s.store_id, s.product_id
)
SELECT i.store_id, st.name AS store_name, i.product_id, p.name AS product_name,
	i.stock_quantity, v.daily_units_30d,
	i.stock_quantity / NULLIF(v.daily_units_30d,0) AS days_of_supply
FROM inventory i
LEFT JOIN vel v USING (store_id, product_id)
JOIN products p USING (product_id)
JOIN stores st USING (store_id)
ORDER BY days_of_supply DESC;   -- largest excess first

-- 19 Promotions that cannibalized other products (same category drop)
-- Compare non-promoted products' revenue during promotion windows vs just before
WITH promo_windows AS (
  SELECT pr.product_id, pr.start_date, pr.end_date, p.category
  FROM promotions pr
  JOIN products p USING (product_id)
),
nonpromo_lines AS (
SELECT s.store_id, s.product_id, p.category, s.date,
	s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100) AS revenue
FROM sales s
JOIN products p USING (product_id)
),
during_day AS (
SELECT np.store_id, pw.category,
	SUM(np.revenue) AS revenue_during
FROM nonpromo_lines np
JOIN promo_windows pw
ON np.product_id = pw.product_id
AND np.date BETWEEN pw.start_date AND pw.end_date
GROUP BY np.store_id, pw.category
),
before_day AS (
SELECT np.store_id, pw.category,
	SUM(np.revenue) AS revenue_before
FROM nonpromo_lines np
JOIN promo_windows pw
ON np.product_id = pw.product_id
AND np.date BETWEEN DATE_SUB(pw.start_date, INTERVAL DATEDIFF(pw.end_date, pw.start_date)+1 DAY)
AND DATE_SUB(pw.start_date, INTERVAL 1 DAY)
GROUP BY np.store_id, pw.category
)
SELECT d.store_id, st.name AS store_name, d.category,
	b.revenue_before, d.revenue_during,
	(d.revenue_during - b.revenue_before) AS delta_revenue
FROM during_day d
JOIN before_day b ON b.store_id = d.store_id AND b.category = d.category
JOIN stores st ON st.store_id = d.store_id
ORDER BY delta_revenue ASC;  -- most negative = strongest cannibalization

-- 20 Discount vs revenue trends by month & category
SELECT DATE_FORMAT(s.date, '%Y-%m') AS ym,
	p.category,
	AVG(COALESCE(s.discount,0)/100) AS avg_discount,
	SUM(s.quantity * p.selling_price * (1 - COALESCE(s.discount,0)/100)) AS revenue,
	SUM(s.quantity) AS units
FROM sales s
JOIN products p USING (product_id)
GROUP BY ym, p.category
ORDER BY ym, p.category;