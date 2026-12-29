-- 04. Which products come back, and how fast? Only possible after the FIFO trace.
CREATE VIEW rt.product_returns AS
SELECT stock_code, mode() WITHIN GROUP (ORDER BY description) AS product,
       count(DISTINCT customer_id) AS buyers, sum(quantity) AS sold, sum(units_returned) AS returned,
       round(100.0 * sum(units_returned) / sum(quantity), 2) AS return_rate,
       round(sum(units_returned * unit_price), 2) AS value_returned
FROM rt.net_line GROUP BY stock_code;

CREATE VIEW rt.days_to_return AS
WITH d AS (
  SELECT extract(epoch FROM r.ts - p.ts) / 86400 AS days, m.units, m.units * p.unit_price AS value
  FROM rt.fifo_match m JOIN rt.line r ON r.line_id = m.return_line JOIN rt.line p ON p.line_id = m.purchase_line
)
SELECT b.ord, b.label, count(d.*) AS matches, coalesce(sum(d.units), 0) AS units, coalesce(round(sum(d.value), 2), 0) AS value
FROM (VALUES (1,'Under 1 day',0,1),(2,'1–7 days',1,7),(3,'7–30 days',7,30),(4,'30–90 days',30,90),(5,'Over 90 days',90,100000)) b(ord,label,lo,hi)
LEFT JOIN d ON d.days >= b.lo AND d.days < b.hi
GROUP BY b.ord, b.label;
