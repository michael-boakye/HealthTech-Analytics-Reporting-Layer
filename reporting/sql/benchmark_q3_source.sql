\timing on
\pset pager off
\connect clinical_source
\echo Q3 SOURCE: PREPARE
DROP TABLE IF EXISTS q3_classified_index;
DROP TABLE IF EXISTS q3_eligible_index;
DROP TABLE IF EXISTS q3_inpatient_admissions;
CREATE TEMP TABLE q3_eligible_index AS
SELECT encounter_id, patient_id, specialty_id, discharge_date
FROM clinical.encounters
WHERE visit_type = 'inpatient'
  AND patient_id IS NOT NULL
  AND admission_date IS NOT NULL
  AND discharge_date IS NOT NULL
  AND discharge_date >= admission_date;
CREATE TEMP TABLE q3_inpatient_admissions AS
SELECT patient_id, admission_date
FROM clinical.encounters
WHERE visit_type = 'inpatient'
  AND patient_id IS NOT NULL
  AND admission_date IS NOT NULL;
CREATE INDEX q3_inpatient_admissions_lookup_idx
    ON q3_inpatient_admissions (patient_id, admission_date);
ANALYZE q3_eligible_index;
ANALYZE q3_inpatient_admissions;
\echo Q3 SOURCE: CLASSIFY
CREATE TEMP TABLE q3_classified_index AS
SELECT i.encounter_id, i.patient_id, i.specialty_id, i.discharge_date,
       EXISTS (
           SELECT 1
           FROM q3_inpatient_admissions subsequent
           WHERE subsequent.patient_id = i.patient_id
             AND subsequent.admission_date > i.discharge_date
             AND subsequent.admission_date <= i.discharge_date + 30
       ) AS readmitted_within_30_days
FROM q3_eligible_index i;
ANALYZE q3_classified_index;
\echo Q3 SOURCE: SPECIALTY RESULTS
SELECT COALESCE(s.specialty_name, '[Unknown specialty]') AS index_specialty,
       COUNT(*) AS eligible_index_encounters,
       COUNT(*) FILTER (WHERE c.readmitted_within_30_days) AS readmitted_index_encounters,
       ROUND(100.0 * COUNT(*) FILTER (WHERE c.readmitted_within_30_days)
             / NULLIF(COUNT(*), 0), 2) AS readmission_rate_percent
FROM q3_classified_index c
LEFT JOIN clinical.specialties s ON s.specialty_id = c.specialty_id
GROUP BY COALESCE(s.specialty_name, '[Unknown specialty]')
ORDER BY readmission_rate_percent DESC;
\echo Q3 SOURCE: OVERALL RESULTS
SELECT COUNT(*) AS eligible_index_encounters,
       COUNT(*) FILTER (WHERE readmitted_within_30_days) AS readmitted_index_encounters,
       ROUND(100.0 * COUNT(*) FILTER (WHERE readmitted_within_30_days)
             / NULLIF(COUNT(*), 0), 2) AS readmission_rate_percent
FROM q3_classified_index;
\echo Q3 SOURCE: ELIGIBILITY COUNTS
SELECT (SELECT COUNT(*) FROM clinical.encounters WHERE visit_type = 'inpatient')
           AS total_inpatient_encounters,
       (SELECT COUNT(*) FROM q3_eligible_index) AS eligible_index_encounters,
       (SELECT COUNT(*) FROM q3_classified_index WHERE readmitted_within_30_days)
           AS readmitted_index_encounters,
       (SELECT COUNT(*) FROM clinical.encounters WHERE visit_type = 'inpatient')
           - (SELECT COUNT(*) FROM q3_eligible_index) AS excluded_inpatient_encounters;
