-- Phase 7 (§22/§23): deterministic, PII-free fingerprint of the operational and financial state.
-- Run on the source database right after a backup and on the restored copy; the two outputs must be identical.
-- Output: one "metric|value" line per check, sorted. Only counts and integer rial totals — no names, phones or ids.
\pset format unaligned
\pset tuples_only on
\pset fieldsep '|'
SELECT metric, value FROM (
  -- 'none' = no EF history table (a schema not created by migrations — itself a finding outside tests).
  SELECT 'migration.latest' AS metric,
         CASE WHEN to_regclass('"__EFMigrationsHistory"') IS NULL THEN 'none'
              ELSE COALESCE((xpath('/row/v/text()', query_to_xml(
                   'SELECT MAX("MigrationId") AS v FROM "__EFMigrationsHistory"', false, true, '')))[1]::text, 'none')
         END AS value
  UNION ALL SELECT 'tenant.count', COUNT(*)::text FROM tenant
  UNION ALL SELECT 'person.count', COUNT(*)::text FROM person
  UNION ALL SELECT 'app_user.count', COUNT(*)::text FROM app_user
  UNION ALL SELECT 'registration.count', COUNT(*)::text FROM registration
  UNION ALL SELECT 'registration.final_amount_sum', COALESCE(SUM("FinalAmount"), 0)::text FROM registration
  UNION ALL SELECT 'enrollment.count', COUNT(*)::text FROM enrollment
  UNION ALL SELECT 'invoice.count', COUNT(*)::text FROM invoice
  UNION ALL SELECT 'invoice.paid_count', COUNT(*)::text FROM invoice WHERE "Status" = 4
  UNION ALL SELECT 'invoice.total_amount_sum', COALESCE(SUM("TotalAmount"), 0)::text FROM invoice
  UNION ALL SELECT 'invoice.paid_amount_sum', COALESCE(SUM("PaidAmount"), 0)::text FROM invoice
  UNION ALL SELECT 'installment.count', COUNT(*)::text FROM installment
  UNION ALL SELECT 'installment.amount_sum', COALESCE(SUM("Amount"), 0)::text FROM installment
  UNION ALL SELECT 'payment_transaction.count', COUNT(*)::text FROM payment_transaction
  UNION ALL SELECT 'payment_transaction.verified_count', COUNT(*)::text FROM payment_transaction WHERE "Status" = 2
  UNION ALL SELECT 'payment_transaction.verified_amount_sum', COALESCE(SUM("Amount") FILTER (WHERE "Status" = 2), 0)::text FROM payment_transaction
  UNION ALL SELECT 'manual_payment_receipt.count', COUNT(*)::text FROM manual_payment_receipt
  UNION ALL SELECT 'refund_record.count', COUNT(*)::text FROM refund_record
  UNION ALL SELECT 'refund_record.completed_amount_sum', COALESCE(SUM("Amount") FILTER (WHERE "Status" = 2), 0)::text FROM refund_record
  UNION ALL SELECT 'account_ledger.count', COUNT(*)::text FROM account_ledger
  UNION ALL SELECT 'account_ledger.amount_sum', COALESCE(SUM("Amount"), 0)::text FROM account_ledger
  UNION ALL SELECT 'session_credit_ledger.count', COUNT(*)::text FROM session_credit_ledger
  UNION ALL SELECT 'session_credit_ledger.delta_sum', COALESCE(SUM("CreditDelta"), 0)::text FROM session_credit_ledger
  UNION ALL SELECT 'attendance_record.count', COUNT(*)::text FROM attendance_record
  UNION ALL SELECT 'tenant_payment_config.count', COUNT(*)::text FROM tenant_payment_config
  UNION ALL SELECT 'audit_log.count', COUNT(*)::text FROM audit_log
  UNION ALL SELECT 'outbox_message.count', COUNT(*)::text FROM outbox_message
  -- Invariants (§72): every value below must be 0 on a healthy database.
  UNION ALL SELECT 'invariant.invoice_overpaid', COUNT(*)::text FROM invoice WHERE "PaidAmount" > "TotalAmount"
  UNION ALL SELECT 'invariant.invoice_negative_amount', COUNT(*)::text FROM invoice WHERE "TotalAmount" < 0 OR "PaidAmount" < 0
  UNION ALL SELECT 'invariant.installment_overpaid', COUNT(*)::text FROM installment WHERE "PaidAmount" > "Amount" + "PenaltyAmount"
  UNION ALL SELECT 'invariant.refund_above_invoice_total', COUNT(*)::text FROM (
      SELECT r."InvoiceId" FROM refund_record r JOIN invoice i ON i."Id" = r."InvoiceId"
      WHERE r."Status" = 2 GROUP BY r."InvoiceId" HAVING SUM(r."Amount") > MAX(i."TotalAmount")) x
  UNION ALL SELECT 'invariant.payment_cross_tenant', COUNT(*)::text FROM payment_transaction p JOIN invoice i ON i."Id" = p."InvoiceId" WHERE p."TenantId" <> i."TenantId"
  UNION ALL SELECT 'rls.tables_without_rls', COUNT(*)::text FROM pg_tables t
      JOIN information_schema.columns c ON c.table_schema = t.schemaname AND c.table_name = t.tablename AND c.column_name = 'TenantId'
      WHERE t.schemaname = 'public' AND NOT t.rowsecurity AND t.tablename NOT IN ('tenant', 'invoice_sequence_counter')
) m ORDER BY metric;
