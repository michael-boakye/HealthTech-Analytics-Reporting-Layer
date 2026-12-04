\echo 'Q1 - Monthly specialty workload by visit type'
\echo 'Source: clinical_source; specialty attribution: encounters.specialty_id'
\echo 'Measures: encounter count and distinct patient count'
\timing on

SELECT
    DATE_TRUNC('month', e.admission_date)::date AS encounter_month,
    s.specialty_name,
    e.visit_type,
    COUNT(*) AS encounter_count,
    COUNT(DISTINCT e.patient_id) AS distinct_patient_count
FROM clinical.encounters AS e
JOIN clinical.specialties AS s
    ON s.specialty_id = e.specialty_id
GROUP BY
    DATE_TRUNC('month', e.admission_date)::date,
    s.specialty_name,
    e.visit_type
ORDER BY
    encounter_month,
    s.specialty_name,
    e.visit_type;