\timing on
\pset pager off
\echo Q1 SOURCE WARMUP
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
LEFT JOIN clinical.patients AS p
    ON p.patient_id = e.patient_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;
\echo Q1 REPORTING WARMUP
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p
    ON p.patient_sk = f.patient_sk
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
\echo Q1 SOURCE MEASURED RUN 1
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
LEFT JOIN clinical.patients AS p
    ON p.patient_id = e.patient_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;
\echo Q1 REPORTING MEASURED RUN 1
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p
    ON p.patient_sk = f.patient_sk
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
\echo Q1 SOURCE MEASURED RUN 2
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
LEFT JOIN clinical.patients AS p
    ON p.patient_id = e.patient_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;
\echo Q1 REPORTING MEASURED RUN 2
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p
    ON p.patient_sk = f.patient_sk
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
\echo Q1 SOURCE MEASURED RUN 3
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
LEFT JOIN clinical.patients AS p
    ON p.patient_id = e.patient_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;
\echo Q1 REPORTING MEASURED RUN 3
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p
    ON p.patient_sk = f.patient_sk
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
\echo Q1 SOURCE MEASURED RUN 4
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
LEFT JOIN clinical.patients AS p
    ON p.patient_id = e.patient_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;
\echo Q1 REPORTING MEASURED RUN 4
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p
    ON p.patient_sk = f.patient_sk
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
\echo Q1 SOURCE MEASURED RUN 5
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
LEFT JOIN clinical.patients AS p
    ON p.patient_id = e.patient_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;
\echo Q1 REPORTING MEASURED RUN 5
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
SELECT
    d.month_start,
    s.specialty_name,
    v.source_visit_type AS visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT p.source_patient_id) FILTER (WHERE p.is_unknown = FALSE) AS distinct_patient_count
FROM reporting.fact_encounter AS f
JOIN reporting.dim_date AS d
    ON d.date_sk = f.admission_date_sk
JOIN reporting.dim_specialty AS s
    ON s.specialty_sk = f.specialty_sk
JOIN reporting.dim_visit_type AS v
    ON v.visit_type_sk = f.visit_type_sk
JOIN reporting.dim_patient AS p
    ON p.patient_sk = f.patient_sk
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
