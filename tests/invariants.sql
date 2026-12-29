-- Each check must return zero bad rows. The script stops on the first failure.
\set ON_ERROR_STOP on
DO $$
DECLARE bad bigint;
BEGIN
  SELECT count(*) INTO bad FROM rt.fifo_match m JOIN rt.line r ON r.line_id=m.return_line JOIN rt.line p ON p.line_id=m.purchase_line WHERE p.ts > r.ts;
  IF bad > 0 THEN RAISE EXCEPTION 'return matched to a later purchase: %', bad; END IF;
  SELECT count(*) INTO bad FROM rt.fifo_match m JOIN rt.line r ON r.line_id=m.return_line JOIN rt.line p ON p.line_id=m.purchase_line
   WHERE (p.customer_id, p.stock_code) IS DISTINCT FROM (r.customer_id, r.stock_code) OR m.units <= 0;
  IF bad > 0 THEN RAISE EXCEPTION 'wrong customer, product or empty match: %', bad; END IF;
  SELECT count(*) INTO bad FROM rt.net_line WHERE units_kept < 0;
  IF bad > 0 THEN RAISE EXCEPTION 'more units returned than bought: %', bad; END IF;
  SELECT count(*) INTO bad FROM (SELECT return_line, sum(units) u FROM rt.fifo_match GROUP BY 1) m JOIN rt.line r ON r.line_id=m.return_line WHERE m.u > -r.quantity;
  IF bad > 0 THEN RAISE EXCEPTION 'return over-allocated: %', bad; END IF;
  RAISE NOTICE 'all invariants hold';
END $$;
