\echo 'Q2.1 COVERAGE: ENCOUNTERS WITH BOTH DIAGNOSES AND PROCEDURES'
SELECT
    COUNT(DISTINCT d.encounter_sk) AS encounters_with_diagnoses,
    COUNT(DISTINCT p.encounter_sk) AS encounters_with_procedures,
    COUNT(DISTINCT d.encounter_sk) FILTER (WHERE p.encounter_sk IS NOT NULL) AS encounters_with_both
FROM reporting.bridge_encounter_diagnosis d
FULL OUTER JOIN (
    SELECT DISTINCT encounter_sk
    FROM reporting.bridge_encounter_procedure
) p ON p.encounter_sk = d.encounter_sk;
\echo 'Q2.2 ALL-DIAGNOSIS CO-OCCURRENCE RECONCILIATION'
WITH pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
)
SELECT
    COUNT(*) AS distinct_encounter_diagnosis_procedure_pairs,
    COUNT(DISTINCT encounter_sk) AS encounters_represented,
    COUNT(DISTINCT diagnosis_code) AS distinct_diagnosis_codes,
    COUNT(DISTINCT procedure_code) AS distinct_procedure_codes
FROM pairs;
\echo 'Q2.3 TOP 50 ALL-DIAGNOSIS CO-OCCURRENCE PAIRS'
WITH pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounters
FROM pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounters DESC, diagnosis_code, procedure_code
LIMIT 50;
\echo 'Q2.4 PRIMARY-DIAGNOSIS CO-OCCURRENCE RECONCILIATION'
WITH pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.is_primary IS TRUE
)
SELECT
    COUNT(*) AS distinct_primary_diagnosis_procedure_pairs,
    COUNT(DISTINCT encounter_sk) AS encounters_represented,
    COUNT(DISTINCT diagnosis_code) AS distinct_primary_diagnosis_codes,
    COUNT(DISTINCT procedure_code) AS distinct_procedure_codes
FROM pairs;
\echo 'Q2.5 TOP 20 PRIMARY-DIAGNOSIS CO-OCCURRENCE PAIRS'
WITH pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.is_primary IS TRUE
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounters
FROM pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounters DESC, diagnosis_code, procedure_code
LIMIT 20;
