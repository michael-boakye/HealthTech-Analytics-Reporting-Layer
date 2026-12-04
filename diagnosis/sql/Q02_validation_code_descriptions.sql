\timing on
\pset pager off

\echo
\echo 'Q2 VALIDATION - CODE DESCRIPTIONS AND PRIMARY DIAGNOSES'

\echo
\echo 'TOP 20 PAIRS WITH THEIR SOURCE DESCRIPTIONS'

WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_id,
        d.icd10_code,
        d.icd10_description,
        p.cpt_code,
        p.cpt_description
    FROM clinical.diagnoses d
    INNER JOIN clinical.procedures p
        ON p.encounter_id = d.encounter_id
    WHERE d.icd10_code IS NOT NULL
      AND p.cpt_code IS NOT NULL
)
SELECT
    icd10_code,
    icd10_description,
    cpt_code,
    cpt_description,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY
    icd10_code,
    icd10_description,
    cpt_code,
    cpt_description
ORDER BY encounter_count DESC, icd10_code, cpt_code
LIMIT 20;

\echo
\echo 'PRIMARY DIAGNOSIS COVERAGE'

SELECT
    COUNT(*) AS diagnosis_rows,
    COUNT(*) FILTER (WHERE is_primary IS TRUE) AS primary_diagnosis_rows,
    COUNT(*) FILTER (WHERE is_primary IS FALSE) AS non_primary_diagnosis_rows,
    COUNT(*) FILTER (WHERE is_primary IS NULL) AS unknown_primary_flag_rows
FROM clinical.diagnoses;

\echo
\echo 'TOP 20 PAIRS USING PRIMARY DIAGNOSES ONLY'

WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_id,
        d.icd10_code,
        p.cpt_code
    FROM clinical.diagnoses d
    INNER JOIN clinical.procedures p
        ON p.encounter_id = d.encounter_id
    WHERE d.icd10_code IS NOT NULL
      AND p.cpt_code IS NOT NULL
      AND d.is_primary IS TRUE
)
SELECT
    icd10_code,
    cpt_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY icd10_code, cpt_code
ORDER BY encounter_count DESC, icd10_code, cpt_code
LIMIT 20;

\echo
\echo 'END OF Q2 VALIDATION'