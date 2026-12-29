-- 01. Load the raw file exactly as published. Nothing is cleaned here.
DROP SCHEMA IF EXISTS rt CASCADE;
CREATE SCHEMA rt;
CREATE TABLE rt.raw (
  invoice_no text, stock_code text, description text, quantity int,
  invoice_date text, unit_price numeric(12,3), customer_id text, country text
);
\copy rt.raw FROM 'data/online_retail.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
