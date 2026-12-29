"""Independent check: replay every order line through a plain Python queue and compare with the SQL result."""
import os
from collections import defaultdict, deque
import psycopg2

con = psycopg2.connect(os.environ["DATABASE_URL"])
cur = con.cursor()
cur.execute("SELECT line_id, customer_id, stock_code, quantity FROM rt.line ORDER BY ts, is_credit, line_id")
queues, expected = defaultdict(deque), {}
for line_id, customer, stock, qty in cur:
    q = queues[customer, stock]
    if qty > 0:
        q.append([line_id, qty])
        continue
    need = -qty
    while need and q:
        take = min(need, q[0][1])
        expected[line_id, q[0][0]] = take
        need -= take
        q[0][1] -= take
        if q[0][1] == 0:
            q.popleft()
cur.execute("SELECT return_line, purchase_line, units FROM rt.fifo_match")
actual = {(r, p): u for r, p, u in cur}
assert actual == expected, f"{len(set(actual.items()) ^ set(expected.items()))} differences"
print(f"SQL and queue agree on all {len(actual)} matches")
