-- 08. How wrong is the common shortcut (overlap of two running totals, no floor)?
CREATE VIEW rt.naive_error AS
WITH s AS (
  SELECT line_id, customer_id, stock_code, ts, is_credit, abs(quantity) AS units,
         sum(abs(quantity)) OVER (PARTITION BY customer_id, stock_code, is_credit ORDER BY ts, line_id ROWS UNBOUNDED PRECEDING) AS hi
  FROM rt.line
), naive AS (
  SELECT r.line_id AS return_line, p.line_id AS purchase_line, r.ts AS r_ts, p.ts AS p_ts,
         least(r.hi, p.hi) - greatest(r.hi - r.units, p.hi - p.units) AS units
  FROM s r JOIN s p ON p.customer_id = r.customer_id AND p.stock_code = r.stock_code AND r.is_credit AND NOT p.is_credit
   AND p.hi - p.units < r.hi AND r.hi - r.units < p.hi
)
SELECT count(*) AS naive_matches,
       count(*) FILTER (WHERE p_ts > r_ts) AS matched_to_later_purchase,
       count(*) FILTER (WHERE f.units IS DISTINCT FROM n.units) AS wrong_matches
FROM naive n LEFT JOIN rt.fifo_match f USING (return_line, purchase_line);
