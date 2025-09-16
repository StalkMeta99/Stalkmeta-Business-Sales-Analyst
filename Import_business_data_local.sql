-- First create data base and import a lot of Data using Local Infile For faster import --

Create DATABASE business_sale_data;
USE business_sale_data;
CREATE TABLE customers
(customer_id INT,
name	TEXT,
age	INT,
gender	TEXT,
city	TEXT,
loyalty_points INT
);
CREATE TABLE inventory
(store_id	INT,
product_id	INT,
stock_quantity	INT,
restock_date DATETIME
);
CREATE TABLE products
(product_id	INT,
name TEXT,
category TEXT,
cost_price	DECIMAL(15,2),
selling_price DECIMAL(15,2)
);
CREATE TABLE promotions
(promo_id	INT,
product_id	INT,
start_date	Datetime,
end_date	Datetime,
discount_percentage INT
);
CREATE TABLE sales
(sale_id	INT,
store_id	INT,
customer_id	INT,
product_id	INT,
`date`	Datetime,
quantity	INT,
discount INT
);
CREATE TABLE stores
(store_id	INT,
name TEXT,
location TEXT,
manager	TEXT,
open_date Datetime
);

SET GLOBAL LOCAL_INFILE=ON;

LOAD DATA LOCAL INFILE 'C:/Users/Doomer/OneDrive/Desktop/Business Sale Project/customers.csv' INTO TABLE customers
FIELDS terminated by ','
enclosed by '"'
Lines terminated by '\n'
Ignore 1 lines;

LOAD DATA LOCAL INFILE 'C:/Users/Doomer/OneDrive/Desktop/Business Sale Project/inventory.csv' INTO TABLE inventory
FIELDS terminated by ','
enclosed by '"'
Lines terminated by '\n'
Ignore 1 lines;

LOAD DATA LOCAL INFILE 'C:/Users/Doomer/OneDrive/Desktop/Business Sale Project/products.csv' INTO TABLE products
FIELDS terminated by ','
enclosed by '"'
Lines terminated by '\n'
Ignore 1 lines;

LOAD DATA LOCAL INFILE 'C:/Users/Doomer/OneDrive/Desktop/Business Sale Project/promotions.csv' INTO TABLE promotions
FIELDS terminated by ','
enclosed by '"'
Lines terminated by '\n'
Ignore 1 lines;

LOAD DATA LOCAL INFILE 'C:/Users/Doomer/OneDrive/Desktop/Business Sale Project/sales.csv' INTO TABLE sales
FIELDS terminated by ','
enclosed by '"'
Lines terminated by '\n'
Ignore 1 lines;

LOAD DATA LOCAL INFILE 'C:/Users/Doomer/OneDrive/Desktop/Business Sale Project/stores.csv' INTO TABLE stores
FIELDS terminated by ','
enclosed by '"'
Lines terminated by '\n'
Ignore 1 lines;