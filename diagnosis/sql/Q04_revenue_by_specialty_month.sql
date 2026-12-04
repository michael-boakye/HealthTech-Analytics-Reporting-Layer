\timing on
\pset pager off

\echo 'Q4 - MONTHLY BILLING BY SPECIALTY'

SELECT
    DATE_TRUNC('month', b.billed_at)::date AS billing_month,
    COALESCE(s.specialty_name, '[Unknown specialty]') AS specialty,
    COUNT(*) AS billing_records,
    COUNT(DISTINCT b.encounter_id) AS linked_encounters,
    ROUND(SUM(b.charge_amount)::numeric, 2) AS billed_charges,
    ROUND(SUM(b.paid_amount)::numeric, 2) AS recorded_paid_amount
FROM clinical.billing b
INNER JOIN clinical.encounters e
    ON e.encounter_id = b.encounter_id
LEFT JOIN clinical.specialties s
    ON s.specialty_id = e.specialty_id
GROUP BY
    DATE_TRUNC('month', b.billed_at)::date,
    COALESCE(s.specialty_name, '[Unknown specialty]')
ORDER BY billing_month, specialty;

\echo 'Q4 - ORPHAN BILLING RECORDS BY MONTH'

SELECT
    DATE_TRUNC('month', b.billed_at)::date AS billing_month,
    COUNT(*) AS orphan_billing_records,
    COUNT(DISTINCT b.encounter_id) AS missing_encounter_ids,
    ROUND(SUM(b.charge_amount)::numeric, 2) AS orphan_billed_charges,
    ROUND(SUM(b.paid_amount)::numeric, 2) AS orphan_recorded_paid_amount
FROM clinical.billing b
LEFT JOIN clinical.encounters e
    ON e.encounter_id = b.encounter_id
WHERE e.encounter_id IS NULL
GROUP BY DATE_TRUNC('month', b.billed_at)::date
ORDER BY billing_month;

\echo 'Q4 - BILLING RECONCILIATION'

SELECT
    COUNT(*) AS total_billing_records,
    COUNT(*) FILTER (
        WHERE e.encounter_id IS NOT NULL
    ) AS linked_billing_records,
    COUNT(*) FILTER (
        WHERE e.encounter_id IS NULL
    ) AS orphan_billing_records,
    ROUND(SUM(b.charge_amount)::numeric, 2) AS total_billed_charges,
    ROUND(SUM(b.paid_amount)::numeric, 2) AS total_recorded_paid_amount,
    ROUND(SUM(b.charge_amount) FILTER (
        WHERE e.encounter_id IS NOT NULL
    )::numeric, 2) AS linked_billed_charges,
    ROUND(SUM(b.charge_amount) FILTER (
        WHERE e.encounter_id IS NULL
    )::numeric, 2) AS orphan_billed_charges,
    ROUND(SUM(b.paid_amount) FILTER (
        WHERE e.encounter_id IS NOT NULL
    )::numeric, 2) AS linked_recorded_paid_amount,
    ROUND(SUM(b.paid_amount) FILTER (
        WHERE e.encounter_id IS NULL
    )::numeric, 2) AS orphan_recorded_paid_amount
FROM clinical.billing b
LEFT JOIN clinical.encounters e
    ON e.encounter_id = b.encounter_id;

\echo 'Q4 - PAYMENT STATUS DISTRIBUTION'

SELECT
    payment_status,
    COUNT(*) AS billing_records,
    ROUND(SUM(charge_amount)::numeric, 2) AS billed_charges,
    ROUND(SUM(paid_amount)::numeric, 2) AS recorded_paid_amount
FROM clinical.billing
GROUP BY payment_status
ORDER BY payment_status;