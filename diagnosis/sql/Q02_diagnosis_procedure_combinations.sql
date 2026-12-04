\timing on
\pset pager off

\echo
\echo 'Q2 - COMMON DIAGNOSIS AND PROCEDURE COMBINATIONS'
\echo 'Source: clinical_source'
\echo 'Grain: one distinct encounter, diagnosis code and procedure code'

\echo
\echo 'COVERAGE: ENCOUNTERS WITH BOTH DIAGNOSES AND PROCEDURES'

WITH diagnosis_encounters AS (
    SELECT DISTINCT encounter_id
    FROM clinical.diagnoses
    WHERE icd10_code IS NOT NULL
),
procedure_encounters AS (
    SELECT DISTINCT encounter_id
    FROM clinical.procedures
    WHERE cpt_code IS NOT NULL
)
SELECT
    COUNT(*) AS encounters_with_both
FROM diagnosis_encounters d
INNER JOIN procedure_encounters p
    ON p.encounter_id = d.encounter_id;

\echo
\echo 'DISTINCT DIAGNOSIS-PROCEDURE PAIRS'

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
)
SELECT
    COUNT(*) AS distinct_encounter_code_pairs,
    COUNT(DISTINCT encounter_id) AS encounters_represented,
    COUNT(DISTINCT icd10_code) AS diagnosis_codes,
    COUNT(DISTINCT cpt_code) AS procedure_codes
FROM distinct_pairs;

\echo
\echo 'TOP 50 DIAGNOSIS-PROCEDURE COMBINATIONS'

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
)
SELECT
    icd10_code,
    cpt_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY icd10_code, cpt_code
ORDER BY encounter_count DESC, icd10_code, cpt_code
LIMIT 50;

\echo
\echo 'END OF Q2 SOURCE ANALYSIS'