-- DE04 Q1: Monthly encounter workload by specialty and visit type
-- Grain: one row per admission month, encounter specialty, and source visit type.
-- Patient counts include verified source patients only; missing references are reported separately.

\echo Q1_DETAIL_BEGIN
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count,
    COUNT(*) FILTER (WHERE p.is_unknown = TRUE) AS encounters_with_missing_patient_reference
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p ON p.patient_sk = f.patient_sk
WHERE d.is_unknown = FALSE
  AND s.is_unknown = FALSE
  AND v.is_unknown = FALSE
GROUP BY d.month_start, s.specialty_name, v.source_visit_type
ORDER BY d.month_start, s.specialty_name, v.source_visit_type;

\echo Q1_RECONCILIATION_BEGIN
WITH q1 AS (
    SELECT
        d.month_start, s.specialty_name, v.source_visit_type,
        COUNT(*) AS encounter_count
    FROM reporting.fact_encounter AS f
    JOIN reporting.dim_date AS d ON d.date_sk = f.admission_date_sk
    JOIN reporting.dim_specialty AS s ON s.specialty_sk = f.specialty_sk
    JOIN reporting.dim_visit_type AS v ON v.visit_type_sk = f.visit_type_sk
    WHERE d.is_unknown = FALSE
      AND s.is_unknown = FALSE
      AND v.is_unknown = FALSE
    GROUP BY d.month_start, s.specialty_name, v.source_visit_type
)
SELECT
    (SELECT COUNT(*) FROM q1) AS reporting_groups,
    (SELECT COALESCE(SUM(encounter_count), 0) FROM q1) AS encounters_in_groups,
    (SELECT COUNT(*) FROM reporting.fact_encounter) AS total_fact_encounters,
    (SELECT COUNT(DISTINCT p.source_patient_id)
       FROM reporting.fact_encounter AS f
       JOIN reporting.dim_patient AS p ON p.patient_sk = f.patient_sk
      WHERE p.is_unknown = FALSE) AS distinct_verified_patients,
    (SELECT COUNT(*) FROM reporting.fact_encounter AS f
       JOIN reporting.dim_patient AS p ON p.patient_sk = f.patient_sk
      WHERE p.is_unknown = TRUE) AS encounters_with_missing_patient_reference;
