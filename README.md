# ReturnTrace

Traces returned units back to the purchase they came from, in pure PostgreSQL.

**Live dashboard:** https://qurban-data.github.io/returntrace/

[![Overview](og-1.png)](https://qurban-data.github.io/returntrace/)

| [![Trace a return](og-2.png)](https://qurban-data.github.io/returntrace/trace.html) | [![Customers](og-3.png)](https://qurban-data.github.io/returntrace/customers.html) |
|---|---|
| Trace a return | Customers |

## The problem

Retail systems store a return as a separate credit note. Nothing links it to the original order, so product, cohort and customer numbers are built on sales that did not last. In this dataset the 4th largest customer by sales keeps £2.90 after returns and really ranks 4,324th.

## The hard part

Two running totals (bought and returned) can be overlapped to get a FIFO match, but that breaks when a return has no earlier purchase in the data. The error then moves every later match. Here the shortcut gets **404 of 8,284 matches wrong**, 381 of them pointing to a purchase made after the return.

[`sql/03_fifo_returns.sql`](sql/03_fifo_returns.sql) treats open units as a queue that cannot go below zero:

- `X(t)`: running sum of signed quantity
- `M(t) = least(0, running minimum of X)`
- unmatched units of a return = `M(t-1) - M(t)`

Only window functions and one range join are used. No recursion, no loops.

## Results

| | |
|---|---|
| Raw rows / clean order lines | 541,909 / 399,656 |
| Returned units traced | 248,964 of 267,711 (93%) |
| Matching query | about 1.2 s on 399,656 lines ([plan](results/fifo_plan.txt)) |
| Independent check | all 7,908 matches equal to a Python queue |

## Files

| File | Technique |
|---|---|
| `01_schema_load.sql`, `02_clean.sql` | typed load, de-duplication, audit table |
| `03_fifo_returns.sql` | reflected running minimum, range overlap join, covering index |
| `04_return_behaviour.sql` | ordered-set aggregates, time buckets |
| `05_cohort_retention.sql` | generated calendar, cohort grid |
| `06_basket_lift.sql` | pruned self-join, support, confidence, lift |
| `07_customer_value.sql` | gaps and islands, rank shift |
| `08_naive_comparison.sql` | measures the error of the shortcut |
| `09_dashboard.sql`, `export.py`, `build_page.py` | data and pages of the dashboard |

## Run

```bash
export DATABASE_URL=postgresql://localhost/returntrace
./run.sh
pip install psycopg2-binary && python tests/check_fifo.py
python export.py && python build_page.py   # dashboard
```

`run.sh` downloads the data. The GitHub Action repeats the build and both checks on every push.

## Limits

FIFO is an accounting rule, not proof of which physical unit came back. 7% of returned units have no earlier purchase in the file. Rows without a customer ID (135,080) are excluded, and exact duplicate rows are counted once.

Data: Online Retail, UCI Machine Learning Repository, D. Chen (2015), CC BY 4.0.
