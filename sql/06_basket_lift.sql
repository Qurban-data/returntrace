-- 06. Products bought together, ranked by lift. Rare products are removed before the self-join,
--     so the pair count stays manageable.
CREATE MATERIALIZED VIEW rt.basket AS
WITH item AS (
  SELECT DISTINCT invoice_no, stock_code FROM rt.net_line WHERE units_kept > 0
), n AS (SELECT count(DISTINCT invoice_no)::numeric AS baskets FROM item
), freq AS (
  SELECT stock_code, count(*) AS c FROM item GROUP BY 1 HAVING count(*) >= 200
), pair AS (
  SELECT a.stock_code AS a, b.stock_code AS b, count(*) AS both_n
  FROM item a JOIN item b ON b.invoice_no = a.invoice_no AND b.stock_code > a.stock_code
  WHERE a.stock_code IN (SELECT stock_code FROM freq) AND b.stock_code IN (SELECT stock_code FROM freq)
  GROUP BY 1, 2 HAVING count(*) >= 150
)
SELECT pa.product AS product_a, pb.product AS product_b, both_n AS baskets,
       round(100 * both_n / n.baskets, 2) AS support, round(100.0 * both_n / least(fa.c, fb.c), 1) AS confidence,
       round(both_n * n.baskets / (fa.c * fb.c), 1) AS lift
FROM pair p JOIN freq fa ON fa.stock_code = p.a JOIN freq fb ON fb.stock_code = p.b CROSS JOIN n
JOIN rt.product_returns pa ON pa.stock_code = p.a JOIN rt.product_returns pb ON pb.stock_code = p.b;
