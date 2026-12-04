\timing on
\pset pager off
\echo 'Q4.1 MONTHLY LINKED BILLING BY SPECIALTY'
SELECT
    DATE_TRUNC('month', b.billed_at)::date AS billing_month,
    COALESCE(s.specialty_name, '[Unknown specialty]') AS specialty,
    COUNT(*) AS billing_records,
    COUNT(DISTINCT b.source_encounter_id) AS linked_encounters,
    ROUND(SUM(b.charge_amount), 2) AS billed_charges,
    ROUND(SUM(b.paid_amount), 2) AS recorded_paid_amount
FROM reporting.fact_billing_line b
LEFT JOIN reporting.dim_specialty s
    ON s.specialty_sk = b.specialty_sk
WHERE b.is_orphan_encounter IS FALSE
GROUP BY
    DATE_TRUNC('month', b.billed_at)::date,
    COALESCE(s.specialty_name, '[Unknown specialty]')
ORDER BY billing_month, specialty;
\echo 'Q4.2 ORPHAN BILLING RECORDS BY MONTH'
SELECT
    DATE_TRUNC('month', billed_at)::date AS billing_month,
    COUNT(*) AS orphan_billing_records,
    COUNT(DISTINCT source_encounter_id) AS missing_encounter_ids,
    ROUND(SUM(charge_amount), 2) AS orphan_billed_charges,
    ROUND(SUM(paid_amount), 2) AS orphan_recorded_paid_amount
FROM reporting.fact_billing_line
WHERE is_orphan_encounter IS TRUE
GROUP BY DATE_TRUNC('month', billed_at)::date
ORDER BY billing_month;
\echo 'Q4.3 BILLING RECONCILIATION'
SELECT
    COUNT(*) AS total_billing_records,
    COUNT(*) FILTER (WHERE is_orphan_encounter IS FALSE) AS linked_billing_records,
    COUNT(*) FILTER (WHERE is_orphan_encounter IS TRUE) AS orphan_billing_records,
    COUNT(DISTINCT source_encounter_id) FILTER (WHERE is_orphan_encounter IS TRUE) AS distinct_missing_encounter_ids,
    ROUND(SUM(charge_amount), 2) AS total_billed_charges,
    ROUND(SUM(paid_amount), 2) AS total_recorded_paid_amount,
    ROUND(SUM(charge_amount) FILTER (WHERE is_orphan_encounter IS FALSE), 2) AS linked_billed_charges,
    ROUND(SUM(charge_amount) FILTER (WHERE is_orphan_encounter IS TRUE), 2) AS orphan_billed_charges,
    ROUND(SUM(paid_amount) FILTER (WHERE is_orphan_encounter IS FALSE), 2) AS linked_recorded_paid_amount,
    ROUND(SUM(paid_amount) FILTER (WHERE is_orphan_encounter IS TRUE), 2) AS orphan_recorded_paid_amount
FROM reporting.fact_billing_line;
\echo 'Q4.4 PAYMENT STATUS DISTRIBUTION'
SELECT
    payment_status,
    COUNT(*) AS billing_records,
    ROUND(SUM(charge_amount), 2) AS billed_charges,
    ROUND(SUM(paid_amount), 2) AS recorded_paid_amount
FROM reporting.fact_billing_line
GROUP BY payment_status
ORDER BY payment_status;
\echo 'Q4.5 LINKED AND ORPHAN RECONCILIATION CHECKS'
WITH totals AS (
    SELECT
        COUNT(*) AS total_records,
        COUNT(*) FILTER (
            WHERE is_orphan_encounter IS FALSE
        ) AS linked_records,
        COUNT(*) FILTER (
            WHERE is_orphan_encounter IS TRUE
        ) AS orphan_records,
        COALESCE(SUM(charge_amount), 0) AS total_charges,
        COALESCE(SUM(paid_amount), 0) AS total_paid,
        COALESCE(SUM(charge_amount) FILTER (
            WHERE is_orphan_encounter IS FALSE
        ), 0) AS linked_charges,
        COALESCE(SUM(charge_amount) FILTER (
            WHERE is_orphan_encounter IS TRUE
        ), 0) AS orphan_charges,
        COALESCE(SUM(paid_amount) FILTER (
            WHERE is_orphan_encounter IS FALSE
        ), 0) AS linked_paid,
        COALESCE(SUM(paid_amount) FILTER (
            WHERE is_orphan_encounter IS TRUE
        ), 0) AS orphan_paid
    FROM reporting.fact_billing_line
)
SELECT
    total_records = linked_records + orphan_records
        AS record_count_reconciles,
    ROUND(total_charges, 2) =
        ROUND(linked_charges + orphan_charges, 2)
        AS charge_amount_reconciles,
    ROUND(total_paid, 2) =
        ROUND(linked_paid + orphan_paid, 2)
        AS paid_amount_reconciles
FROM totals;
