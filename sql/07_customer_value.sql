-- 07. How much does ignoring returns distort the customer ranking? Plus the longest weekly buying streak
--     (gaps and islands: week number minus row number is constant inside a streak).
CREATE VIEW rt.customer_value AS
WITH v AS (
  SELECT customer_id, count(DISTINCT invoice_no) AS orders, sum(quantity * unit_price) AS gross, sum(net_revenue) AS net
  FROM rt.net_line GROUP BY 1
), week AS (
  SELECT DISTINCT customer_id, (date_trunc('week', ts)::date - DATE '2010-11-29') / 7 AS w FROM rt.net_line
), island AS (
  SELECT customer_id, w - row_number() OVER (PARTITION BY customer_id ORDER BY w) AS grp FROM week
), streak AS (
  SELECT customer_id, max(n) AS weeks FROM (SELECT customer_id, count(*) AS n FROM island GROUP BY customer_id, grp) s GROUP BY 1
)
SELECT v.*, rank() OVER (ORDER BY gross DESC) AS gross_rank, rank() OVER (ORDER BY net DESC) AS net_rank,
       ntile(10) OVER (ORDER BY net DESC) AS net_decile, s.weeks AS best_streak_weeks
FROM v JOIN streak s USING (customer_id);
