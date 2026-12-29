-- 03. Trace every returned unit to the purchase it came from (FIFO), without recursion or loops.
--
-- The data has no link between a credit note and the original invoice. Rules:
--   a) a return can only consume units the customer already bought (never a later purchase);
--   b) the oldest open units are consumed first;
--   c) units with no earlier purchase (bought before the file starts) stay unmatched.
--
-- The usual trick, overlapping two running totals, breaks rule (a) whenever a return has no stock
-- behind it. Fix: treat open units as a queue that cannot go below zero.
--   X(t) = running sum of signed quantity,  M(t) = least(0, running minimum of X)
--   M falls only when a return finds no units, so the unmatched part is M(t-1) - M(t).
CREATE TABLE rt.fifo_match AS
WITH walk AS (
  SELECT line_id, customer_id, stock_code, ts, is_credit, quantity,
         sum(quantity) OVER w AS x
  FROM rt.line
  WINDOW w AS (PARTITION BY customer_id, stock_code ORDER BY ts, is_credit, line_id ROWS UNBOUNDED PRECEDING)
), floor_line AS (
  SELECT *, least(0, min(x) OVER w) AS m
  FROM walk
  WINDOW w AS (PARTITION BY customer_id, stock_code ORDER BY ts, is_credit, line_id ROWS UNBOUNDED PRECEDING)
), split AS (
  SELECT *, CASE WHEN is_credit THEN -quantity - (coalesce(lag(m) OVER w, 0) - m) ELSE 0 END AS matched
  FROM floor_line
  WINDOW w AS (PARTITION BY customer_id, stock_code ORDER BY ts, is_credit, line_id)
), spans AS (
  -- Each purchase and each matched return becomes a half-open range on the same unit axis.
  SELECT line_id, customer_id, stock_code, ts, is_credit,
         CASE WHEN is_credit THEN matched ELSE quantity END AS units,
         sum(CASE WHEN is_credit THEN matched ELSE quantity END) OVER (
           PARTITION BY customer_id, stock_code, is_credit ORDER BY ts, line_id ROWS UNBOUNDED PRECEDING) AS hi
  FROM split
)
SELECT r.line_id AS return_line, p.line_id AS purchase_line,
       (least(r.hi, p.hi) - greatest(r.hi - r.units, p.hi - p.units))::int AS units
FROM spans r
JOIN spans p ON p.customer_id = r.customer_id AND p.stock_code = r.stock_code
            AND NOT p.is_credit
            AND p.hi - p.units < r.hi AND r.hi - r.units < p.hi
WHERE r.is_credit AND r.units > 0;

ALTER TABLE rt.fifo_match ADD PRIMARY KEY (return_line, purchase_line);
CREATE INDEX ON rt.fifo_match (purchase_line);
ANALYZE rt.fifo_match;

-- Line-level view: what was sold, what came back, what was really kept.
CREATE VIEW rt.net_line AS
SELECT l.*, coalesce(b.units, 0) AS units_returned, l.quantity - coalesce(b.units, 0) AS units_kept,
       (l.quantity - coalesce(b.units, 0)) * l.unit_price AS net_revenue
FROM rt.line l
LEFT JOIN (SELECT purchase_line, sum(units) AS units FROM rt.fifo_match GROUP BY 1) b ON b.purchase_line = l.line_id
WHERE NOT l.is_credit;
