\timing on
\pset pager off
\echo Q2 SOURCE WARMUP
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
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
\echo Q2 REPORTING WARMUP
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.diagnosis_code IS NOT NULL
      AND p.procedure_code IS NOT NULL
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounter_count DESC, diagnosis_code, procedure_code
LIMIT 50;
\echo Q2 SOURCE MEASURED RUN 1
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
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
\echo Q2 REPORTING MEASURED RUN 1
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.diagnosis_code IS NOT NULL
      AND p.procedure_code IS NOT NULL
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounter_count DESC, diagnosis_code, procedure_code
LIMIT 50;
\echo Q2 SOURCE MEASURED RUN 2
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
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
\echo Q2 REPORTING MEASURED RUN 2
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.diagnosis_code IS NOT NULL
      AND p.procedure_code IS NOT NULL
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounter_count DESC, diagnosis_code, procedure_code
LIMIT 50;
\echo Q2 SOURCE MEASURED RUN 3
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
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
\echo Q2 REPORTING MEASURED RUN 3
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.diagnosis_code IS NOT NULL
      AND p.procedure_code IS NOT NULL
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounter_count DESC, diagnosis_code, procedure_code
LIMIT 50;
\echo Q2 SOURCE MEASURED RUN 4
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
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
\echo Q2 REPORTING MEASURED RUN 4
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.diagnosis_code IS NOT NULL
      AND p.procedure_code IS NOT NULL
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounter_count DESC, diagnosis_code, procedure_code
LIMIT 50;
\echo Q2 SOURCE MEASURED RUN 5
\connect clinical_source
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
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
\echo Q2 REPORTING MEASURED RUN 5
\connect healthtech_reporting
EXPLAIN (ANALYZE, BUFFERS, SUMMARY ON)
WITH distinct_pairs AS (
    SELECT DISTINCT
        d.encounter_sk,
        d.diagnosis_code,
        p.procedure_code
    FROM reporting.bridge_encounter_diagnosis d
    INNER JOIN reporting.bridge_encounter_procedure p
        ON p.encounter_sk = d.encounter_sk
    WHERE d.diagnosis_code IS NOT NULL
      AND p.procedure_code IS NOT NULL
)
SELECT
    diagnosis_code,
    procedure_code,
    COUNT(*) AS encounter_count
FROM distinct_pairs
GROUP BY diagnosis_code, procedure_code
ORDER BY encounter_count DESC, diagnosis_code, procedure_code
LIMIT 50;
