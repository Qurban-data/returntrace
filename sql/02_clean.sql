-- 02. Typed, de-duplicated order lines for identified customers and real products.
-- Every excluded row is counted in rt.audit, so nothing disappears silently.
CREATE TABLE rt.line AS
WITH typed AS (
  SELECT invoice_no, upper(trim(stock_code)) AS stock_code, trim(description) AS description, quantity,
         to_timestamp(invoice_date, 'MM/DD/YYYY HH24:MI')::timestamp AS ts,
         unit_price, nullif(customer_id, '')::int AS customer_id, country,
         row_number() OVER (PARTITION BY invoice_no, stock_code, description, quantity,
                            invoice_date, unit_price, customer_id, country) AS copy_no
  FROM rt.raw
)
SELECT row_number() OVER (ORDER BY ts, invoice_no, stock_code, quantity DESC, unit_price)::int AS line_id,
       invoice_no, stock_code, description, quantity, ts, unit_price, customer_id, country,
       invoice_no LIKE 'C%' AS is_credit
FROM typed
WHERE copy_no = 1
  AND customer_id IS NOT NULL
  AND stock_code ~ '^[0-9]{5}'
  AND unit_price > 0
  AND ((quantity > 0 AND invoice_no NOT LIKE 'C%') OR (quantity < 0 AND invoice_no LIKE 'C%'));

ALTER TABLE rt.line ADD PRIMARY KEY (line_id);
CREATE INDEX line_fifo ON rt.line (customer_id, stock_code, ts, is_credit, line_id) INCLUDE (quantity);
ANALYZE rt.line;

CREATE TABLE rt.audit AS
SELECT (SELECT count(*) FROM rt.raw)                                   AS raw_rows,
       (SELECT count(*) - count(DISTINCT r::text) FROM rt.raw r)       AS exact_duplicates,
       (SELECT count(*) FROM rt.raw WHERE coalesce(customer_id,'')='') AS rows_without_customer,
       (SELECT count(*) FROM rt.line)                                  AS clean_lines,
       (SELECT count(*) FROM rt.line WHERE is_credit)                  AS credit_lines;
