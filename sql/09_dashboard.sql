-- 09. Views behind the dashboard.
-- Gross and kept sales by month of the original purchase. Only possible after the FIFO trace.
CREATE VIEW rt.monthly AS
SELECT date_trunc('month', ts)::date AS month, round(sum(quantity * unit_price), 2) AS gross, round(sum(net_revenue), 2) AS kept
FROM rt.net_line GROUP BY 1;

CREATE VIEW rt.country_returns AS
SELECT country, count(DISTINCT customer_id) AS customers, round(sum(quantity * unit_price), 2) AS gross,
       round(sum(units_returned * unit_price), 2) AS returned
FROM rt.net_line GROUP BY 1;

-- Customer and product histories worth replaying: several purchases, several returns, and a wrong link in the shortcut.
CREATE VIEW rt.replay AS
WITH pair AS (
  SELECT customer_id, stock_code, count(*) FILTER (WHERE NOT is_credit) AS buys, count(*) FILTER (WHERE is_credit) AS returns
  FROM rt.line GROUP BY 1, 2
), s AS (
  SELECT line_id, customer_id, stock_code, ts, is_credit, abs(quantity) AS units,
         sum(abs(quantity)) OVER (PARTITION BY customer_id, stock_code, is_credit ORDER BY ts, line_id ROWS UNBOUNDED PRECEDING) AS hi
  FROM rt.line JOIN pair USING (customer_id, stock_code) WHERE buys BETWEEN 3 AND 12 AND returns BETWEEN 2 AND 6
)
SELECT r.customer_id, r.stock_code, r.line_id AS return_line, p.line_id AS purchase_line,
       (least(r.hi, p.hi) - greatest(r.hi - r.units, p.hi - p.units))::int AS units, p.ts > r.ts AS impossible
FROM s r JOIN s p USING (customer_id, stock_code)
WHERE r.is_credit AND NOT p.is_credit AND p.hi - p.units < r.hi AND r.hi - r.units < p.hi;
