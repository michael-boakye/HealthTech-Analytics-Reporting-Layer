-- DE04: Financial impact of orphan billing records.
-- Purpose: quantify billing records that cannot be linked to encounters.
-- Database: clinical_source. No source data is modified.

\timing on

-- Summary of orphan billing records and their financial amounts.
SELECT
    COUNT(*) AS orphan_billing_records,
    COUNT(DISTINCT encounter_id) AS distinct_missing_encounter_ids,
    SUM(charge_amount) AS total_orphan_charges,
    SUM(paid_amount) AS total_orphan_payments,
    COUNT(*) FILTER (WHERE charge_amount IS NULL) AS records_missing_charge,
    COUNT(*) FILTER (WHERE paid_amount IS NULL) AS records_missing_payment
FROM clinical.billing b
WHERE b.encounter_id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM clinical.encounters e
      WHERE e.encounter_id = b.encounter_id
  );

-- Breakdown of orphan billing records by recorded payment status.
SELECT
    payment_status,
    COUNT(*) AS billing_records,
    SUM(charge_amount) AS total_charges,
    SUM(paid_amount) AS total_payments
FROM clinical.billing b
WHERE b.encounter_id IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM clinical.encounters e
      WHERE e.encounter_id = b.encounter_id
  )
GROUP BY payment_status
ORDER BY payment_status NULLS LAST;