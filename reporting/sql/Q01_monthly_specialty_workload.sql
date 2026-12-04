-- DE04 Q1: Monthly encounter workload by specialty and visit type
-- Grain: one row per admission month, encounter specialty, and source visit type.
-- Patient counts use source_patient_id so NULL handling matches the source query.

\echo Q1_DETAIL_BEGIN
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT f.source_patient_id) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
WHERE d.is_unknown = FALSE
  AND s.is_unknown = FALSE
  AND v.is_unknown = FALSE
GROUP BY
    d.month_start,
    s.specialty_name,
    v.source_visit_type
ORDER BY
    d.month_start,
    s.specialty_name,
    v.source_visit_type;

\echo Q1_RECONCILIATION_BEGIN
WITH q1 AS (
    SELECT
        d.month_start,
        s.specialty_name,
        v.source_visit_type,
        COUNT(*) AS encounter_count
    FROM reporting.fact_encounter AS f
    JOIN reporting.dim_date AS d
        ON d.date_sk = f.admission_date_sk
    JOIN reporting.dim_specialty AS s
        ON s.specialty_sk = f.specialty_sk
    JOIN reporting.dim_visit_type AS v
        ON v.visit_type_sk = f.visit_type_sk
    WHERE d.is_unknown = FALSE
      AND s.is_unknown = FALSE
      AND v.is_unknown = FALSE
    GROUP BY
        d.month_start,
        s.specialty_name,
        v.source_visit_type
)
SELECT
    (SELECT COUNT(*) FROM q1) AS reporting_groups,
    (SELECT COALESCE(SUM(encounter_count), 0) FROM q1) AS encounters_in_groups,
    (SELECT COUNT(*) FROM reporting.fact_encounter) AS total_fact_encounters,
    (SELECT COUNT(DISTINCT source_patient_id)
       FROM reporting.fact_encounter) AS distinct_source_patients;
