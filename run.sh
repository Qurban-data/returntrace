#!/usr/bin/env bash
# Builds everything from the raw CSV. Needs PostgreSQL 14+ and a database in $DATABASE_URL.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p data
[ -f data/online_retail.csv ] || curl -fsSL -o data/online_retail.csv \
  https://raw.githubusercontent.com/databricks/Spark-The-Definitive-Guide/master/data/retail-data/all/online-retail-dataset.csv
for f in sql/0*.sql; do echo "== $f"; psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -q -f "$f"; done
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f tests/invariants.sql
