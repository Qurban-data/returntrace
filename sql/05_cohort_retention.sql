-- 05. Monthly cohorts on kept revenue. The calendar is generated, so a month without orders shows 0, not a gap.
CREATE VIEW rt.cohort AS
WITH active AS (
  SELECT customer_id, date_trunc('month', ts)::date AS month, sum(net_revenue) AS revenue
  FROM rt.net_line GROUP BY 1, 2 HAVING sum(units_kept) > 0
), first_month AS (
  SELECT customer_id, min(month) AS cohort FROM active GROUP BY 1
), size AS (
  SELECT cohort, count(*) AS customers FROM first_month GROUP BY 1
), grid AS (
  SELECT s.cohort, s.customers, g::date AS month
  FROM size s, generate_series(s.cohort, (SELECT max(month) FROM active), interval '1 month') g
)
SELECT g.cohort, g.customers,
       ((extract(year FROM g.month) - extract(year FROM g.cohort)) * 12 + extract(month FROM g.month) - extract(month FROM g.cohort))::int AS age,
       count(a.customer_id) AS active,
       round(100.0 * count(a.customer_id) / g.customers, 1) AS retention,
       coalesce(round(sum(a.revenue), 2), 0) AS revenue
FROM grid g
LEFT JOIN first_month f ON f.cohort = g.cohort
LEFT JOIN active a ON a.customer_id = f.customer_id AND a.month = g.month
GROUP BY g.cohort, g.customers, g.month;
