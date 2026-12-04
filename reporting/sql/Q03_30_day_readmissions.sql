\timing on
\pset pager off
\echo 'Q3 - PREPARE REPORTING-LAYER WORKING TABLES'
DROP TABLE IF EXISTS q3_classified_index;
DROP TABLE IF EXISTS q3_eligible_index;
DROP TABLE IF EXISTS q3_inpatient_admissions;
CREATE TEMP TABLE q3_eligible_index AS
SELECT
    f.source_encounter_id,
    f.source_patient_id,
    f.specialty_sk,
    f.discharge_date
FROM reporting.fact_encounter f
INNER JOIN reporting.dim_visit_type v
    ON v.visit_type_sk = f.visit_type_sk
WHERE v.source_visit_type = 'inpatient'
  AND f.source_patient_id IS NOT NULL
  AND f.admission_date IS NOT NULL
  AND f.discharge_date IS NOT NULL
  AND f.discharge_date >= f.admission_date;
CREATE TEMP TABLE q3_inpatient_admissions AS
SELECT
    f.source_patient_id,
    f.admission_date
FROM reporting.fact_encounter f
INNER JOIN reporting.dim_visit_type v
    ON v.visit_type_sk = f.visit_type_sk
WHERE v.source_visit_type = 'inpatient'
  AND f.source_patient_id IS NOT NULL
  AND f.admission_date IS NOT NULL;
CREATE INDEX q3_inpatient_admissions_lookup_idx
    ON q3_inpatient_admissions (source_patient_id, admission_date);
ANALYZE q3_eligible_index;
ANALYZE q3_inpatient_admissions;
\echo 'Q3 - CLASSIFY INDEX ENCOUNTERS'
CREATE TEMP TABLE q3_classified_index AS
SELECT
    i.source_encounter_id,
    i.source_patient_id,
    i.specialty_sk,
    i.discharge_date,
    EXISTS (
        SELECT 1
        FROM q3_inpatient_admissions subsequent
        WHERE subsequent.source_patient_id = i.source_patient_id
          AND subsequent.admission_date > i.discharge_date
          AND subsequent.admission_date <= i.discharge_date + 30
    ) AS readmitted_within_30_days
FROM q3_eligible_index i;
ANALYZE q3_classified_index;
\echo 'Q3 - READMISSION RATE BY INDEX SPECIALTY'
SELECT
    COALESCE(s.specialty_name, '[Unknown specialty]') AS index_specialty,
    COUNT(*) AS eligible_index_encounters,
    COUNT(*) FILTER (WHERE c.readmitted_within_30_days) AS readmitted_index_encounters,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE c.readmitted_within_30_days)
        / NULLIF(COUNT(*), 0),
        2
    ) AS readmission_rate_percent
FROM q3_classified_index c
LEFT JOIN reporting.dim_specialty s
    ON s.specialty_sk = c.specialty_sk
GROUP BY COALESCE(s.specialty_name, '[Unknown specialty]')
ORDER BY readmission_rate_percent DESC;
\echo 'Q3 - OVERALL READMISSION RATE'
SELECT
    COUNT(*) AS eligible_index_encounters,
    COUNT(*) FILTER (WHERE readmitted_within_30_days) AS readmitted_index_encounters,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE readmitted_within_30_days)
        / NULLIF(COUNT(*), 0),
        2
    ) AS readmission_rate_percent
FROM q3_classified_index;
\echo 'Q3 - ELIGIBILITY AND CLASSIFICATION COUNTS'
SELECT
    (SELECT COUNT(*)
     FROM reporting.fact_encounter f
     INNER JOIN reporting.dim_visit_type v ON v.visit_type_sk = f.visit_type_sk
     WHERE v.source_visit_type = 'inpatient') AS total_inpatient_encounters,
    (SELECT COUNT(*) FROM q3_eligible_index) AS eligible_index_encounters,
    (SELECT COUNT(*) FROM q3_classified_index
     WHERE readmitted_within_30_days) AS readmitted_index_encounters,
    (SELECT COUNT(*)
     FROM reporting.fact_encounter f
     INNER JOIN reporting.dim_visit_type v ON v.visit_type_sk = f.visit_type_sk
     WHERE v.source_visit_type = 'inpatient')
    - (SELECT COUNT(*) FROM q3_eligible_index) AS excluded_inpatient_encounters;
