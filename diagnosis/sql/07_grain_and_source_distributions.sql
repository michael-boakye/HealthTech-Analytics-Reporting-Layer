\timing on
\pset pager off

\echo
\echo '============================================================'
\echo '07 - CHILD TABLE MULTIPLICITY AND GRAIN'
\echo '============================================================'

\echo
\echo 'DIAGNOSES: rows per linked encounter'

WITH encounter_counts AS (
    SELECT encounter_id, COUNT(*) AS row_count
    FROM clinical.diagnoses
    GROUP BY encounter_id
)
SELECT
    (SELECT COUNT(*) FROM clinical.diagnoses) AS total_source_rows,
    SUM(row_count) AS rows_in_encounter_groups,
    COUNT(*) AS encounters_with_records,
    COUNT(*) FILTER (WHERE row_count > 1) AS encounters_with_multiple_records,
    ROUND(AVG(row_count), 2) AS average_records_per_encounter,
    MAX(row_count) AS maximum_records_per_encounter
FROM encounter_counts;

\echo
\echo 'PROCEDURES: rows per linked encounter'

WITH encounter_counts AS (
    SELECT encounter_id, COUNT(*) AS row_count
    FROM clinical.procedures
    GROUP BY encounter_id
)
SELECT
    (SELECT COUNT(*) FROM clinical.procedures) AS total_source_rows,
    SUM(row_count) AS rows_in_encounter_groups,
    COUNT(*) AS encounters_with_records,
    COUNT(*) FILTER (WHERE row_count > 1) AS encounters_with_multiple_records,
    ROUND(AVG(row_count), 2) AS average_records_per_encounter,
    MAX(row_count) AS maximum_records_per_encounter
FROM encounter_counts;

\echo
\echo 'BILLING: rows per valid linked encounter'

WITH encounter_counts AS (
    SELECT b.encounter_id, COUNT(*) AS row_count
    FROM clinical.billing b
    INNER JOIN clinical.encounters e
        ON e.encounter_id = b.encounter_id
    GROUP BY b.encounter_id
)
SELECT
    (SELECT COUNT(*) FROM clinical.billing) AS total_source_rows,
    SUM(row_count) AS rows_linked_to_valid_encounters,
    COUNT(*) AS encounters_with_billing_records,
    COUNT(*) FILTER (WHERE row_count > 1) AS encounters_with_multiple_billing_records,
    ROUND(AVG(row_count), 2) AS average_billing_records_per_encounter,
    MAX(row_count) AS maximum_billing_records_per_encounter
FROM encounter_counts;

\echo
\echo 'BILLING: orphan rows excluded from valid encounter grain'

SELECT
    COUNT(*) AS orphan_billing_rows,
    COUNT(DISTINCT b.encounter_id) AS distinct_missing_encounter_ids,
    ROUND(SUM(b.charge_amount), 2) AS orphan_charge_total,
    ROUND(SUM(b.paid_amount), 2) AS orphan_paid_total
FROM clinical.billing b
LEFT JOIN clinical.encounters e
    ON e.encounter_id = b.encounter_id
WHERE e.encounter_id IS NULL;

\echo
\echo '============================================================'
\echo '08 - VISIT TYPE AND BILLING STATUS DISTRIBUTIONS'
\echo '============================================================'

\echo
\echo 'ENCOUNTERS BY VISIT TYPE'

SELECT
    visit_type,
    COUNT(*) AS encounter_count,
    COUNT(*) FILTER (WHERE discharge_date IS NULL) AS missing_discharge_count,
    COUNT(*) FILTER (
        WHERE discharge_date < admission_date
    ) AS reversed_date_count
FROM clinical.encounters
GROUP BY visit_type
ORDER BY visit_type NULLS LAST;

\echo
\echo 'BILLING BY PAYMENT STATUS'

SELECT
    payment_status,
    COUNT(*) AS billing_row_count,
    ROUND(SUM(charge_amount), 2) AS total_charges,
    ROUND(SUM(paid_amount), 2) AS total_paid_amount,
    COUNT(*) FILTER (WHERE paid_amount > charge_amount) AS paid_exceeds_charge_count,
    COUNT(*) FILTER (WHERE charge_amount < 0) AS negative_charge_count
FROM clinical.billing
GROUP BY payment_status
ORDER BY payment_status NULLS LAST;

\echo
\echo 'OVERALL BILLING VALUE ANOMALIES'

SELECT
    COUNT(*) AS total_billing_rows,
    COUNT(*) FILTER (WHERE charge_amount < 0) AS negative_charge_rows,
    COUNT(*) FILTER (WHERE paid_amount > charge_amount) AS paid_exceeds_charge_rows,
    COUNT(*) FILTER (WHERE charge_amount IS NULL) AS missing_charge_rows,
    COUNT(*) FILTER (WHERE paid_amount IS NULL) AS missing_paid_rows
FROM clinical.billing;

\echo
\echo 'END OF SOURCE GRAIN AND DISTRIBUTION ANALYSIS'