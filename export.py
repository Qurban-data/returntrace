"""Writes data.js for the dashboard from the views in sql/."""
import json, os
from decimal import Decimal
from datetime import date, datetime
import psycopg2, psycopg2.extras

con = psycopg2.connect(os.environ["DATABASE_URL"]); cur = con.cursor(cursor_factory=psycopg2.extras.RealDictCursor)
def q(sql, *a):
    cur.execute(sql, a or None); return [dict(r) for r in cur.fetchall()]
PAIRS = [(14299, "22423"), (17511, "22659"), (14543, "21843"), (13798, "21231"), (14680, "20725"), (12471, "23245")]
replay = []
for c, s in PAIRS:
    L = q("SELECT line_id AS id, ts::date AS day, is_credit AS ret, abs(quantity) AS units, description FROM rt.line WHERE customer_id=%s AND stock_code=%s ORDER BY ts, is_credit, line_id", c, s)
    ids = [l["id"] for l in L]
    replay.append(dict(customer=c, product=L[-1]["description"].strip().capitalize(), lines=[{k: v for k, v in l.items() if k != "description"} for l in L],
        good=[[r["return_line"], r["purchase_line"], r["units"]] for r in q("SELECT * FROM rt.fifo_match WHERE return_line = ANY(%s)", ids)],
        naive=[[r["return_line"], r["purchase_line"], r["units"], r["impossible"]] for r in q("SELECT * FROM rt.replay WHERE customer_id=%s AND stock_code=%s", c, s)]))
out = dict(
    total=q("SELECT sum(quantity*unit_price) gross, sum(net_revenue) kept, sum(quantity) sold, sum(units_returned) traced FROM rt.net_line")[0] | q("SELECT sum(-quantity) returned, count(*) credit_lines FROM rt.line WHERE is_credit")[0] | q("SELECT count(*) matches FROM rt.fifo_match")[0],
    naive=q("SELECT * FROM rt.naive_error")[0], audit=q("SELECT * FROM rt.audit")[0],
    monthly=q("SELECT * FROM rt.monthly ORDER BY month"), days=q("SELECT * FROM rt.days_to_return ORDER BY ord"),
    country=q("SELECT * FROM rt.country_returns ORDER BY gross DESC LIMIT 8"),
    products=q("SELECT product, sold, returned, return_rate, value_returned FROM rt.product_returns ORDER BY value_returned DESC LIMIT 7"),
    rank=q("SELECT customer_id, gross, net, gross_rank, net_rank FROM rt.customer_value ORDER BY gross_rank LIMIT 10"),
    cohort=q("SELECT cohort, customers, age, retention FROM rt.cohort ORDER BY cohort, age"),
    customers=q("SELECT count(*) n FROM rt.customer_value")[0]["n"], replay=replay)
def enc(o):
    if isinstance(o, Decimal): return float(o)
    if isinstance(o, (date, datetime)): return o.isoformat()[:10]
    raise TypeError(type(o))
open("data.js", "w").write("window.D=" + json.dumps(out, default=enc, separators=(",", ":")) + ";\n")
for k in ("total", "naive", "audit", "products", "country", "rank", "customers"): print(k, json.dumps(out[k], default=enc))
for r in replay: print(r["customer"], r["product"], [(l["id"], l["day"].isoformat(), "R" if l["ret"] else "B", l["units"]) for l in r["lines"]], r["good"], r["naive"])
